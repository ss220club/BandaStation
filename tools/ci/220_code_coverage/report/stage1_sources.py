"""Stage 1 sources: git diff reader, LCOV parser, and tgstation.dme #include index."""

from __future__ import annotations

import posixpath
import re
import subprocess
import sys
from pathlib import Path

from .models import FileDiffInput, IncludeIndex, ProcSpan
from .stage1_dm_parser import parse_dm_procs, sanitize_dm_lines

HUNK_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)")


def normalize_path(raw_path: str) -> str:
    """Convert Windows/relative paths into clean repo-relative POSIX paths."""
    cleaned = raw_path.strip().replace("\\", "/")
    if not cleaned:
        return ""
    normalized = posixpath.normpath(cleaned)
    return "" if normalized == "." else normalized


def parse_lcov_text(text: str) -> dict[str, dict[int, int]]:
    """Parse LCOV text into `{normalized_sf_path: {line_number: hit_count}}`."""
    coverage: dict[str, dict[int, int]] = {}
    current_file: str | None = None

    for raw_line in text.splitlines():
        line = raw_line.strip()
        if line.startswith("SF:"):
            current_file = normalize_path(line[3:]) or None
            if current_file:
                coverage.setdefault(current_file, {})
        elif line == "end_of_record":
            current_file = None
        elif current_file and line.startswith("DA:"):
            parts = line[3:].split(",")
            if len(parts) >= 2 and parts[0].strip().isdigit() and parts[1].strip().isdigit():
                lineno, hits = int(parts[0]), int(parts[1])
                file_cov = coverage[current_file]
                file_cov[lineno] = file_cov.get(lineno, 0) + hits

    return coverage


def parse_lcov(path: Path) -> dict[str, dict[int, int]]:
    return parse_lcov_text(path.read_text(encoding="utf-8", errors="replace"))


def extract_include_targets(text: str) -> list[str]:
    """Extract raw `#include "..."` paths while ignoring `//` and nested `/* */` comments."""
    targets: list[str] = []
    for line in sanitize_dm_lines(text, keep_strings=True):
        stripped = line.lstrip()
        if not stripped.startswith("#include"):
            continue
        rest = stripped[len("#include"):].lstrip()
        if rest.startswith('"'):
            end_quote = rest.find('"', 1)
            if end_quote != -1:
                targets.append(rest[1:end_quote])
    return targets


def build_include_index(root: Path, entry_dme: str = "tgstation.dme") -> IncludeIndex:
    """Walk `#include` directives starting from `entry_dme` and record path mappings/collisions."""
    index = IncludeIndex()
    start_rel = normalize_path(entry_dme)
    if not start_rel or not (root / start_rel).is_file():
        return index

    pending: list[str] = [start_rel]
    visited: set[str] = set()

    while pending:
        current_rel = pending.pop()
        if current_rel in visited or not (root / current_rel).is_file():
            continue
        visited.add(current_rel)

        try:
            text = (root / current_rel).read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        if "#include" not in text:
            continue

        parent_dir = posixpath.dirname(current_rel)
        for raw_target in reversed(extract_include_targets(text)):
            raw_inc = normalize_path(raw_target)
            if not raw_inc:
                continue
            resolved_rel = normalize_path(posixpath.join(parent_dir, raw_inc)) if parent_dir else raw_inc
            if not resolved_rel or resolved_rel == ".." or resolved_rel.startswith("../"):
                continue
            if resolved_rel.endswith(".dm"):
                index.raw_to_paths.setdefault(raw_inc, set()).add(resolved_rel)
            if resolved_rel.endswith((".dm", ".dme")) and resolved_rel not in visited:
                pending.append(resolved_rel)

    for raw_inc in sorted(index.raw_to_paths):
        resolved_paths = index.raw_to_paths[raw_inc]
        if len(resolved_paths) == 1:
            only_path = next(iter(resolved_paths))
            if only_path not in index.colliding_paths:
                index.path_to_raw[only_path] = raw_inc
        else:
            for colliding_path in resolved_paths:
                index.colliding_paths[colliding_path] = raw_inc
                index.path_to_raw.pop(colliding_path, None)

    return index


def resolve_file_coverage(
    file_path: str, lcov: dict[str, dict[int, int]], include_index: IncludeIndex
) -> dict[int, int]:
    """Find LCOV line-hit map for a repo-relative `.dm` file, warning on `#include` collisions."""
    normalized = normalize_path(file_path)
    if normalized in include_index.colliding_paths:
        raw_inc = include_index.colliding_paths[normalized]
        joined = ", ".join(sorted(include_index.raw_to_paths[raw_inc]))
        print(f'WARNING: #include collision for "{normalized}" ("{raw_inc}" -> {joined})', file=sys.stderr)
        return {}

    if normalized in lcov:
        mapped = include_index.raw_to_paths.get(normalized)
        if mapped is None or len(mapped) == 1:
            return lcov[normalized]

    raw_inc = include_index.path_to_raw.get(normalized)
    return lcov.get(raw_inc, {}) if raw_inc else {}


def parse_diff_text(diff_text: str) -> dict[str, set[int]]:
    """Parse `git diff -U0` output into `{repo_relative_dm_path: {added_line_numbers}}`."""
    changed: dict[str, set[int]] = {}
    current_file: str | None = None
    lineno = 0

    for line in diff_text.splitlines():
        if line.startswith("+++ b/"):
            path = normalize_path(line[6:])
            current_file = path if path.endswith(".dm") else None
            if current_file:
                changed.setdefault(current_file, set())
        elif line.startswith("+++ "):
            current_file = None
        elif current_file:
            hunk = HUNK_RE.match(line)
            if hunk:
                lineno = int(hunk.group(1))
            elif line.startswith("+") and not line.startswith("+++"):
                changed[current_file].add(lineno)
                lineno += 1
            elif line.startswith(" "):
                lineno += 1

    return {path: lines for path, lines in changed.items() if lines}


def read_git_diff(root: Path, base_ref: str, head_ref: str = "HEAD") -> dict[str, set[int]]:
    cmd = [
        "git", "diff", "-U0", "--no-ext-diff",
        "--src-prefix=a/", "--dst-prefix=b/", "--diff-filter=AMR",
        base_ref, head_ref, "--", "*.dm",
    ]
    result = subprocess.run(
        cmd, cwd=root, check=True, capture_output=True, text=True, encoding="utf-8", errors="replace"
    )
    return parse_diff_text(result.stdout)


def has_executable_overlap(changed_lines: set[int], line_hits: dict[int, int]) -> bool:
    return bool(changed_lines & line_hits.keys())


def collect_stage1_inputs(
    root: Path, lcov_path: Path, base_ref: str, entry_dme: str = "tgstation.dme"
) -> list[FileDiffInput]:
    """Collect diff, LCOV, `#include` resolution, and DM proc spans for changed files."""
    changed_by_file = read_git_diff(root, base_ref=base_ref)
    lcov = parse_lcov(lcov_path)
    if not changed_by_file or not lcov:
        return []

    include_index = build_include_index(root, entry_dme=entry_dme)
    inputs: list[FileDiffInput] = []

    for file_path in sorted(changed_by_file):
        changed_lines = changed_by_file[file_path]
        line_hits = resolve_file_coverage(file_path, lcov, include_index)
        if not line_hits or not has_executable_overlap(changed_lines, line_hits):
            continue

        full_path = root / file_path
        proc_spans: list[ProcSpan] = []
        if full_path.is_file():
            proc_spans = parse_dm_procs(full_path.read_text(encoding="utf-8", errors="replace"))
        inputs.append(FileDiffInput(file_path, changed_lines, line_hits, proc_spans))

    return inputs

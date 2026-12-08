#!/usr/bin/env python3
"""Compute PR diff coverage from auxtools LCOV output, grouped by DM type and proc."""

from __future__ import annotations

import argparse
import dataclasses
import json
import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

COMMENT_MARKER = "<!-- bandastation-coverage-report -->"

HUNK_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@")
TOP_PROC_RE = re.compile(
    r"^(/proc/(?:operator[^\s(]+|[A-Za-z0-9_]+)|/[A-Za-z0-9_/]+/(?:proc|verb)/(?:operator[^\s(]+|[A-Za-z0-9_]+)|/[A-Za-z0-9_/]+/[A-Za-z0-9_]+)\s*\("
)
TOP_TYPE_RE = re.compile(r"^(/[A-Za-z0-9_/]+)\s*(?://.*)?$")
INDENTED_PROC_RE = re.compile(r"^(\t+)((?:(?:proc|verb)/)?(?:operator[^\s(]+|[A-Za-z0-9_]+))\s*\(")
INDENTED_SUBTYPE_RE = re.compile(r"^(\t+)([A-Za-z0-9_/]+)\s*(?://.*)?$")
NON_TYPE_KEYWORDS = {
    "var",
    "tmp",
    "const",
    "static",
    "global",
    "return",
    "if",
    "else",
    "for",
    "while",
    "do",
    "switch",
    "break",
    "continue",
    "spawn",
    "try",
    "catch",
    "throw",
    "del",
    "set",
    "proc",
    "verb",
}


@dataclasses.dataclass
class ProcSpan:
    type_path: str
    proc_name: str
    start_line: int
    end_line: int


@dataclasses.dataclass
class ProcCoverage:
    file_path: str
    type_path: str
    proc_name: str
    is_new: bool
    never_called: bool
    covered_lines: list[int]
    uncovered_lines: list[int]

    @property
    def total(self) -> int:
        return len(self.covered_lines) + len(self.uncovered_lines)

    @property
    def percent(self) -> float:
        return (len(self.covered_lines) / self.total * 100.0) if self.total else 100.0


def normalize_path(path: str) -> str:
    p = path.strip().replace("\\", "/")
    if p.startswith("./"):
        p = p[2:]
    return p


def parse_lcov(lcov_text: str) -> dict[str, dict[int, int]]:
    """Parse LCOV tracefile into {relative_path: {line_no: hit_count}}."""
    coverage: dict[str, dict[int, int]] = {}
    current_file: str | None = None

    for raw_line in lcov_text.splitlines():
        line = raw_line.strip()
        if line.startswith("SF:"):
            current_file = normalize_path(line[3:])
            coverage.setdefault(current_file, {})
        elif line.startswith("DA:") and current_file is not None:
            parts = line[3:].split(",")
            if len(parts) >= 2:
                try:
                    line_no = int(parts[0])
                    hits = int(parts[1])
                except ValueError:
                    continue
                prev = coverage[current_file].get(line_no, 0)
                coverage[current_file][line_no] = prev + hits
        elif line == "end_of_record":
            current_file = None

    return coverage


def parse_unified_diff(diff_text: str) -> dict[str, set[int]]:
    """Parse `git diff -U0` output into {file_path: set_of_added_or_modified_line_numbers}."""
    changed: dict[str, set[int]] = {}
    current_file: str | None = None
    current_new_line = 0

    for line in diff_text.splitlines():
        if line.startswith("+++ b/"):
            path = normalize_path(line[6:])
            current_file = path if path.endswith(".dm") else None
            if current_file is not None:
                changed.setdefault(current_file, set())
            continue
        if line.startswith("+++ /dev/null"):
            current_file = None
            continue
        if current_file is None:
            continue

        hunk = HUNK_RE.match(line)
        if hunk:
            current_new_line = int(hunk.group(1))
            continue

        if line.startswith("+") and not line.startswith("+++"):
            changed[current_file].add(current_new_line)
            current_new_line += 1
        elif line.startswith(" "):
            current_new_line += 1

    return {k: v for k, v in changed.items() if v}


def split_top_proc_header(full_path: str) -> tuple[str, str]:
    """Split `/obj/cake/proc/eat` -> (`/obj/cake`, `proc/eat`), `/proc/foo` -> (`(global)`, `/proc/foo`)."""
    if full_path.startswith("/proc/"):
        return "(global)", full_path

    for marker in ("/proc/", "/verb/"):
        idx = full_path.find(marker)
        if idx != -1:
            return full_path[:idx], full_path[idx + 1 :]

    slash_idx = full_path.rfind("/")
    if slash_idx > 0:
        return full_path[:slash_idx], full_path[slash_idx + 1 :]
    return "(global)", full_path


STRING_LITERAL_RE = re.compile(r'"[^"\\]*(?:\\.[^"\\]*)*"')


def _paren_delta(raw_line: str) -> int:
    code_part = STRING_LITERAL_RE.sub("", raw_line).split("//", 1)[0]
    return code_part.count("(") - code_part.count(")")


def parse_dm_procs(source_text: str) -> list[ProcSpan]:
    """Extract approximate (type_path, proc_name, start_line, end_line) spans from a DM file."""
    lines = source_text.splitlines()
    spans: list[ProcSpan] = []

    # Stack of (indent_level, type_path) for nested type blocks
    type_stack: list[tuple[int, str]] = []
    # Active proc: (indent_level, type_path, proc_name, start_line)
    active_proc: tuple[int, str, str, int] | None = None
    header_paren_depth = 0
    in_block_comment = False

    def close_active_proc(end_line: int) -> None:
        nonlocal active_proc, header_paren_depth
        if active_proc is not None:
            _, tpath, pname, start = active_proc
            spans.append(ProcSpan(tpath, pname, start, max(start, end_line)))
            active_proc = None
            header_paren_depth = 0

    for idx, raw_line in enumerate(lines, 1):
        stripped = raw_line.strip()
        if not stripped:
            continue

        if in_block_comment:
            if "*/" in stripped:
                in_block_comment = False
            continue
        if stripped.startswith("/*"):
            if "*/" not in stripped[2:]:
                in_block_comment = True
            continue
        if stripped.startswith("//") or stripped.startswith("#"):
            continue

        indent = len(raw_line) - len(raw_line.lstrip("\t"))

        # Handle multiline proc parameter list before checking indent-based proc end
        if active_proc is not None and header_paren_depth > 0:
            header_paren_depth = max(0, header_paren_depth + _paren_delta(raw_line))
            continue

        # If we are inside an active proc and see a non-empty line at <= proc indent, close it
        if active_proc is not None and indent <= active_proc[0]:
            close_active_proc(idx - 1)

        if active_proc is not None:
            continue

        if indent == 0:
            type_stack.clear()
            m_proc = TOP_PROC_RE.match(raw_line)
            if m_proc:
                tpath, pname = split_top_proc_header(m_proc.group(1))
                active_proc = (0, tpath, pname, idx)
                header_paren_depth = max(0, _paren_delta(raw_line))
                continue
            m_type = TOP_TYPE_RE.match(raw_line)
            if m_type:
                type_stack.append((0, m_type.group(1)))
            continue

        # Indented line outside an active proc: pop deeper/equal type frames
        while type_stack and type_stack[-1][0] >= indent:
            type_stack.pop()

        if not type_stack:
            continue

        m_ind_proc = INDENTED_PROC_RE.match(raw_line)
        if m_ind_proc:
            pname = m_ind_proc.group(2)
            base_word = pname.split("/", 1)[0]
            if base_word not in {"if", "for", "while", "switch", "return", "spawn", "catch"}:
                active_proc = (indent, type_stack[-1][1], pname, idx)
                header_paren_depth = max(0, _paren_delta(raw_line))
                continue

        m_sub = INDENTED_SUBTYPE_RE.match(raw_line)
        if m_sub:
            token = m_sub.group(2)
            first_seg = token.split("/", 1)[0]
            if first_seg not in NON_TYPE_KEYWORDS and "=" not in stripped:
                parent_type = type_stack[-1][1].rstrip("/")
                type_stack.append((indent, f"{parent_type}/{token.lstrip('/')}"))

    if active_proc is not None:
        close_active_proc(len(lines))

    return spans


def format_line_ranges(lines: list[int]) -> str:
    if not lines:
        return ""
    sorted_lines = sorted(set(lines))
    ranges: list[str] = []
    start = prev = sorted_lines[0]
    for ln in sorted_lines[1:]:
        if ln == prev + 1:
            prev = ln
        else:
            ranges.append(f"{start}" if start == prev else f"{start}-{prev}")
            start = prev = ln
    ranges.append(f"{start}" if start == prev else f"{start}-{prev}")
    return ", ".join(ranges)


def resolve_lcov_file(
    file_path: str,
    lcov: dict[str, dict[int, int]],
    repo_root: Path,
) -> dict[int, int]:
    """Resolve repo-relative path to its LCOV record.

    DreamMaker writes the verbatim `#include` path into DbgFile opcodes, so files
    included from `modular_bandastation/<modpack>/_<modpack>.dme` appear in LCOV
    relative to that `.dme` (e.g. `code/vampire_bite.dm` or `../objects/code/...`)
    rather than `modular_bandastation/...`.
    """
    if file_path in lcov:
        return lcov[file_path]

    parts = file_path.split("/")
    if parts[0] != "modular_bandastation" or len(parts) < 3:
        return {}

    # Try stripping `modular_bandastation/` and `modular_bandastation/<modpack>/`
    for start in (2, 1):
        candidate = "/".join(parts[start:])
        if candidate in lcov and not (repo_root / candidate).is_file():
            return lcov[candidate]

    # Fallback for relative `../<modpack>/...` includes
    tail = "/".join(parts[1:])
    for lcov_key, hits in lcov.items():
        if lcov_key.startswith("../") and lcov_key.lstrip("./") == tail:
            return hits

    return {}


def compute_diff_coverage(
    lcov: dict[str, dict[int, int]],
    changed_lines_by_file: dict[str, set[int]],
    repo_root: Path,
) -> tuple[list[ProcCoverage], int, int]:
    """Compute per-proc diff coverage and total (covered, executable) counts."""
    proc_results: list[ProcCoverage] = []
    total_covered = 0
    total_executable = 0

    for file_path in sorted(changed_lines_by_file):
        changed_lines = changed_lines_by_file[file_path]
        file_cov = resolve_lcov_file(file_path, lcov, repo_root)
        if not file_cov:
            continue

        executable_changed = sorted(ln for ln in changed_lines if ln in file_cov)
        if not executable_changed:
            continue

        abs_file = repo_root / file_path
        spans = parse_dm_procs(abs_file.read_text(encoding="utf-8", errors="replace")) if abs_file.is_file() else []

        grouped: dict[tuple[str, str, bool, bool], tuple[list[int], list[int]]] = defaultdict(lambda: ([], []))
        for ln in executable_changed:
            hits = file_cov[ln]
            matched_span: ProcSpan | None = None
            for sp in spans:
                if sp.start_line <= ln <= sp.end_line:
                    matched_span = sp
                    break

            if matched_span is not None:
                span_exec_lines = [
                    lno for lno in file_cov if matched_span.start_line <= lno <= matched_span.end_line
                ]
                is_new = (
                    matched_span.start_line in changed_lines
                    and bool(span_exec_lines)
                    and all(lno in changed_lines for lno in span_exec_lines)
                )
                never_called = bool(span_exec_lines) and all(
                    file_cov[lno] == 0 for lno in span_exec_lines
                )
                key = (matched_span.type_path, matched_span.proc_name, is_new, never_called)
            else:
                key = ("(file-level)", file_path, False, hits == 0)

            cov_list, uncov_list = grouped[key]
            if hits > 0:
                cov_list.append(ln)
                total_covered += 1
            else:
                uncov_list.append(ln)
            total_executable += 1

        for (tpath, pname, is_new, never_called), (cov_list, uncov_list) in sorted(grouped.items()):
            proc_results.append(
                ProcCoverage(
                    file_path=file_path,
                    type_path=tpath,
                    proc_name=pname,
                    is_new=is_new,
                    never_called=never_called,
                    covered_lines=cov_list,
                    uncovered_lines=uncov_list,
                )
            )

    return proc_results, total_covered, total_executable


def render_markdown(
    proc_results: list[ProcCoverage],
    total_covered: int,
    total_executable: int,
    map_name: str,
    commit_sha: str,
) -> str:
    lines: list[str] = [COMMENT_MARKER]

    if total_executable == 0:
        lines.append("## PR Diff Coverage: N/A")
        lines.append("")
        lines.append(
            f"В этом PR нет изменённых исполняемых строк `.dm` (карта: `{map_name}`, коммит `{commit_sha[:7]}`)."
        )
        return "\n".join(lines) + "\n"

    pct = total_covered / total_executable * 100.0
    lines.append(f"## PR Diff Coverage: **{pct:.1f}%** ({total_covered}/{total_executable} строк)")
    lines.append("")
    lines.append(
        f"Карта: `{map_name}` | Коммит: `{commit_sha[:7]}` | "
        f"Затронуто проков с исполняемым кодом: **{len(proc_results)}**"
    )
    lines.append("")

    zero_procs = [p for p in proc_results if p.never_called]
    if zero_procs:
        lines.append(f"### Невызванные проки (0%): {len(zero_procs)}")
        lines.append("")
        for p in sorted(zero_procs, key=lambda x: (x.type_path, x.proc_name)):
            tag = "NEW" if p.is_new else "CHANGED"
            lines.append(
                f"- `{p.type_path}` → `[{tag}] {p.proc_name}` — `0/{p.total}` (`{p.file_path}`: {format_line_ranges(p.uncovered_lines)})"
            )
        lines.append("")

    by_type: dict[str, list[ProcCoverage]] = defaultdict(list)
    for p in proc_results:
        by_type[p.type_path].append(p)

    # Sort types: lowest coverage first, then alphabetically
    def type_sort_key(item: tuple[str, list[ProcCoverage]]) -> tuple[float, str]:
        tpath, plist = item
        cov = sum(len(x.covered_lines) for x in plist)
        tot = sum(x.total for x in plist)
        return (cov / tot if tot else 1.0, tpath)

    lines.append("<details>")
    lines.append("<summary>Подробная разбивка по типам и прокам</summary>")
    lines.append("")

    for tpath, plist in sorted(by_type.items(), key=type_sort_key):
        t_cov = sum(len(x.covered_lines) for x in plist)
        t_tot = sum(x.total for x in plist)
        t_pct = t_cov / t_tot * 100.0 if t_tot else 100.0
        lines.append(f"#### `{tpath}` ({t_pct:.1f}%, {t_cov}/{t_tot})")
        lines.append("| Статус | Proc | Покрытие | Непокрытые строки | Файл |")
        lines.append("| --- | --- | --- | --- | --- |")
        for p in sorted(plist, key=lambda x: (x.percent, x.proc_name)):
            tag = "NEW" if p.is_new else "CHANGED"
            uncov = format_line_ranges(p.uncovered_lines) or "—"
            lines.append(
                f"| `{tag}` | `{p.proc_name}` | {p.percent:.0f}% ({len(p.covered_lines)}/{p.total}) | {uncov} | `{p.file_path}` |"
            )
        lines.append("")

    lines.append("</details>")
    lines.append("")
    lines.append(
        "> ℹ️ *Примечание:* метрика показывает исполнение строк при прогоне юнит-тестов (`auxtools --lcov`). "
        "`Initialize()`/`Destroy()` большинства атомов автоматически выполняются в `create_and_destroy`."
    )

    return "\n".join(lines) + "\n"


def get_git_diff(base_ref: str) -> str:
    try:
        mb = subprocess.run(
            ["git", "merge-base", base_ref, "HEAD"],
            check=True,
            capture_output=True,
            text=True,
            encoding="utf-8",
        )
        resolved_base = mb.stdout.strip()
    except subprocess.CalledProcessError:
        resolved_base = base_ref

    proc = subprocess.run(
        ["git", "diff", "-U0", "--diff-filter=AMR", resolved_base, "HEAD", "--", "*.dm"],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    return proc.stdout


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lcov", required=True, help="Path to LCOV tracefile (coverage.info).")
    parser.add_argument("--base-ref", default="origin/master", help="Git base ref for diff.")
    parser.add_argument("--diff-file", default=None, help="Optional precomputed `git diff -U0` file.")
    parser.add_argument("--repo-root", default=".", help="Repository root directory.")
    parser.add_argument("--map-name", default="runtimestation_minimal", help="Map name used for run.")
    parser.add_argument("--commit-sha", default="HEAD", help="PR head commit SHA.")
    parser.add_argument("--output-md", default=None, help="Write Markdown report to this file.")
    parser.add_argument("--output-json", default=None, help="Write JSON summary to this file.")
    args = parser.parse_args()

    lcov_text = Path(args.lcov).read_text(encoding="utf-8", errors="replace")
    diff_text = (
        Path(args.diff_file).read_text(encoding="utf-8", errors="replace")
        if args.diff_file
        else get_git_diff(args.base_ref)
    )

    lcov = parse_lcov(lcov_text)
    changed = parse_unified_diff(diff_text)
    proc_results, covered, total = compute_diff_coverage(lcov, changed, Path(args.repo_root))
    md = render_markdown(proc_results, covered, total, args.map_name, args.commit_sha)

    if args.output_md:
        Path(args.output_md).parent.mkdir(parents=True, exist_ok=True)
        Path(args.output_md).write_text(md, encoding="utf-8")
    else:
        print(md)

    if args.output_json:
        summary = {
            "covered_lines": covered,
            "executable_lines": total,
            "percent": round(covered / total * 100.0, 2) if total else None,
            "uncovered_procs": [
                {
                    "type": p.type_path,
                    "proc": p.proc_name,
                    "is_new": p.is_new,
                    "file": p.file_path,
                    "uncovered_lines": p.uncovered_lines,
                }
                for p in proc_results
                if p.never_called
            ],
        }
        Path(args.output_json).parent.mkdir(parents=True, exist_ok=True)
        Path(args.output_json).write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())

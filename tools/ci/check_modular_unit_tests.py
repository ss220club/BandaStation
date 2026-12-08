#!/usr/bin/env python3
"""Linter for modular BandaStation unit tests and upstream unit_tests protection."""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

MODULAR_ROOT = Path("modular_bandastation")
UNIT_TESTS_HUB = MODULAR_ROOT / "unit_tests"
HUB_DME = UNIT_TESTS_HUB / "_unit_tests.dme"
HUB_DESCRIPTOR = UNIT_TESTS_HUB / "_unit_tests.dm"
UPSTREAM_UNIT_TESTS_DIR = Path("code/modules/unit_tests")

UNIT_TEST_LINE_RE = re.compile(r"^(/datum/unit_test(?:/[A-Za-z0-9_]+)+)(\s*\(|\s*(?://.*)?$)")
INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"')
IF_GUARD_RE = re.compile(
    r"^\s*#if\s+defined\(UNIT_TESTS\)\s*\|\|\s*defined\(SPACEMAN_DMM\)\s*(?://.*)?$"
)
ANY_IF_RE = re.compile(r"^\s*#if(?:def|ndef)?\b")
ELSE_OR_ELIF_RE = re.compile(r"^\s*#(?:else|elif)\b")
ENDIF_RE = re.compile(r"^\s*#endif\b")


def extract_unit_test_types(text: str) -> set[str]:
    """Return all /datum/unit_test/<...> typepaths declared at top level in DM text."""
    types: set[str] = set()
    for line in text.splitlines():
        match = UNIT_TEST_LINE_RE.match(line)
        if not match:
            continue
        type_path = match.group(1)
        is_proc_header = "(" in match.group(2)

        for marker in ("/proc/", "/verb/"):
            idx = type_path.find(marker)
            if idx != -1:
                type_path = type_path[:idx]
                is_proc_header = False
                break

        if is_proc_header:
            parts = type_path.split("/")
            if len(parts) > 3:
                type_path = "/".join(parts[:-1])

        if type_path != "/datum/unit_test":
            types.add(type_path)
    return types


def parse_hub_dme(dme_path: Path) -> tuple[set[str], list[str]]:
    """Return guarded includes from _unit_tests.dme and any structural errors."""
    errors: list[str] = []
    if not dme_path.is_file():
        return set(), [f"Missing hub DME file: {dme_path.as_posix()}"]

    guarded_includes: set[str] = set()
    guard_depth: int | None = None
    in_guard_true_branch = False
    depth = 0
    for line_no, line in enumerate(dme_path.read_text(encoding="utf-8").splitlines(), 1):
        if IF_GUARD_RE.match(line):
            depth += 1
            if guard_depth is None:
                guard_depth = depth
                in_guard_true_branch = True
            continue
        if ANY_IF_RE.match(line):
            depth += 1
            continue
        if ELSE_OR_ELIF_RE.match(line):
            if guard_depth == depth:
                in_guard_true_branch = False
            continue
        if ENDIF_RE.match(line):
            if guard_depth == depth:
                guard_depth = None
                in_guard_true_branch = False
            depth = max(0, depth - 1)
            continue
        match = INCLUDE_RE.match(line)
        if not match:
            continue
        inc = match.group(1).replace("\\", "/")
        if inc == "_unit_tests.dm":
            continue
        if not in_guard_true_branch:
            errors.append(
                f"{dme_path.as_posix()}:{line_no}: `#include \"{inc}\"` must be inside "
                "`#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)`."
            )
            continue
        target = (UNIT_TESTS_HUB / inc).resolve()
        hub_resolved = UNIT_TESTS_HUB.resolve()
        if ".." in Path(inc).parts or not target.is_relative_to(hub_resolved):
            errors.append(
                f"{dme_path.as_posix()}:{line_no}: `#include \"{inc}\"` must stay inside "
                f"`{UNIT_TESTS_HUB.as_posix()}/`."
            )
            continue
        if not target.is_file():
            errors.append(
                f"{dme_path.as_posix()}:{line_no}: included file does not exist: {(UNIT_TESTS_HUB / inc).as_posix()}"
            )
            continue
        guarded_includes.add(inc)

    return guarded_includes, errors


def check_modular_hub() -> list[str]:
    errors: list[str] = []
    if not UNIT_TESTS_HUB.is_dir():
        return [f"Missing modular unit tests hub directory: {UNIT_TESTS_HUB.as_posix()}"]

    valid_modpacks = {
        p.name
        for p in MODULAR_ROOT.iterdir()
        if p.is_dir() and p.name != "unit_tests"
    }

    included_rel_paths, dme_errors = parse_hub_dme(HUB_DME)
    errors.extend(dme_errors)

    for dm_file in sorted(UNIT_TESTS_HUB.rglob("*.dm")):
        if dm_file == HUB_DESCRIPTOR:
            continue

        rel_from_hub = dm_file.relative_to(UNIT_TESTS_HUB)
        rel_posix = rel_from_hub.as_posix()
        parts = rel_from_hub.parts

        if len(parts) < 2:
            errors.append(
                f"{dm_file.as_posix()}: modular unit tests must live in "
                "`modular_bandastation/unit_tests/<modpack>/<file>.dm`."
            )
            continue

        modpack = parts[0]
        if modpack not in valid_modpacks:
            errors.append(
                f"{dm_file.as_posix()}: directory `{modpack}` does not match any modpack "
                f"under `{MODULAR_ROOT.as_posix()}/`."
            )

        if rel_posix not in included_rel_paths:
            errors.append(
                f"{dm_file.as_posix()}: file is not included in `{HUB_DME.as_posix()}` "
                f"(`#include \"{rel_posix}\"`)."
            )

        expected_re = re.compile(
            rf"^/datum/unit_test/banda/{re.escape(modpack)}__[A-Za-z0-9_]+$"
        )
        text = dm_file.read_text(encoding="utf-8")
        for test_type in sorted(extract_unit_test_types(text)):
            if not expected_re.match(test_type):
                errors.append(
                    f"{dm_file.as_posix()}: unit test `{test_type}` must match "
                    f"`/datum/unit_test/banda/{modpack}__<case>` (no extra `/` segments)."
                )

    return errors


def is_upstream_merge_pr() -> bool:
    head_ref = os.environ.get("GITHUB_HEAD_REF", "")
    head_repo = os.environ.get("PR_HEAD_REPO", "")
    target_repo = os.environ.get("GITHUB_REPOSITORY", "")
    return bool(target_repo) and head_repo == target_repo and head_ref == "merge-upstream"


def run_git(args: list[str]) -> str:
    proc = subprocess.run(
        ["git", *args],
        check=True,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    return proc.stdout


def resolve_diff_base(base_ref: str) -> str:
    try:
        return run_git(["merge-base", base_ref, "HEAD"]).strip()
    except subprocess.CalledProcessError:
        return base_ref


def check_upstream_unit_tests_diff(base_ref: str) -> list[str]:
    if is_upstream_merge_pr():
        print("Skipping upstream unit_tests ban check for upstream merge PR.")
        return []

    errors: list[str] = []
    resolved_base = resolve_diff_base(base_ref)

    name_status = run_git(
        ["diff", "--name-status", resolved_base, "HEAD", "--", UPSTREAM_UNIT_TESTS_DIR.as_posix()]
    )
    for raw_line in name_status.splitlines():
        if not raw_line.strip():
            continue
        parts = raw_line.split("\t")
        status = parts[0]
        file_path = parts[-1]
        if not file_path.endswith(".dm"):
            continue

        if status.startswith("A"):
            errors.append(
                f"{file_path}: adding new unit test files in `{UPSTREAM_UNIT_TESTS_DIR.as_posix()}/` "
                f"is forbidden. Put BandaStation tests in `{UNIT_TESTS_HUB.as_posix()}/<modpack>/`."
            )
            continue

        if status.startswith(("M", "R")):
            old_path = parts[1] if status.startswith("R") else file_path
            try:
                old_text = run_git(["show", f"{resolved_base}:{old_path}"])
            except subprocess.CalledProcessError:
                old_text = ""
            new_path = Path(file_path)
            if not new_path.is_file():
                continue
            new_text = new_path.read_text(encoding="utf-8")
            added_types = extract_unit_test_types(new_text) - extract_unit_test_types(old_text)
            for test_type in sorted(added_types):
                errors.append(
                    f"{file_path}: adding new unit test `{test_type}` in upstream "
                    f"`{UPSTREAM_UNIT_TESTS_DIR.as_posix()}/` is forbidden. "
                    f"Use `{UNIT_TESTS_HUB.as_posix()}/<modpack>/` instead."
                )

    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--base-ref",
        default=None,
        help="Git base ref (e.g. origin/master) to enforce no new upstream unit tests.",
    )
    args = parser.parse_args()

    errors = check_modular_hub()
    if args.base_ref:
        errors.extend(check_upstream_unit_tests_diff(args.base_ref))

    if errors:
        print("Modular unit test check failed:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print("Modular unit test check passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

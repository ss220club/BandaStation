#!/usr/bin/env python3
"""Linter for modular BandaStation unit tests and upstream unit_tests protection."""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

MODULAR_ROOT = Path("modular_bandastation")
HUB = MODULAR_ROOT / "unit_tests"
HUB_DME = HUB / "_unit_tests.dme"
UNIT_TEST_LINE_RE = re.compile(r"^(/datum/unit_test(?:/[A-Za-z0-9_]+)+)(\s*\(|\s*(?://.*)?$)")
INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+)"')
IF_GUARD_RE = re.compile(r"^\s*#if\s+defined\(UNIT_TESTS\)\s*\|\|\s*defined\(SPACEMAN_DMM\)\s*(?://.*)?$")
ANY_IF_RE = re.compile(r"^\s*#if(?:def|ndef)?\b")
ELSE_RE = re.compile(r"^\s*#(?:else|elif)\b")
ENDIF_RE = re.compile(r"^\s*#endif\b")


def extract_unit_test_types(text: str) -> set[str]:
    types: set[str] = set()
    for line in text.splitlines():
        m = UNIT_TEST_LINE_RE.match(line)
        if not m:
            continue
        tp, is_proc = m.group(1), "(" in m.group(2)
        for marker in ("/proc/", "/verb/"):
            if marker in tp:
                tp, is_proc = tp.split(marker, 1)[0], False
                break
        if is_proc and tp.count("/") > 3:
            tp = tp.rsplit("/", 1)[0]
        if tp != "/datum/unit_test":
            types.add(tp)
    return types


def parse_hub_dme(dme_path: Path) -> tuple[set[str], list[str]]:
    if not dme_path.is_file():
        return set(), [f"Missing hub DME: {dme_path.as_posix()}"]
    hub_root = dme_path.parent.resolve()
    includes, errors = set(), []
    guard_depth, in_guard, depth = None, False, 0

    for lineno, line in enumerate(dme_path.read_text(encoding="utf-8").splitlines(), 1):
        if IF_GUARD_RE.match(line):
            depth += 1
            if guard_depth is None:
                guard_depth, in_guard = depth, True
        elif ANY_IF_RE.match(line):
            depth += 1
        elif ELSE_RE.match(line):
            if guard_depth == depth:
                in_guard = False
        elif ENDIF_RE.match(line):
            if guard_depth == depth:
                guard_depth, in_guard = None, False
            depth = max(0, depth - 1)
        elif m := INCLUDE_RE.match(line):
            inc = m.group(1).replace("\\", "/")
            if inc == "_unit_tests.dm":
                continue
            if not in_guard:
                errors.append(f'{dme_path.as_posix()}:{lineno}: `#include "{inc}"` must be inside UNIT_TESTS guard.')
                continue
            target = (dme_path.parent / inc).resolve()
            if ".." in Path(inc).parts or not target.is_relative_to(hub_root):
                errors.append(f'{dme_path.as_posix()}:{lineno}: `#include "{inc}"` escapes unit_tests hub.')
            elif not target.is_file():
                errors.append(f'{dme_path.as_posix()}:{lineno}: missing included file `{inc}`.')
            elif inc in includes:
                errors.append(f'{dme_path.as_posix()}:{lineno}: duplicate `#include "{inc}"`.')
            else:
                includes.add(inc)
    return includes, errors


def check_hub() -> list[str]:
    modpacks = {
        m.group(1).split("/", 1)[0]
        for line in (MODULAR_ROOT / "modular_bandastation.dme").read_text(encoding="utf-8").splitlines()
        if (m := INCLUDE_RE.match(line)) and "/" in m.group(1) and not m.group(1).startswith("unit_tests/")
    }
    includes, errors = parse_hub_dme(HUB_DME)

    for dm in sorted(HUB.rglob("*.dm")):
        if dm.name == "_unit_tests.dm":
            continue
        rel = dm.relative_to(HUB)
        if len(rel.parts) < 2 or rel.parts[0] not in modpacks:
            errors.append(f"{dm.as_posix()}: must live under `modular_bandastation/unit_tests/<modpack>/`.")
            continue
        if rel.as_posix() not in includes:
            errors.append(f'{dm.as_posix()}: not included in `{HUB_DME.as_posix()}`.')
        modpack_id = rel.parts[0].lstrip("~_")
        expected = re.compile(rf"^/datum/unit_test/banda/{re.escape(modpack_id)}__[A-Za-z0-9_]+$")
        types = sorted(extract_unit_test_types(dm.read_text(encoding="utf-8")))
        if not types:
            errors.append(f"{dm.as_posix()}: no `/datum/unit_test/banda/{modpack_id}__<case>` declared.")
        for tp in types:
            if not expected.match(tp):
                errors.append(f"{dm.as_posix()}: `{tp}` must match `/datum/unit_test/banda/{modpack_id}__<case>`.")
    return errors


def git(*args: str) -> str:
    return subprocess.run(["git", *args], check=True, capture_output=True, text=True, encoding="utf-8", errors="replace").stdout


def check_diff(base_ref: str) -> list[str]:
    errors: list[str] = []
    for raw in git("diff", "--no-renames", "--name-status", base_ref, "HEAD", "--", "*.dm").splitlines():
        if not raw.strip():
            continue
        status, path = raw.split("\t", 1)
        if path.startswith("modular_bandastation/unit_tests/"):
            continue
        if status == "A" and path.startswith("code/modules/unit_tests/"):
            errors.append(f"{path}: new unit tests must be added under `modular_bandastation/unit_tests/<modpack>/`.")
            continue
        if status in {"A", "M"} and Path(path).is_file():
            old = git("show", f"{base_ref}:{path}") if status == "M" else ""
            for tp in sorted(extract_unit_test_types(Path(path).read_text(encoding="utf-8")) - extract_unit_test_types(old)):
                errors.append(f"{path}: new unit test `{tp}` must live under `modular_bandastation/unit_tests/<modpack>/`.")
    return errors


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--base-ref", default=None)
    args = ap.parse_args()
    errors = check_hub() + (check_diff(args.base_ref) if args.base_ref else [])
    if errors:
        print("\n".join(f"- {e}" for e in errors), file=sys.stderr)
        return 1
    print("Modular unit test check passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

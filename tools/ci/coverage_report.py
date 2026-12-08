#!/usr/bin/env python3
"""Generate PR diff coverage Markdown from auxtools LCOV, grouped by DM type and proc."""

from __future__ import annotations

import argparse
import re
import subprocess
from collections import defaultdict
from pathlib import Path

MARKER = "<!-- bandastation-coverage-report -->"
HUNK_RE = re.compile(r"^@@ -\d+(?:,\d+)? \+(\d+)(?:,\d+)? @@")
TOP_PROC_RE = re.compile(
    r"^(/proc/(?:operator[^\s(]+|[A-Za-z0-9_]+)|/[A-Za-z0-9_/]+/(?:proc|verb)/(?:operator[^\s(]+|[A-Za-z0-9_]+)|/[A-Za-z0-9_/]+/[A-Za-z0-9_]+)\s*\("
)
VERB_MACRO_RE = re.compile(r"^(?:ADMIN_VERB|GAME_VERB)[A-Z0-9_]*\s*\(\s*([A-Za-z0-9_]+)")
INCLUDE_RE = re.compile(r'^\s*#include\s+"([^"]+\.dm)"', re.MULTILINE)
STR_RE = re.compile(r'"[^"\\]*(?:\\.[^"\\]*)*"')


def norm(p: str) -> str:
    p = p.strip().replace("\\", "/")
    return p[2:] if p.startswith("./") else p


def parse_lcov(path: Path) -> dict[str, dict[int, int]]:
    cov: dict[str, dict[int, int]] = {}
    cur: str | None = None
    for line in (r.strip() for r in path.read_text(encoding="utf-8", errors="replace").splitlines()):
        if line.startswith("SF:"):
            cur = norm(line[3:])
            cov.setdefault(cur, {})
        elif line.startswith("DA:") and cur is not None:
            parts = line[3:].split(",")
            if len(parts) >= 2 and parts[0].isdigit() and parts[1].isdigit():
                ln, hits = int(parts[0]), int(parts[1])
                cov[cur][ln] = cov[cur].get(ln, 0) + hits
        elif line == "end_of_record":
            cur = None
    return cov


def build_include_index(root: Path) -> tuple[dict[str, set[str]], dict[str, str]]:
    raw_to_paths: dict[str, set[str]] = defaultdict(set)
    root_res = root.resolve()
    for pat in ("*.dme", "*.dm"):
        for src in root.rglob(pat):
            if ".git" in src.parts or "tgui" in src.parts:
                continue
            try:
                text = src.read_text(encoding="utf-8", errors="replace")
            except OSError:
                continue
            for m in INCLUDE_RE.finditer(text):
                raw_inc = norm(m.group(1))
                try:
                    rel = (src.parent / raw_inc).resolve().relative_to(root_res).as_posix()
                    raw_to_paths[raw_inc].add(rel)
                except ValueError:
                    pass
    return raw_to_paths, {next(iter(ps)): raw for raw, ps in raw_to_paths.items() if len(ps) == 1}


def parse_diff(base_ref: str) -> dict[str, set[int]]:
    diff = subprocess.run(
        ["git", "diff", "-U0", "--no-ext-diff", "--src-prefix=a/", "--dst-prefix=b/", "--diff-filter=AMR", base_ref, "HEAD", "--", "*.dm"],
        check=True, capture_output=True, text=True, encoding="utf-8", errors="replace",
    ).stdout
    changed: dict[str, set[int]] = {}
    cur, lineno = None, 0
    for line in diff.splitlines():
        if line.startswith("+++ b/"):
            p = norm(line[6:])
            cur = p if p.endswith(".dm") else None
            if cur:
                changed.setdefault(cur, set())
        elif line.startswith("+++ "):
            cur = None
        elif cur and (m := HUNK_RE.match(line)):
            lineno = int(m.group(1))
        elif cur and line.startswith("+") and not line.startswith("+++"):
            changed[cur].add(lineno)
            lineno += 1
        elif cur and line.startswith(" "):
            lineno += 1
    return {k: v for k, v in changed.items() if v}


def split_proc(full: str) -> tuple[str, str]:
    if full.startswith("/proc/"):
        return "(global)", full
    for marker in ("/proc/", "/verb/"):
        if marker in full:
            t, p = full.split(marker, 1)
            return t, marker[1:] + p
    return (full.rsplit("/", 1)[0], full.rsplit("/", 1)[1]) if full.count("/") > 1 else ("(global)", full)


def parse_dm_procs(text: str) -> list[tuple[str, str, int, int]]:
    spans: list[tuple[str, str, int, int]] = []
    active: tuple[str, str, int] | None = None
    paren_depth, in_comment, in_define = 0, False, False
    lines = text.splitlines()

    def close(end: int) -> None:
        nonlocal active, paren_depth
        if active:
            spans.append((active[0], active[1], active[2], max(active[2], end)))
            active, paren_depth = None, 0

    for i, raw in enumerate(lines, 1):
        s = raw.strip()
        if not s or (in_comment and not (in_comment := "*/" not in s)) or (not in_comment and s.startswith("//")):
            continue
        if s.startswith("/*"):
            in_comment = "*/" not in s[2:]
            continue
        if in_define:
            in_define = s.endswith("\\")
            continue
        if s.startswith("#"):
            if s.startswith("#define"):
                close(i - 1)
                in_define = s.endswith("\\")
            continue
        code = STR_RE.sub("", raw).split("//", 1)[0]
        if active and paren_depth > 0:
            paren_depth = max(0, paren_depth + code.count("(") - code.count(")"))
            continue
        if active and not raw.startswith("\t"):
            close(i - 1)
        if active or raw.startswith("\t"):
            continue
        if m := TOP_PROC_RE.match(raw):
            t, p = split_proc(m.group(1))
            active, paren_depth = (t, p, i), max(0, code.count("(") - code.count(")"))
        elif m := VERB_MACRO_RE.match(raw):
            active, paren_depth = ("(verb)", m.group(1), i), max(0, code.count("(") - code.count(")"))

    close(len(lines))
    return spans


def fmt_ranges(lines: list[int]) -> str:
    if not lines:
        return "—"
    sl = sorted(set(lines))
    out, a, b = [], sl[0], sl[0]
    for x in sl[1:]:
        if x == b + 1:
            b = x
        else:
            out.append(f"{a}" if a == b else f"{a}-{b}")
            a = b = x
    return ", ".join(out + [f"{a}" if a == b else f"{a}-{b}"])


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--lcov", required=True)
    ap.add_argument("--base-ref", required=True)
    ap.add_argument("--map-name", default="runtimestation_minimal")
    ap.add_argument("--commit-sha", default="HEAD")
    ap.add_argument("--output-md", default=None)
    args = ap.parse_args()

    root = Path(".")
    lcov = parse_lcov(Path(args.lcov))
    raw_to_paths, path_to_raw = build_include_index(root)
    rows: list[tuple[str, str, str, bool, bool, list[int], list[int]]] = []
    tot_cov = tot_exec = 0

    for fpath, ch_lines in sorted(parse_diff(args.base_ref).items()):
        fcov = lcov[fpath] if (fpath in lcov and len(raw_to_paths.get(fpath, {fpath})) == 1) else lcov.get(path_to_raw.get(fpath, ""), {})
        exec_ch = sorted(ln for ln in ch_lines if ln in fcov)
        if not exec_ch:
            continue
        spans = parse_dm_procs((root / fpath).read_text(encoding="utf-8", errors="replace")) if (root / fpath).is_file() else []
        grouped: dict[tuple[str, str, int, int], tuple[list[int], list[int]]] = defaultdict(lambda: ([], []))
        for ln in exec_ch:
            sp = next((s for s in spans if s[2] <= ln <= s[3]), ("(file-level)", fpath, 0, 0))
            (grouped[sp][0] if fcov[ln] > 0 else grouped[sp][1]).append(ln)
            tot_cov += int(fcov[ln] > 0)
            tot_exec += 1
        for (tp, pn, s_ln, e_ln), (cov_l, uncov_l) in sorted(grouped.items()):
            sp_exec = [l for l in fcov if s_ln <= l <= e_ln] if s_ln else (cov_l + uncov_l)
            rows.append((fpath, tp, pn, bool(s_ln) and s_ln in ch_lines and bool(sp_exec) and all(l in ch_lines for l in sp_exec), bool(sp_exec) and all(fcov[l] == 0 for l in sp_exec), cov_l, uncov_l))

    out = [MARKER]
    if not tot_exec:
        out += ["## PR Diff Coverage: N/A", "", f"В этом PR нет изменённых исполняемых строк `.dm` (карта: `{args.map_name}`, коммит `{args.commit_sha[:7]}`)."]
    else:
        out += [f"## PR Diff Coverage: **{tot_cov / tot_exec * 100:.1f}%** ({tot_cov}/{tot_exec} строк)", "", f"Карта: `{args.map_name}` | Коммит: `{args.commit_sha[:7]}` | Затронуто проков: **{len(rows)}**", ""]
        if zeros := [r for r in rows if r[4]]:
            out += [f"### Невызванные проки (0%): {len(zeros)}", ""] + [
                f"- `{tp}` → `[{'NEW' if nw else 'CHANGED'}] {pn}` — `0/{len(ul)}` (`{fp}`: {fmt_ranges(ul)})"
                for fp, tp, pn, nw, _, _, ul in sorted(zeros, key=lambda r: (r[1], r[2]))
            ] + [""]
        by_type: dict[str, list[tuple[str, str, str, bool, bool, list[int], list[int]]]] = defaultdict(list)
        for r in rows:
            by_type[r[1]].append(r)
        out += ["<details>", "<summary>Подробная разбивка по типам и прокам</summary>", ""]
        for tp, plist in sorted(by_type.items(), key=lambda kv: (sum(len(x[5]) for x in kv[1]) / max(1, sum(len(x[5]) + len(x[6]) for x in kv[1])), kv[0])):
            tc, tt = sum(len(x[5]) for x in plist), sum(len(x[5]) + len(x[6]) for x in plist)
            out += [f"#### `{tp}` ({tc / tt * 100:.1f}%, {tc}/{tt})", "| Статус | Proc | Покрытие | Непокрытые строки | Файл |", "| --- | --- | --- | --- | --- |"] + [
                f"| `{'NEW' if nw else 'CHANGED'}` | `{pn}` | {len(cl) / (len(cl) + len(ul)) * 100:.0f}% ({len(cl)}/{len(cl) + len(ul)}) | {fmt_ranges(ul)} | `{fp}` |"
                for fp, _, pn, nw, _, cl, ul in sorted(plist, key=lambda x: (len(x[5]) / (len(x[5]) + len(x[6])), x[2]))
            ] + [""]
        out += ["</details>", "", "> ℹ️ Покрытие фиксирует исполнение строк (`auxtools --lcov`). `Initialize()`/`Destroy()` атомов вызываются в `create_and_destroy`."]

    md = "\n".join(out) + "\n"
    if args.output_md:
        Path(args.output_md).parent.mkdir(parents=True, exist_ok=True)
        Path(args.output_md).write_text(md, encoding="utf-8")
    else:
        print(md, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

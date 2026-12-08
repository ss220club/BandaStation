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


def dot(pct: float) -> str:
    return "🔴" if pct == 0 else ("🟡" if pct < 80 else "🟢")


def render_category(title: str, groups: dict[str, list[tuple[str, bool, int, int]]]) -> list[str]:
    if not groups:
        return []
    out = [f"#### {title}", ""]
    for label, plist in sorted(groups.items(), key=lambda kv: (sum(x[2] for x in kv[1]) / max(1, sum(x[3] for x in kv[1])), kv[0])):
        c, t = sum(x[2] for x in plist), sum(x[3] for x in plist)
        pct = c / t * 100
        out += [
            "<details>",
            f"<summary><code>{label}</code> — {dot(pct)} <b>{pct:.1f}%</b> ({c}/{t} строк · {len(plist)} проков)</summary>",
            "",
            "| Статус | Proc | Покрытие |",
            "| --- | --- | --- |",
        ]
        for pn, is_new, pc, pt in sorted(plist, key=lambda x: (x[2] / x[3], x[0])):
            pp = pc / pt * 100
            out.append(f"| `{'NEW' if is_new else 'CHANGED'}` | `{pn}` | {dot(pp)} {pp:.0f}% ({pc}/{pt}) |")
        out += ["", "</details>", ""]
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--lcov", required=True)
    ap.add_argument("--base-ref", required=True)
    ap.add_argument("--commit-sha", default="HEAD")
    ap.add_argument("--output-md", default=None)
    args = ap.parse_args()

    root = Path(".")
    lcov = parse_lcov(Path(args.lcov))
    raw_to_paths, path_to_raw = build_include_index(root)
    # (file, type, proc, is_new, never_called, cov, total)
    rows: list[tuple[str, str, str, bool, bool, int, int]] = []
    tot_cov = tot_exec = 0

    for fpath, ch_lines in sorted(parse_diff(args.base_ref).items()):
        fcov = lcov[fpath] if (fpath in lcov and len(raw_to_paths.get(fpath, {fpath})) == 1) else lcov.get(path_to_raw.get(fpath, ""), {})
        exec_ch = sorted(ln for ln in ch_lines if ln in fcov)
        if not exec_ch:
            continue
        spans = parse_dm_procs((root / fpath).read_text(encoding="utf-8", errors="replace")) if (root / fpath).is_file() else []
        grouped: dict[tuple[str, str, int, int], list[int]] = defaultdict(list)
        for ln in exec_ch:
            sp = next((s for s in spans if s[2] <= ln <= s[3]), ("(file-level)", fpath, 0, 0))
            grouped[sp].append(ln)
            tot_cov += int(fcov[ln] > 0)
            tot_exec += 1
        for (tp, pn, s_ln, e_ln), lns in sorted(grouped.items()):
            sp_exec = [l for l in fcov if s_ln <= l <= e_ln] if s_ln else lns
            is_new = bool(s_ln) and s_ln in ch_lines and bool(sp_exec) and all(l in ch_lines for l in sp_exec)
            never_called = bool(sp_exec) and all(fcov[l] == 0 for l in sp_exec)
            rows.append((fpath, tp, pn, is_new, never_called, sum(1 for l in lns if fcov[l] > 0), len(lns)))

    out = [MARKER]
    if not tot_exec:
        out += ["## PR Diff Coverage: N/A", "", f"В этом PR нет изменённых исполняемых строк `.dm` (коммит `{args.commit_sha[:7]}`)."]
    else:
        pct = tot_cov / tot_exec * 100
        new_r = [r for r in rows if r[3]]
        chg_r = [r for r in rows if not r[3]]
        out += [
            f"## PR Diff Coverage: {dot(pct)} **{pct:.1f}%** ({tot_cov}/{tot_exec} строк) · `{args.commit_sha[:7]}`",
            "",
            "| Покрытие строк | Новые проки (вызвано) | Изменённые проки | Невызвано (0%) |",
            "| :---: | :---: | :---: | :---: |",
            f"| {dot(pct)} **{pct:.1f}%** ({tot_cov}/{tot_exec}) | {sum(1 for r in new_r if not r[4])} / {len(new_r)} | {sum(1 for r in chg_r if not r[4])} / {len(chg_r)} | {sum(1 for r in rows if r[4])} / {len(rows)} |",
            "",
        ]
        globals_g: dict[str, list[tuple[str, bool, int, int]]] = defaultdict(list)
        datums_g: dict[str, list[tuple[str, bool, int, int]]] = defaultdict(list)
        objects_g: dict[str, list[tuple[str, bool, int, int]]] = defaultdict(list)
        for fp, tp, pn, is_new, _, c, t in rows:
            target = globals_g[fp] if tp in ("(global)", "(file-level)") else (datums_g[tp] if tp.startswith("/datum/") else objects_g[tp])
            target.append((pn, is_new, c, t))

        total_groups = len(globals_g) + len(datums_g) + len(objects_g)
        out += [
            "<details>",
            f"<summary>Разбивка по типам ({total_groups} групп · {len(rows)} проков)</summary>",
            "",
            *render_category("Globals (по файлам)", globals_g),
            *render_category("Datums", datums_g),
            *render_category("Objects и остальные", objects_g),
            "</details>",
        ]

    md = "\n".join(out) + "\n"
    if args.output_md:
        Path(args.output_md).parent.mkdir(parents=True, exist_ok=True)
        Path(args.output_md).write_text(md, encoding="utf-8")
    else:
        print(md, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

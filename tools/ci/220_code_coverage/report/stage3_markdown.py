"""Stage 3 Markdown renderer (Russian, without bot HTML marker) with structural truncation."""

from __future__ import annotations

from .models import MAX_REPORT_CHARS, CoverageReportModel, MarkdownBuffer, ProcCoverage

TABLE_HEADER = "| Статус | Proc | Покрытие |\n| --- | --- | --- |\n"


def status_dot(pct: float) -> str:
    if pct == 0.0:
        return "🔴"
    if pct < 80.0:
        return "🟡"
    return "🟢"


def sum_group_coverage(items: list[ProcCoverage]) -> tuple[int, int]:
    return sum(p.covered for p in items), sum(p.total for p in items)


def group_sort_key(entry: tuple[str, list[ProcCoverage]]) -> tuple[float, str]:
    label, items = entry
    covered, total = sum_group_coverage(items)
    return covered / max(1, total), label


def proc_sort_key(proc: ProcCoverage) -> tuple[float, str]:
    return proc.pct, proc.proc_name


def format_proc_row(proc: ProcCoverage) -> str:
    badge = "NEW" if proc.is_new else "CHANGED"
    return f"| `{badge}` | `{proc.proc_name}` | {status_dot(proc.pct)} {proc.pct:.0f}% ({proc.covered}/{proc.total}) |\n"


def write_category_to_buffer(
    buf: MarkdownBuffer, title: str, groups: dict[str, list[ProcCoverage]]
) -> None:
    if not groups or buf.truncated:
        return

    wrote_heading = False
    for label, items in sorted(groups.items(), key=group_sort_key):
        if buf.truncated or not items:
            break

        rows = [format_proc_row(proc) for proc in sorted(items, key=proc_sort_key)]
        covered, total = sum_group_coverage(items)
        pct = (covered / total * 100.0) if total else 0.0
        summary_html = (
            f"<code>{label}</code> — {status_dot(pct)} <b>{pct:.1f}%</b> "
            f"({covered}/{total} строк · {len(items)} проков)"
        )
        prefix = "\n" if wrote_heading else f"\n#### {title}\n\n"

        if not buf.begin_details(summary_html, TABLE_HEADER, prefix, len(rows[0])):
            break

        wrote_heading = True
        for row in rows:
            if not buf.add_block(row):
                break
        buf.end_details()


def render_report_markdown(
    report: CoverageReportModel, max_chars: int = MAX_REPORT_CHARS
) -> str:
    """Render Russian PR diff coverage Markdown without the bot HTML marker."""
    short_sha = (report.commit_sha or "HEAD")[:7]
    if report.total_lines == 0:
        return (
            "## PR Diff Coverage: N/A\n\n"
            f"В этом PR нет изменённых исполняемых строк `.dm` (коммит `{short_sha}`).\n"
        )

    new_procs = [p for p in report.procs if p.is_new]
    changed_procs = [p for p in report.procs if not p.is_new]
    new_called = sum(1 for p in new_procs if not p.never_called)
    changed_called = sum(1 for p in changed_procs if not p.never_called)
    never_called_total = sum(1 for p in report.procs if p.never_called)

    total_groups = (
        len(report.globals_by_file) + len(report.datums_by_type) + len(report.objects_by_type)
    )
    dot = status_dot(report.pct)
    header_block = (
        f"## PR Diff Coverage: {dot} **{report.pct:.1f}%** "
        f"({report.covered_lines}/{report.total_lines} строк) · `{short_sha}`\n\n"
        "| Покрытие строк | Новые проки (вызвано) | Изменённые проки | Не вызваны ни разу |\n"
        "| :---: | :---: | :---: | :---: |\n"
        f"| {dot} **{report.pct:.1f}%** ({report.covered_lines}/{report.total_lines}) "
        f"| {new_called} / {len(new_procs)} "
        f"| {changed_called} / {len(changed_procs)} "
        f"| {never_called_total} / {len(report.procs)} |\n\n"
    )

    buf = MarkdownBuffer(max_chars=max_chars)
    if not buf.add_block(header_block):
        return header_block[:max_chars]

    if buf.begin_details(f"Разбивка по типам ({total_groups} групп · {len(report.procs)} проков)"):
        write_category_to_buffer(buf, "Globals (по файлам)", report.globals_by_file)
        write_category_to_buffer(buf, "Datums", report.datums_by_type)
        write_category_to_buffer(buf, "Objects и остальные", report.objects_by_type)
        buf.end_details()

    return buf.render()

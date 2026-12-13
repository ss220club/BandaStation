"""Stage 2 pure builder: intersect diff with LCOV and group into CoverageReportModel."""

from __future__ import annotations

from .models import (
    GLOBAL_TYPE_NAME,
    TOP_LEVEL_INIT_NAME,
    CoverageReportModel,
    FileDiffInput,
    ProcCoverage,
    ProcSpan,
)


def find_span_for_line(spans: list[ProcSpan], lineno: int) -> ProcSpan | None:
    for span in spans:
        if span.start_line <= lineno <= span.end_line:
            return span
    return None


def span_sort_key(span: ProcSpan) -> tuple[int, str]:
    return span.start_line, span.proc_name


def collect_span_exec_lines(span: ProcSpan, line_hits: dict[int, int]) -> list[int]:
    return sorted(ln for ln in line_hits if span.start_line <= ln <= span.end_line)


def is_proc_new(span: ProcSpan, span_exec_lines: list[int], changed_lines: set[int]) -> bool:
    if span.start_line <= 0 or span.start_line not in changed_lines or not span_exec_lines:
        return False
    return all(ln in changed_lines for ln in span_exec_lines)


def is_never_called(exec_lines: list[int], line_hits: dict[int, int]) -> bool:
    return bool(exec_lines) and all(line_hits[ln] <= 0 for ln in exec_lines)


def count_covered_lines(lines: list[int], line_hits: dict[int, int]) -> int:
    return sum(1 for ln in lines if line_hits[ln] > 0)


def build_report_model(files: list[FileDiffInput], commit_sha: str) -> CoverageReportModel:
    """Pure Stage 2 transformation from Stage 1 file inputs to `CoverageReportModel`."""
    procs: list[ProcCoverage] = []
    covered_lines = 0
    total_lines = 0
    top_level_span = ProcSpan(GLOBAL_TYPE_NAME, TOP_LEVEL_INIT_NAME, 0, 0)

    for file_input in files:
        exec_changed = sorted(file_input.changed_lines & file_input.line_hits.keys())
        if not exec_changed:
            continue

        lines_by_span: dict[ProcSpan, list[int]] = {}
        for lineno in exec_changed:
            matched_span = find_span_for_line(file_input.proc_spans, lineno) or top_level_span
            lines_by_span.setdefault(matched_span, []).append(lineno)
            total_lines += 1
            if file_input.line_hits[lineno] > 0:
                covered_lines += 1

        for span in sorted(lines_by_span, key=span_sort_key):
            touched_lines = lines_by_span[span]
            if span.start_line > 0:
                span_exec_lines = collect_span_exec_lines(span, file_input.line_hits)
            else:
                span_exec_lines = touched_lines

            procs.append(
                ProcCoverage(
                    file_path=file_input.file_path,
                    type_name=span.type_name,
                    proc_name=span.proc_name,
                    is_new=is_proc_new(span, span_exec_lines, file_input.changed_lines),
                    never_called=span.start_line > 0 and is_never_called(span_exec_lines, file_input.line_hits),
                    covered=count_covered_lines(touched_lines, file_input.line_hits),
                    total=len(touched_lines),
                )
            )

    globals_by_file: dict[str, list[ProcCoverage]] = {}
    datums_by_type: dict[str, list[ProcCoverage]] = {}
    objects_by_type: dict[str, list[ProcCoverage]] = {}

    for proc in procs:
        if proc.type_name == GLOBAL_TYPE_NAME:
            globals_by_file.setdefault(proc.file_path, []).append(proc)
        elif proc.type_name == "/datum" or proc.type_name.startswith("/datum/"):
            datums_by_type.setdefault(proc.type_name, []).append(proc)
        else:
            objects_by_type.setdefault(proc.type_name, []).append(proc)

    return CoverageReportModel(
        commit_sha=commit_sha,
        covered_lines=covered_lines,
        total_lines=total_lines,
        procs=procs,
        globals_by_file=globals_by_file,
        datums_by_type=datums_by_type,
        objects_by_type=objects_by_type,
    )

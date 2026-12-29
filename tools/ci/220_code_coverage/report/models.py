"""Data models shared across Stages 1, 2, and 3 of PR diff coverage."""

from __future__ import annotations

from dataclasses import dataclass, field

MAX_REPORT_CHARS = 60_000
GLOBAL_TYPE_NAME = "(global)"
TOP_LEVEL_INIT_NAME = "<top-level init>"
DETAILS_CLOSE_TAG = "\n</details>\n"
TRUNCATION_NOTICE = "\n... *(отчёт обрезан; полная версия в артефакте `pr-coverage-report`)*\n"


@dataclass
class ActiveProc:
    type_name: str
    proc_name: str
    start_line: int
    last_line: int
    paren_depth: int = 0
    line_continued: bool = False


@dataclass(frozen=True)
class ProcSpan:
    type_name: str
    proc_name: str
    start_line: int
    end_line: int


@dataclass
class IncludeIndex:
    raw_to_paths: dict[str, set[str]] = field(default_factory=dict)
    path_to_raw: dict[str, str] = field(default_factory=dict)
    colliding_paths: dict[str, str] = field(default_factory=dict)


@dataclass
class FileDiffInput:
    file_path: str
    changed_lines: set[int]
    line_hits: dict[int, int]
    proc_spans: list[ProcSpan]


@dataclass(frozen=True)
class ProcCoverage:
    file_path: str
    type_name: str
    proc_name: str
    is_new: bool
    never_called: bool
    covered: int
    total: int

    @property
    def pct(self) -> float:
        return (self.covered / self.total * 100.0) if self.total else 0.0


@dataclass(frozen=True)
class CoverageReportModel:
    commit_sha: str
    covered_lines: int
    total_lines: int
    procs: list[ProcCoverage]
    globals_by_file: dict[str, list[ProcCoverage]]
    datums_by_type: dict[str, list[ProcCoverage]]
    objects_by_type: dict[str, list[ProcCoverage]]

    @property
    def pct(self) -> float:
        return (self.covered_lines / self.total_lines * 100.0) if self.total_lines else 0.0


@dataclass
class MarkdownBuffer:
    """Length-bounded Markdown builder that truncates cleanly on `<details>` boundaries."""

    max_chars: int = MAX_REPORT_CHARS
    chunks: list[str] = field(default_factory=list)
    current_length: int = 0
    open_details: int = 0
    truncated: bool = False

    def can_fit(self, extra_chars: int, details_depth: int) -> bool:
        reserve = details_depth * len(DETAILS_CLOSE_TAG) + len(TRUNCATION_NOTICE)
        return self.current_length + extra_chars + reserve <= self.max_chars

    def add_block(self, text: str) -> bool:
        if self.truncated or not self.can_fit(len(text), self.open_details):
            self.truncated = True
            return False
        self.chunks.append(text)
        self.current_length += len(text)
        return True

    def begin_details(
        self, summary_html: str, after_summary: str = "", prefix: str = "", min_following_chars: int = 0
    ) -> bool:
        if self.truncated:
            return False
        opening = f"{prefix}<details>\n<summary>{summary_html}</summary>\n"
        if after_summary:
            opening += f"\n{after_summary}"
        next_depth = self.open_details + 1
        if not self.can_fit(len(opening) + min_following_chars, next_depth):
            self.truncated = True
            return False
        self.chunks.append(opening)
        self.current_length += len(opening)
        self.open_details = next_depth
        return True

    def end_details(self) -> None:
        if not self.truncated and self.open_details > 0:
            self.chunks.append(DETAILS_CLOSE_TAG)
            self.current_length += len(DETAILS_CLOSE_TAG)
            self.open_details -= 1

    def render(self) -> str:
        parts = list(self.chunks)
        if self.open_details > 0:
            parts.append(DETAILS_CLOSE_TAG * self.open_details)
            self.open_details = 0
        if self.truncated:
            parts.append(TRUNCATION_NOTICE)
        return "".join(parts)

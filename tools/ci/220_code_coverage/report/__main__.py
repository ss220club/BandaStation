#!/usr/bin/env python3
"""CLI entry point for generating PR diff coverage Markdown from auxtools LCOV."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from .stage1_sources import collect_stage1_inputs
from .stage2_builder import build_report_model
from .stage3_markdown import render_report_markdown


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Generate PR diff coverage Markdown from auxtools LCOV."
    )
    parser.add_argument("--lcov", required=True, help="Path to LCOV coverage.info produced by auxtools.")
    parser.add_argument("--base-ref", required=True, help="Base git ref to diff against HEAD (e.g. HEAD^1).")
    parser.add_argument("--commit-sha", default="HEAD", help="Commit SHA displayed in the report header.")
    parser.add_argument("--output-md", default=None, help="Optional output file path for Markdown report.")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_arg_parser().parse_args(argv)
    stage1_files = collect_stage1_inputs(Path("."), Path(args.lcov), args.base_ref)
    report_model = build_report_model(stage1_files, commit_sha=args.commit_sha)
    markdown = render_report_markdown(report_model)

    if args.output_md:
        output_path = Path(args.output_md)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(markdown, encoding="utf-8", newline="\n")
    else:
        sys.stdout.write(markdown)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

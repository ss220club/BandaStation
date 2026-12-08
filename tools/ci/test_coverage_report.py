#!/usr/bin/env python3
"""Unit tests for tools/ci/coverage_report.py."""

from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

import coverage_report as cr


class CoverageReportTests(unittest.TestCase):
    def test_parse_lcov_aggregates_and_normalizes(self) -> None:
        lcov_text = (
            "SF:./modular_bandastation\\food_and_drinks\\code\\cake.dm\n"
            "DA:10,2\n"
            "DA:11,0\n"
            "end_of_record\n"
            "SF:modular_bandastation/food_and_drinks/code/cake.dm\n"
            "DA:10,3\n"
            "end_of_record\n"
        )
        parsed = cr.parse_lcov(lcov_text)
        self.assertEqual(
            parsed,
            {"modular_bandastation/food_and_drinks/code/cake.dm": {10: 5, 11: 0}},
        )

    def test_parse_unified_diff_only_dm_added_lines(self) -> None:
        diff_text = (
            "diff --git a/readme.md b/readme.md\n"
            "+++ b/readme.md\n"
            "@@ -1 +1,2 @@\n"
            "+hello\n"
            "diff --git a/code/cake.dm b/code/cake.dm\n"
            "+++ b/code/cake.dm\n"
            "@@ -5,0 +6,3 @@\n"
            "+line6\n"
            "+line7\n"
            "+line8\n"
            "@@ -20,2 +23 @@\n"
            "-old\n"
            "+new23\n"
        )
        changed = cr.parse_unified_diff(diff_text)
        self.assertEqual(changed, {"code/cake.dm": {6, 7, 8, 23}})

    def test_parse_dm_procs_and_compute_diff_coverage(self) -> None:
        dm_source = (
            "/obj/item/food/cake\n"
            "\tname = \"cake\"\n"
            "\n"
            "\tproc/eat(mob/user)\n"
            "\t\tvar/amount = 5\n"
            "\t\tif(amount)\n"
            "\t\t\treturn TRUE\n"
            "\n"
            "/obj/item/food/cake/proc/throw_in_face(mob/target)\n"
            "\tvar/splat = TRUE\n"
            "\treturn splat\n"
            "\n"
            "/proc/global_cake_helper()\n"
            "\treturn 42\n"
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            rel = "modular_bandastation/food/cake.dm"
            file_path = root / rel
            file_path.parent.mkdir(parents=True, exist_ok=True)
            file_path.write_text(dm_source, encoding="utf-8")

            lcov = {
                rel: {
                    5: 1,
                    6: 1,
                    7: 0,
                    10: 0,
                    11: 0,
                    14: 3,
                }
            }
            # Changed line 6,7 in existing eat(); added whole throw_in_face() lines 9-11; changed line 14 in global helper
            changed = {rel: {6, 7, 9, 10, 11, 14}}

            procs, covered, total = cr.compute_diff_coverage(lcov, changed, root)
            self.assertEqual((covered, total), (2, 5))

            by_key = {(p.type_path, p.proc_name): p for p in procs}
            self.assertFalse(by_key[("/obj/item/food/cake", "proc/eat")].is_new)
            self.assertEqual(by_key[("/obj/item/food/cake", "proc/eat")].covered_lines, [6])
            self.assertEqual(by_key[("/obj/item/food/cake", "proc/eat")].uncovered_lines, [7])

            self.assertTrue(by_key[("/obj/item/food/cake", "proc/throw_in_face")].is_new)
            self.assertEqual(by_key[("/obj/item/food/cake", "proc/throw_in_face")].covered_lines, [])
            self.assertEqual(by_key[("/obj/item/food/cake", "proc/throw_in_face")].uncovered_lines, [10, 11])

            self.assertFalse(by_key[("(global)", "/proc/global_cake_helper")].is_new)
            self.assertEqual(by_key[("(global)", "/proc/global_cake_helper")].covered_lines, [14])

            md = cr.render_markdown(procs, covered, total, "runtimestation_minimal", "abcdef123456")
            self.assertIn(cr.COMMENT_MARKER, md)
            self.assertIn("40.0%", md)
            self.assertIn("Невызванные проки (0%): 1", md)
            self.assertIn("proc/throw_in_face", md)

    def test_signature_edit_on_called_proc_is_not_new_or_never_called(self) -> None:
        dm_source = (
            "/obj/item/food/cake/proc/eat(mob/user, extra = FALSE)\n"
            "\tvar/ok = TRUE\n"
            "\tif(extra)\n"
            "\t\treturn FALSE\n"
            "\treturn ok\n"
        )
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            rel = "modular_bandastation/food/cake.dm"
            file_path = root / rel
            file_path.parent.mkdir(parents=True, exist_ok=True)
            file_path.write_text(dm_source, encoding="utf-8")

            lcov = {rel: {2: 5, 3: 5, 4: 0, 5: 5}}
            # Edited signature (line 1) and uncovered branch (line 4)
            changed = {rel: {1, 4}}

            procs, covered, total = cr.compute_diff_coverage(lcov, changed, root)
            self.assertEqual((covered, total), (0, 1))
            self.assertEqual(len(procs), 1)
            self.assertFalse(procs[0].is_new)
            self.assertFalse(procs[0].never_called)

    def test_multiline_proc_signature_preserves_span(self) -> None:
        dm_source = (
            "/proc/send_ooc_announcement(\n"
            "\tmessage,\n"
            "\ttitle = \"Announcement\",\n"
            ")\n"
            "\tvar/a = 1\n"
            "\treturn a\n"
        )
        spans = cr.parse_dm_procs(dm_source)
        self.assertEqual(len(spans), 1)
        self.assertEqual(spans[0].proc_name, "/proc/send_ooc_announcement")
        self.assertEqual((spans[0].start_line, spans[0].end_line), (1, 6))

    def test_resolve_modular_relative_lcov_paths(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            lcov = {
                "code/vampire_bite.dm": {10: 2},
                "../objects/code/bodycam.dm": {5: 0},
            }
            self.assertEqual(
                cr.resolve_lcov_file("modular_bandastation/vampire/code/vampire_bite.dm", lcov, root),
                {10: 2},
            )
            self.assertEqual(
                cr.resolve_lcov_file("modular_bandastation/objects/code/bodycam.dm", lcov, root),
                {5: 0},
            )

    def test_render_markdown_empty_diff(self) -> None:
        md = cr.render_markdown([], 0, 0, "runtimestation_minimal", "1234567890")
        self.assertIn("PR Diff Coverage: N/A", md)
        self.assertIn(cr.COMMENT_MARKER, md)


if __name__ == "__main__":
    unittest.main()

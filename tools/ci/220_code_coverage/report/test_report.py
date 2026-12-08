"""Focused unit tests for Stages 1-3 of PR diff coverage."""

from __future__ import annotations

import contextlib
import io
import tempfile
import unittest
from pathlib import Path

from .models import (
    CoverageReportModel,
    FileDiffInput,
    MarkdownBuffer,
    ProcCoverage,
    ProcSpan,
    TOP_LEVEL_INIT_NAME,
)
from .stage1_dm_parser import parse_dm_procs, sanitize_dm_lines
from .stage1_sources import (
    build_include_index,
    normalize_path,
    parse_diff_text,
    parse_lcov_text,
    resolve_file_coverage,
)
from .stage2_builder import build_report_model
from .stage3_markdown import render_report_markdown


class TestDmParser(unittest.TestCase):
    def test_nested_comments_and_multiline_strings_are_ignored(self) -> None:
        dm_code = (
            "/* outer comment\n"
            "   /* nested inner comment\n"
            "/proc/fake_inside_nested_comment()\n"
            "   */\n"
            "/proc/still_inside_outer_comment()\n"
            "*/\n"
            "/proc/real_proc()\n"
            '\tvar/text = {"multiline start\n'
            '/proc/fake_inside_multiline_string() /* not a comment [arr["key"]]\n'
            'end"}\n'
            "\treturn text\n"
        )
        sanitized = sanitize_dm_lines(dm_code)
        self.assertEqual(len(sanitized), len(dm_code.splitlines()))

        spans = parse_dm_procs(dm_code)
        self.assertEqual(len(spans), 1)
        self.assertEqual(
            spans[0],
            ProcSpan(
                type_name="(global)",
                proc_name="/proc/real_proc",
                start_line=7,
                end_line=11,
            ),
        )

    def test_proc_variants_operators_and_verb_macros(self) -> None:
        dm_code = (
            "/proc/global_helper(a, b)\n"
            "\treturn a + b\n"
            "\n"
            "/datum/foo/proc/compute() as /list\n"
            "\treturn list()\n"
            "\n"
            "/mob/living/verb/shout()\n"
            '\tto_chat(src, "Hi")\n'
            "\n"
            "/datum/foo/Destroy(force)\n"
            "\treturn ..()\n"
            "\n"
            '/datum/timedevent/proc/operator""()\n'
            '\treturn "timer"\n'
            "\n"
            "/datum/vec/proc/operator/(other)\n"
            "\treturn other\n"
            "\n"
            "/datum/vec/operator+(other)\n"
            "\treturn other\n"
            "\n"
            "ADMIN_VERB_VISIBILITY(atmos_debug, FLAG_DEBUG)\n"
            'ADMIN_VERB(atmos_debug, R_DEBUG, "Check", "Desc", CAT_DEBUG)\n'
            "\treturn TRUE\n"
            "\n"
            'GAME_VERB(/obj/item/radio, toggle_broadcast, "Toggle", null)\n'
            "\treturn TRUE\n"
            "\n"
            'GAME_VERB_PROC(/client, clear_screen, "Clear", "OOC")\n'
            "\treturn TRUE\n"
            "\n"
            'GAME_VERB_GLOBAL_PROC(toggle_build, "Build", "", "Event")\n'
            "\treturn TRUE\n"
        )
        spans = parse_dm_procs(dm_code)
        found = [(s.type_name, s.proc_name, s.start_line, s.end_line) for s in spans]
        self.assertEqual(
            found,
            [
                ("(global)", "/proc/global_helper", 1, 2),
                ("/datum/foo", "proc/compute", 4, 5),
                ("/mob/living", "verb/shout", 7, 8),
                ("/datum/foo", "Destroy", 10, 11),
                ("/datum/timedevent", 'proc/operator""', 13, 14),
                ("/datum/vec", "proc/operator/", 16, 17),
                ("/datum/vec", "operator+", 19, 20),
                ("/datum/admin_verb", "atmos_debug", 23, 24),
                ("/obj/item/radio", "verb/toggle_broadcast", 26, 27),
                ("/client", "proc/clear_screen", 29, 30),
                ("(global)", "/proc/toggle_build", 32, 33),
            ],
        )

    def test_multiline_define_and_if_endif_inside_proc(self) -> None:
        dm_code = (
            "#define DECLARE_HELPER(x) \\\n"
            "/world/fake_from_macro(){ \\\n"
            "\t..(); \\\n"
            "}\n"
            "\n"
            "/datum/thing/proc/run_check(flag)\n"
            "\tvar/result = 0\n"
            "#ifdef TESTING\n"
            "\tresult = 1\n"
            "#else\n"
            "\tresult = 2\n"
            "#endif\n"
            "\treturn result\n"
        )
        spans = parse_dm_procs(dm_code)
        self.assertEqual(
            spans,
            [
                ProcSpan(
                    type_name="/datum/thing",
                    proc_name="proc/run_check",
                    start_line=6,
                    end_line=13,
                )
            ],
        )


class TestStage1Sources(unittest.TestCase):
    def test_normalize_diff_and_lcov_parsing(self) -> None:
        self.assertEqual(normalize_path(r".\code\game\world.dm"), "code/game/world.dm")

        diff_text = (
            "diff --git a/code/foo.dm b/code/foo.dm\n"
            "--- a/code/foo.dm\n"
            "+++ b/code/foo.dm\n"
            "@@ -2,0 +3,2 @@\n"
            "+/proc/bar()\n"
            "+\treturn 1\n"
        )
        changed = parse_diff_text(diff_text)
        self.assertEqual(changed, {"code/foo.dm": {3, 4}})

        lcov_text = (
            "SF:code\\foo.dm\n"
            "DA:3,0\n"
            "DA:4,5\n"
            "end_of_record\n"
        )
        lcov = parse_lcov_text(lcov_text)
        self.assertEqual(lcov, {"code/foo.dm": {3: 0, 4: 5}})

    def test_include_index_mapping_and_true_collision_warning(self) -> None:
        with tempfile.TemporaryDirectory() as tmp_dir:
            root = Path(tmp_dir)
            (root / "tgstation.dme").write_text(
                '#include "code\\direct.dm"\n'
                '#include "modular_bandastation\\modular_bandastation.dme"\n',
                encoding="utf-8",
            )
            (root / "code").mkdir()
            (root / "code" / "direct.dm").write_text("/proc/direct()\n\treturn 1\n", encoding="utf-8")

            mod_root = root / "modular_bandastation"
            mod_root.mkdir()
            (mod_root / "modular_bandastation.dme").write_text(
                '#include "mod_a/_mod_a.dme"\n'
                '#include "mod_b/_mod_b.dme"\n'
                '/* #include "orphan/_orphan.dme" */\n',
                encoding="utf-8",
            )

            for mod_name, unique_file in (("mod_a", "unique_a.dm"), ("mod_b", "unique_b.dm")):
                mod_dir = mod_root / mod_name
                (mod_dir / "code").mkdir(parents=True)
                (mod_dir / f"_{mod_name}.dme").write_text(
                    f'#include "code/{unique_file}"\n'
                    '#include "code/shared.dm"\n',
                    encoding="utf-8",
                )
                (mod_dir / "code" / unique_file).write_text("/proc/u()\n\treturn 1\n", encoding="utf-8")
                (mod_dir / "code" / "shared.dm").write_text("/proc/s()\n\treturn 1\n", encoding="utf-8")

            # Unincluded orphan on disk must not participate in collisions.
            orphan_dir = mod_root / "orphan" / "code"
            orphan_dir.mkdir(parents=True)
            (mod_root / "orphan" / "_orphan.dme").write_text(
                '#include "code/unique_a.dm"\n',
                encoding="utf-8",
            )
            (orphan_dir / "unique_a.dm").write_text("/proc/o()\n\treturn 0\n", encoding="utf-8")

            index_stderr = io.StringIO()
            with contextlib.redirect_stderr(index_stderr):
                index = build_include_index(root)
            self.assertEqual(index_stderr.getvalue(), "")

            lcov = {
                "code/direct.dm": {2: 3},
                "code/unique_a.dm": {2: 7},
                "code/shared.dm": {2: 9},
            }

            untouched_stderr = io.StringIO()
            with contextlib.redirect_stderr(untouched_stderr):
                self.assertEqual(
                    resolve_file_coverage("code/direct.dm", lcov, index),
                    {2: 3},
                )
                self.assertEqual(
                    resolve_file_coverage("modular_bandastation/mod_a/code/unique_a.dm", lcov, index),
                    {2: 7},
                )
            self.assertEqual(untouched_stderr.getvalue(), "")

            touched_stderr = io.StringIO()
            with contextlib.redirect_stderr(touched_stderr):
                self.assertEqual(
                    resolve_file_coverage("modular_bandastation/mod_a/code/shared.dm", lcov, index),
                    {},
                )
            warnings = touched_stderr.getvalue()
            self.assertIn("WARNING:", warnings)
            self.assertIn("modular_bandastation/mod_a/code/shared.dm", warnings)
            self.assertIn("code/shared.dm", warnings)
            self.assertNotIn("unique_a.dm", warnings)


class TestStage2AndStage3(unittest.TestCase):
    def test_is_new_never_called_categories_and_top_level_init_sum(self) -> None:
        file_input = FileDiffInput(
            file_path="code/sample.dm",
            # Line 1: top-level init; lines 3-5: brand new uncalled global proc;
            # lines 9-10: new branch in existing datum proc whose line 8 WAS called;
            # line 14: modified line in /obj/item/box proc.
            changed_lines={1, 3, 4, 5, 9, 10, 14},
            line_hits={
                1: 1,
                4: 0,
                5: 0,
                8: 4,
                9: 0,
                10: 0,
                13: 2,
                14: 2,
            },
            proc_spans=[
                ProcSpan("(global)", "/proc/brand_new", 3, 5),
                ProcSpan("/datum/box_controller", "proc/update", 7, 10),
                ProcSpan("/obj/item/box", "Initialize", 12, 14),
            ],
        )

        model = build_report_model([file_input], commit_sha="1234567890abcdef")

        # Line totals must match sum of all ProcCoverage rows (including <top-level init>).
        self.assertEqual(model.total_lines, 6)
        self.assertEqual(model.covered_lines, 2)
        summed_total = 0
        summed_covered = 0
        for proc in model.procs:
            summed_total += proc.total
            summed_covered += proc.covered
        self.assertEqual(summed_total, model.total_lines)
        self.assertEqual(summed_covered, model.covered_lines)

        by_name = {proc.proc_name: proc for proc in model.procs}
        self.assertIn(TOP_LEVEL_INIT_NAME, by_name)
        self.assertFalse(by_name[TOP_LEVEL_INIT_NAME].is_new)
        self.assertEqual(by_name[TOP_LEVEL_INIT_NAME].covered, 1)

        self.assertTrue(by_name["/proc/brand_new"].is_new)
        self.assertTrue(by_name["/proc/brand_new"].never_called)

        # Existing proc had line 8 hit (4 times), even though changed lines 9-10 had 0 hits.
        self.assertFalse(by_name["proc/update"].is_new)
        self.assertFalse(by_name["proc/update"].never_called)
        self.assertEqual(by_name["proc/update"].covered, 0)
        self.assertEqual(by_name["proc/update"].total, 2)

        self.assertIn("code/sample.dm", model.globals_by_file)
        self.assertIn("/datum/box_controller", model.datums_by_type)
        self.assertIn("/obj/item/box", model.objects_by_type)

        md = render_report_markdown(model)
        self.assertNotIn("<!-- bandastation-coverage-report -->", md)
        self.assertIn("`1234567`", md)
        self.assertIn("Globals (по файлам)", md)
        self.assertIn("Datums", md)
        self.assertIn("Objects и остальные", md)
        self.assertIn(f"`{TOP_LEVEL_INIT_NAME}`", md)

    def test_markdown_buffer_structural_truncation_closes_details(self) -> None:
        procs: list[ProcCoverage] = []
        datums_by_type: dict[str, list[ProcCoverage]] = {}
        for idx in range(40):
            type_name = f"/datum/system_{idx:02d}"
            item = ProcCoverage(
                file_path="code/big.dm",
                type_name=type_name,
                proc_name=f"proc/step_{idx:02d}",
                is_new=(idx % 2 == 0),
                never_called=(idx % 3 == 0),
                covered=1,
                total=2,
            )
            procs.append(item)
            datums_by_type[type_name] = [item]

        large_model = CoverageReportModel(
            commit_sha="abcdef123456",
            covered_lines=40,
            total_lines=80,
            procs=procs,
            globals_by_file={},
            datums_by_type=datums_by_type,
            objects_by_type={},
        )

        limit = 1200
        rendered = render_report_markdown(large_model, max_chars=limit)
        self.assertLessEqual(len(rendered), limit)
        self.assertEqual(rendered.count("<details>"), rendered.count("</details>"))
        self.assertGreaterEqual(rendered.count("<details>"), 1)
        self.assertIn("отчёт обрезан", rendered)
        self.assertNotIn("<!-- bandastation-coverage-report -->", rendered)

        # Direct MarkdownBuffer check with nested <details>.
        buf = MarkdownBuffer(max_chars=260)
        self.assertTrue(buf.begin_details("Outer"))
        self.assertTrue(buf.begin_details("Inner"))
        buf.add_block("A" * 500)
        out = buf.render()
        self.assertTrue(buf.truncated)
        self.assertLessEqual(len(out), 260)
        self.assertEqual(out.count("<details>"), 2)
        self.assertEqual(out.count("</details>"), 2)


if __name__ == "__main__":
    unittest.main()

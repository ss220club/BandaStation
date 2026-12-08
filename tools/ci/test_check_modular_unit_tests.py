#!/usr/bin/env python3
"""Unit tests for tools/ci/check_modular_unit_tests.py."""

from __future__ import annotations

import os
import unittest
from unittest import mock

import check_modular_unit_tests as cmut


class CheckModularUnitTests(unittest.TestCase):
    def test_extract_unit_test_types(self) -> None:
        sample = (
            "/datum/unit_test/banda/revolution_overhaul__headrev_conversion/Run()\n"
            "\treturn\n"
            "/datum/unit_test/banda/revolution_overhaul__custom_helper\n"
            "\tpriority = TEST_DEFAULT\n"
            "/datum/unit_test/banda/revolution_overhaul__custom_helper/proc/helper()\n"
            "\treturn\n"
        )
        found = cmut.extract_unit_test_types(sample)
        self.assertEqual(
            found,
            {
                "/datum/unit_test/banda/revolution_overhaul__headrev_conversion",
                "/datum/unit_test/banda/revolution_overhaul__custom_helper",
            },
        )

    def test_is_upstream_merge_pr_strict(self) -> None:
        with mock.patch.dict(
            os.environ,
            {
                "GITHUB_REPOSITORY": "ss220club/BandaStation",
                "PR_HEAD_REPO": "ss220club/BandaStation",
                "GITHUB_HEAD_REF": "merge-upstream",
            },
            clear=True,
        ):
            self.assertTrue(cmut.is_upstream_merge_pr())

        # Fork with same branch name must NOT bypass
        with mock.patch.dict(
            os.environ,
            {
                "GITHUB_REPOSITORY": "ss220club/BandaStation",
                "PR_HEAD_REPO": "attacker/BandaStation",
                "GITHUB_HEAD_REF": "merge-upstream",
            },
            clear=True,
        ):
            self.assertFalse(cmut.is_upstream_merge_pr())

        # Same repo with different branch name must NOT bypass
        with mock.patch.dict(
            os.environ,
            {
                "GITHUB_REPOSITORY": "ss220club/BandaStation",
                "PR_HEAD_REPO": "ss220club/BandaStation",
                "GITHUB_HEAD_REF": "feat/merge-upstream-fake",
            },
            clear=True,
        ):
            self.assertFalse(cmut.is_upstream_merge_pr())

    def test_parse_hub_dme_rejects_else_branch(self) -> None:
        import tempfile
        from pathlib import Path

        with tempfile.TemporaryDirectory() as tmp:
            dme = Path(tmp) / "_unit_tests.dme"
            dme.write_text(
                '#include "_unit_tests.dm"\n'
                "#if defined(UNIT_TESTS) || defined(SPACEMAN_DMM)\n"
                "#else\n"
                '#include "food/bad.dm"\n'
                "#endif\n",
                encoding="utf-8",
            )
            includes, errors = cmut.parse_hub_dme(dme)
            self.assertEqual(includes, set())
            self.assertEqual(len(errors), 1)
            self.assertIn("food/bad.dm", errors[0])


if __name__ == "__main__":
    unittest.main()

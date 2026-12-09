#!/usr/bin/env python3
"""Unit tests for scripts/bump-mobile-version.py."""

from __future__ import annotations

import importlib.util
import tempfile
import unittest
from pathlib import Path

SCRIPT_PATH = Path(__file__).resolve().parent / "bump-mobile-version.py"
SPEC = importlib.util.spec_from_file_location("bump_mobile_version", SCRIPT_PATH)
assert SPEC is not None and SPEC.loader is not None
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class BumpMobileVersionTests(unittest.TestCase):
    def test_bumps_patch_minor_major_and_build(self) -> None:
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.3+4", "patch"),
            ("version: 1.2.4+5", "1.2.3+4", "1.2.4+5"),
        )
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.3+4", "minor"),
            ("version: 1.3.0+5", "1.2.3+4", "1.3.0+5"),
        )
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.3+4", "major"),
            ("version: 2.0.0+5", "1.2.3+4", "2.0.0+5"),
        )
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.3+4", "build"),
            ("version: 1.2.3+5", "1.2.3+4", "1.2.3+5"),
        )

    def test_preserves_prerelease_only_on_build_bump(self) -> None:
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.0-beta.1+7 # pre", "build"),
            ("version: 1.2.0-beta.1+8 # pre", "1.2.0-beta.1+7", "1.2.0-beta.1+8"),
        )
        self.assertEqual(
            MODULE.compute_next_version("version: 1.2.0-beta.1+7", "patch"),
            ("version: 1.2.1+8", "1.2.0-beta.1+7", "1.2.1+8"),
        )

    def test_updates_pubspec_file_and_honors_dry_run(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            pubspec = Path(tmp) / "pubspec.yaml"
            original = "name: ridge_mobile\nversion: 1.0.0+1\ndescription: test\n"
            pubspec.write_text(original, encoding="utf-8")

            old_v, new_v = MODULE.bump_pubspec(pubspec, "minor", dry_run=True)
            self.assertEqual((old_v, new_v), ("1.0.0+1", "1.1.0+2"))
            self.assertEqual(pubspec.read_text(encoding="utf-8"), original)

            old_v, new_v = MODULE.bump_pubspec(pubspec, "minor", dry_run=False)
            self.assertEqual((old_v, new_v), ("1.0.0+1", "1.1.0+2"))
            self.assertEqual(
                pubspec.read_text(encoding="utf-8"),
                "name: ridge_mobile\nversion: 1.1.0+2\ndescription: test\n",
            )

    def test_rejects_invalid_level_or_missing_version(self) -> None:
        with self.assertRaises(ValueError):
            MODULE.compute_next_version("version: 1.0.0+1", "invalid")
        with self.assertRaises(ValueError):
            MODULE.compute_next_version("version: 1.0.0+0", "patch")


if __name__ == "__main__":
    unittest.main()

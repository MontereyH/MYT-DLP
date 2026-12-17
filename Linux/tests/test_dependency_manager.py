"""Unit tests for DependencyManager startup grace period and binary detection."""

import os
import stat
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.services.dependency_manager import DependencyManager, ManagedToolId
from mytdlp_core.services.process_runner import ProcessResult


class _FakeRunner:
    def run_capturing_output(self, executable, arguments, bin_directory, cancel_event=None):
        name = os.path.basename(executable)
        if name == "yt-dlp":
            return ProcessResult(0, "2026.01.01\n", "")
        if name == "ffmpeg":
            return ProcessResult(0, "ffmpeg version 7.1 Copyright (c) FFmpeg\n", "")
        if name == "deno":
            return ProcessResult(0, "deno 2.1.0 (release)\n", "")
        return ProcessResult(1, "", "not found")

    def run_streaming(self, executable, arguments, bin_directory, on_line, cancel_event=None):
        return 0


class DependencyManagerTests(unittest.TestCase):
    def test_startup_grace_period_prevents_premature_prompt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            mgr = DependencyManager(bin_directory=tmp, process_runner=_FakeRunner())
            self.assertFalse(mgr.are_core_dependencies_ready)
            self.assertFalse(mgr.should_show_install_prompt)

            mgr.refresh_status()
            self.assertTrue(mgr.has_completed_initial_check)
            # Grace period not elapsed yet -> still False
            self.assertFalse(mgr.should_show_install_prompt)

            mgr.wait_for_install_prompt_grace_period(delay_seconds=0.0)
            self.assertTrue(mgr.is_ready_to_prompt_install)
            self.assertTrue(mgr.should_show_install_prompt)

    def test_detects_executable_binaries_synchronously_and_reads_versions(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            for name in ("yt-dlp", "ffmpeg", "ffprobe", "deno"):
                p = os.path.join(tmp, name)
                with open(p, "w", encoding="utf-8") as f:
                    f.write("#!/bin/sh\n")
                os.chmod(p, stat.S_IRWXU)

            mgr = DependencyManager(bin_directory=tmp, process_runner=_FakeRunner())
            self.assertTrue(mgr.are_core_dependencies_ready)
            mgr.refresh_status()
            mgr.wait_for_install_prompt_grace_period(delay_seconds=0.0)

            self.assertFalse(mgr.should_show_install_prompt)
            self.assertEqual(mgr.info(ManagedToolId.YT_DLP).installed_version, "2026.01.01")
            self.assertEqual(mgr.info(ManagedToolId.FFMPEG).installed_version, "7.1")
            self.assertEqual(mgr.info(ManagedToolId.DENO).installed_version, "2.1.0")


if __name__ == "__main__":
    unittest.main()

"""Unit tests for BatchBuilder and batch folder sanitization."""

import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.models.app_settings import AppSettings
from mytdlp_core.models.batch_models import BatchBuilder
from mytdlp_core.models.media_format import OutputFormat


class BatchDownloadTests(unittest.TestCase):
    def test_parse_dedup_and_source_defaults(self) -> None:
        settings = AppSettings(
            default_youtube_format=OutputFormat.MP4,
            default_youtube_music_format=OutputFormat.MP3,
        )
        raw = "\n".join(
            [
                "https://www.youtube.com/watch?v=vid1",
                "https://music.youtube.com/watch?v=song1",
                "https://www.youtube.com/watch?v=vid1",
                "not a url",
            ]
        )
        result = BatchBuilder.parse_entries(raw, settings)
        self.assertEqual(len(result.entries), 2)
        self.assertEqual(result.duplicate_count, 1)
        self.assertEqual(result.invalid_lines, ["not a url"])
        self.assertEqual(result.entries[0].format, OutputFormat.MP4)
        self.assertEqual(result.entries[1].format, OutputFormat.MP3)

    def test_batch_folder_sanitization(self) -> None:
        self.assertIsNone(BatchBuilder.sanitize_batch_folder_name("   "))
        self.assertIsNone(BatchBuilder.sanitize_batch_folder_name("..."))
        self.assertEqual(BatchBuilder.sanitize_batch_folder_name("Road:Trip/2026"), "Road-Trip-2026")
        self.assertEqual(BatchBuilder.sanitize_batch_folder_name("CON"), "CON-folder")

    def test_video_in_playlist_toggle(self) -> None:
        settings = AppSettings()
        res = BatchBuilder.parse_entries(
            "https://www.youtube.com/watch?v=abc123&list=PL999",
            settings,
        )
        entry = res.entries[0]
        self.assertTrue(entry.is_video_in_playlist)
        self.assertFalse(entry.should_expand_as_playlist)
        self.assertEqual(entry.effective_url, "https://www.youtube.com/watch?v=abc123")

        entry.single_video_only = False
        self.assertTrue(entry.should_expand_as_playlist)
        self.assertEqual(entry.effective_url, "https://www.youtube.com/watch?v=abc123&list=PL999")


if __name__ == "__main__":
    unittest.main()

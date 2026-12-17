"""Unit tests for SettingsStore persistence and clamping."""

import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.models.media_format import (
    AudioBitrate,
    BrowserCookieSource,
    OutputFormat,
    VideoResolution,
)


class SettingsStoreTests(unittest.TestCase):
    def test_persistence_round_trip(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "settings.json")
            store = SettingsStore(settings_file_path=path)
            store.default_youtube_format = OutputFormat.MKV
            store.default_youtube_resolution = VideoResolution.P1440
            store.default_youtube_music_format = OutputFormat.FLAC
            store.default_youtube_music_bitrate = AudioBitrate.K256
            store.max_concurrent_downloads = 99
            store.cookie_browser = BrowserCookieSource.CHROMIUM
            store.cookies_file_path = "/tmp/cookies.txt"

            reloaded = SettingsStore(settings_file_path=path)
            self.assertEqual(reloaded.default_youtube_format, OutputFormat.MKV)
            self.assertEqual(reloaded.default_youtube_resolution, VideoResolution.P1440)
            self.assertEqual(reloaded.default_youtube_music_format, OutputFormat.FLAC)
            self.assertEqual(reloaded.default_youtube_music_bitrate, AudioBitrate.K256)
            self.assertEqual(reloaded.max_concurrent_downloads, 4)
            self.assertEqual(reloaded.cookie_browser, BrowserCookieSource.CHROMIUM)
            self.assertEqual(reloaded.cookies_file_path, "/tmp/cookies.txt")


if __name__ == "__main__":
    unittest.main()

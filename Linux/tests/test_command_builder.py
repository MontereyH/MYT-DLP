"""Unit tests for CommandBuilder."""

import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.models.media_format import (
    AudioBitrate,
    BrowserCookieSource,
    OutputFormat,
    VideoResolution,
)
from mytdlp_core.services.command_builder import CommandBuilder


class CommandBuilderTests(unittest.TestCase):
    def test_mp4_download_arguments(self) -> None:
        args = CommandBuilder.download_arguments(
            url="https://www.youtube.com/watch?v=abc",
            fmt=OutputFormat.MP4,
            resolution=VideoResolution.P1080,
            bitrate=AudioBitrate.K320,
            destination_folder="/tmp/dl",
            embed_metadata=True,
            embed_thumbnail=True,
            cookie_browser=BrowserCookieSource.FIREFOX,
            bin_directory="/opt/bin",
            deno_path="/opt/bin/deno",
        )
        self.assertIn("--newline", args)
        self.assertIn("--no-playlist", args)
        self.assertIn("--ffmpeg-location", args)
        self.assertIn("/opt/bin", args)
        self.assertIn("--js-runtimes", args)
        self.assertIn("deno:/opt/bin/deno", args)
        self.assertIn("--cookies-from-browser", args)
        self.assertIn("firefox", args)
        self.assertIn("--merge-output-format", args)
        self.assertIn("--embed-metadata", args)
        self.assertIn("--embed-thumbnail", args)
        self.assertEqual(args[-1], "https://www.youtube.com/watch?v=abc")
        f_idx = args.index("-f")
        self.assertIn("[height<=1080]", args[f_idx + 1])

    def test_wav_skips_bitrate_and_thumbnail(self) -> None:
        args = CommandBuilder.download_arguments(
            url="https://music.youtube.com/watch?v=xyz",
            fmt=OutputFormat.WAV,
            resolution=VideoResolution.BEST,
            bitrate=AudioBitrate.K320,
            destination_folder="/tmp/dl",
            embed_metadata=True,
            embed_thumbnail=True,
            cookie_browser=BrowserCookieSource.NONE,
            bin_directory="/opt/bin",
            deno_path=None,
        )
        self.assertIn("-x", args)
        self.assertIn("wav", args)
        self.assertNotIn("--audio-quality", args)
        self.assertNotIn("--embed-thumbnail", args)
        self.assertNotIn("--js-runtimes", args)

    def test_cookies_file_argument(self) -> None:
        args = CommandBuilder.inspection_arguments(
            urls=["https://www.youtube.com/playlist?list=PL123"],
            no_playlist=False,
            cookie_browser=BrowserCookieSource.COOKIES_FILE,
            bin_directory="/opt/bin",
            deno_path=None,
            cookies_file_path="/home/user/cookies.txt",
        )
        self.assertIn("--cookies", args)
        self.assertIn("/home/user/cookies.txt", args)
        self.assertNotIn("--no-playlist", args)
        self.assertNotIn("--cookies-from-browser", args)

    def test_sanitize_folder_name(self) -> None:
        self.assertEqual(CommandBuilder.sanitize_folder_name("My:Cool/Mix?"), "My-Cool-Mix-")
        self.assertEqual(CommandBuilder.sanitize_folder_name("   "), "Playlist")


if __name__ == "__main__":
    unittest.main()

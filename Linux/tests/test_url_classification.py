"""Unit tests for URL classification, YouTube Music normalization, and playlist stripping."""

import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.models.url_classification import SourceKind, URLInspector


class URLClassificationTests(unittest.TestCase):
    def test_youtube_single_video(self) -> None:
        analysis = URLInspector.analyze("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        self.assertTrue(analysis.has_valid_url)
        self.assertEqual(analysis.primary_source_kind, SourceKind.YOUTUBE)
        self.assertFalse(analysis.is_pure_playlist)
        self.assertFalse(analysis.is_video_in_playlist)
        self.assertFalse(analysis.is_batch)
        self.assertFalse(analysis.requires_inspection_for(True))

    def test_youtube_music_single_track(self) -> None:
        analysis = URLInspector.analyze("https://music.youtube.com/watch?v=abc123DEF45")
        self.assertTrue(analysis.has_valid_url)
        self.assertEqual(analysis.primary_source_kind, SourceKind.YOUTUBE_MUSIC)
        self.assertFalse(analysis.is_pure_playlist)
        self.assertFalse(analysis.is_video_in_playlist)

    def test_pure_playlist_detection(self) -> None:
        analysis = URLInspector.analyze("https://www.youtube.com/playlist?list=PL1234567890")
        self.assertTrue(analysis.is_pure_playlist)
        self.assertFalse(analysis.is_video_in_playlist)
        self.assertTrue(analysis.requires_inspection)
        self.assertTrue(analysis.requires_inspection_for(True))

    def test_video_in_playlist_detection(self) -> None:
        analysis = URLInspector.analyze("https://www.youtube.com/watch?v=abc123&list=PL999&index=3")
        self.assertFalse(analysis.is_pure_playlist)
        self.assertTrue(analysis.is_video_in_playlist)
        self.assertFalse(analysis.requires_inspection_for(True))
        self.assertTrue(analysis.requires_inspection_for(False))

    def test_youtube_music_browse_normalization(self) -> None:
        self.assertEqual(
            URLInspector.normalize_for_yt_dlp("https://music.youtube.com/browse/VLPLabc123"),
            "https://music.youtube.com/playlist?list=PLabc123",
        )
        self.assertEqual(
            URLInspector.normalize_for_yt_dlp("https://music.youtube.com/browse/FEmusic_liked_videos"),
            "https://music.youtube.com/playlist?list=LM",
        )

    def test_strip_playlist_parameter_invariant(self) -> None:
        # Must strip list/index/start_radio on single video URLs
        self.assertEqual(
            URLInspector.strip_playlist_parameter("https://www.youtube.com/watch?v=abc123&list=PL999&index=2&start_radio=1"),
            "https://www.youtube.com/watch?v=abc123",
        )
        self.assertEqual(
            URLInspector.strip_playlist_parameter("https://youtu.be/abc123?list=PL999"),
            "https://youtu.be/abc123",
        )
        # CRITICAL INVARIANT: Never strip list= from /playlist URLs
        playlist_url = "https://www.youtube.com/playlist?list=PL1234567890"
        self.assertEqual(URLInspector.strip_playlist_parameter(playlist_url), playlist_url)

    def test_batch_analysis(self) -> None:
        raw = "https://music.youtube.com/watch?v=111\nnot-a-url\nhttps://music.youtube.com/watch?v=222"
        analysis = URLInspector.analyze(raw)
        self.assertTrue(analysis.is_batch)
        self.assertEqual(len(analysis.urls), 2)
        self.assertEqual(analysis.primary_source_kind, SourceKind.YOUTUBE_MUSIC)


if __name__ == "__main__":
    unittest.main()

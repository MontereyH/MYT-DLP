"""Unit tests for ProgressParser and PlaylistJSONParser."""

import json
import os
import sys
import unittest

sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "src")))

from mytdlp_core.models.playlist_models import PlaylistJSONParser
from mytdlp_core.models.url_classification import SourceKind
from mytdlp_core.services.progress_parser import ProgressEventKind, ProgressParser


class ProgressAndPlaylistParserTests(unittest.TestCase):
    def test_progress_line_parsing(self) -> None:
        ev = ProgressParser.parse("MYTDLP| 42.5%| 5.20MiB/s| 00:12| 120.4MiB")
        self.assertEqual(ev.kind, ProgressEventKind.PROGRESS)
        self.assertAlmostEqual(ev.progress, 0.425, places=4)
        self.assertEqual(ev.speed, "5.20MiB/s")
        self.assertEqual(ev.eta, "00:12")
        self.assertEqual(ev.size, "120.4MiB")

    def test_na_metrics_cleaned(self) -> None:
        ev = ProgressParser.parse("MYTDLP| 100%| NA| N/A| ~NA")
        self.assertEqual(ev.speed, "")
        self.assertEqual(ev.eta, "")
        self.assertEqual(ev.size, "")

    def test_output_file_and_destination_title(self) -> None:
        ev_file = ProgressParser.parse("MYTDLP_FILE|/home/rey/Downloads/MYT-DLP/Song [abc12345].mp3")
        self.assertEqual(ev_file.kind, ProgressEventKind.OUTPUT_FILE)
        self.assertEqual(ev_file.text, "/home/rey/Downloads/MYT-DLP/Song [abc12345].mp3")

        ev_title = ProgressParser.parse("[download] Destination: /tmp/My Cool Track [dQw4w9WgXcQ].webm")
        self.assertEqual(ev_title.kind, ProgressEventKind.TITLE)
        self.assertEqual(ev_title.text, "My Cool Track")

    def test_converting_and_error(self) -> None:
        self.assertEqual(
            ProgressParser.parse("[ExtractAudio] Destination: song.mp3").kind,
            ProgressEventKind.CONVERTING,
        )
        ev_err = ProgressParser.parse("ERROR: Video unavailable")
        self.assertEqual(ev_err.kind, ProgressEventKind.ERROR)
        self.assertEqual(ev_err.text, "Video unavailable")

    def test_playlist_ndjson_parsing(self) -> None:
        lines = [
            "WARNING: something ignored",
            json.dumps(
                {
                    "id": "vid1",
                    "title": "First Track",
                    "uploader": "Artist A",
                    "duration": 185.4,
                    "playlist_title": "Synthwave Mix",
                    "playlist_index": 1,
                    "url": "vid1",
                }
            ),
            json.dumps(
                {
                    "id": "vid2",
                    "title": "Second Track",
                    "channel": "Artist B",
                    "duration": 3665,
                    "webpage_url": "https://music.youtube.com/watch?v=vid2",
                }
            ),
        ]
        collection = PlaylistJSONParser.parse(lines, SourceKind.YOUTUBE_MUSIC, "Fallback")
        self.assertEqual(collection.title, "Synthwave Mix")
        self.assertTrue(collection.is_playlist)
        self.assertEqual(len(collection.items), 2)
        self.assertEqual(collection.items[0].formatted_duration, "3:05")
        self.assertEqual(collection.items[0].webpage_url, "https://music.youtube.com/watch?v=vid1")
        self.assertEqual(collection.items[1].formatted_duration, "1:01:05")
        self.assertEqual(collection.items[1].uploader, "Artist B")


if __name__ == "__main__":
    unittest.main()

"""Playlist / collection models and NDJSON parser."""

from __future__ import annotations

import json
import math
from dataclasses import dataclass
from typing import Iterable
from urllib.parse import urlsplit

from .url_classification import SourceKind, URLInspector


@dataclass
class DetectedVideoItem:
    id: str
    index: int
    title: str
    uploader: str
    duration_seconds: int | None
    thumbnail_url: str | None
    webpage_url: str
    source_kind: SourceKind
    is_selected: bool = True

    @property
    def index_label(self) -> str:
        return f"#{self.index:02d}"

    @property
    def is_youtube_music(self) -> bool:
        return self.source_kind is SourceKind.YOUTUBE_MUSIC

    @property
    def formatted_duration(self) -> str:
        if self.duration_seconds is None or self.duration_seconds < 0:
            return "--:--"
        seconds = self.duration_seconds
        hours = seconds // 3600
        mins = (seconds % 3600) // 60
        secs = seconds % 60
        if hours > 0:
            return f"{hours}:{mins:02d}:{secs:02d}"
        return f"{mins}:{secs:02d}"


@dataclass
class DetectedCollection:
    title: str
    is_playlist: bool
    source_kind: SourceKind
    items: list[DetectedVideoItem]

    @property
    def selected_count(self) -> int:
        return sum(1 for item in self.items if item.is_selected)

    @property
    def skipped_count(self) -> int:
        return len(self.items) - self.selected_count


class PlaylistJSONParser:
    @staticmethod
    def parse(
        ndjson_lines: Iterable[str],
        fallback_source_kind: SourceKind,
        fallback_title: str,
    ) -> DetectedCollection:
        items: list[DetectedVideoItem] = []
        detected_title: str | None = None
        offset = 0

        for raw_line in ndjson_lines:
            offset += 1
            trimmed = (raw_line or "").strip()
            if not trimmed.startswith("{"):
                continue

            try:
                entry = json.loads(trimmed)
            except json.JSONDecodeError:
                continue

            if not isinstance(entry, dict):
                continue

            if detected_title is None:
                pl_title = entry.get("playlist_title")
                pl = entry.get("playlist")
                if isinstance(pl_title, str) and pl_title:
                    detected_title = pl_title
                elif isinstance(pl, str) and pl:
                    detected_title = pl

            raw_id = entry.get("id") or f"item-{offset}"
            raw_id = str(raw_id)
            title = entry.get("title")
            title = str(title) if isinstance(title, str) and title else f"Untitled ({raw_id})"

            uploader = (
                entry.get("uploader")
                or entry.get("channel")
                or entry.get("playlist_uploader")
                or "Unknown"
            )
            uploader = str(uploader)

            raw_duration = entry.get("duration")
            duration: int | None = None
            if isinstance(raw_duration, (int, float)) and not isinstance(raw_duration, bool):
                if math.isfinite(raw_duration):
                    # Round half away from zero to match Swift/C#
                    duration = int(math.floor(raw_duration + 0.5)) if raw_duration >= 0 else int(math.ceil(raw_duration - 0.5))

            thumb_str: str | None = None
            thumbs = entry.get("thumbnails")
            if isinstance(thumbs, list) and thumbs:
                for t in reversed(thumbs):
                    if isinstance(t, dict) and isinstance(t.get("url"), str) and t["url"]:
                        thumb_str = t["url"]
                        break
            if not thumb_str and isinstance(entry.get("thumbnail"), str) and entry["thumbnail"]:
                thumb_str = entry["thumbnail"]

            thumb_url: str | None = None
            if thumb_str:
                parsed_thumb = urlsplit(thumb_str)
                if parsed_thumb.scheme in ("http", "https") and parsed_thumb.netloc:
                    thumb_url = thumb_str

            webpage_url = entry.get("webpage_url")
            url_field = entry.get("url")
            if isinstance(webpage_url, str) and webpage_url.lower().startswith("http"):
                resolved_url = webpage_url
            elif isinstance(url_field, str) and url_field.lower().startswith("http"):
                resolved_url = url_field
            else:
                id_to_use = str(url_field) if isinstance(url_field, str) and url_field else raw_id
                if fallback_source_kind is SourceKind.YOUTUBE_MUSIC:
                    resolved_url = f"https://music.youtube.com/watch?v={id_to_use}"
                else:
                    resolved_url = f"https://www.youtube.com/watch?v={id_to_use}"

            item_source = fallback_source_kind
            parsed_url = urlsplit(resolved_url)
            if parsed_url.hostname:
                classified = URLInspector.classify_host(parsed_url.hostname)
                if classified is not SourceKind.OTHER:
                    item_source = classified

            pl_index = entry.get("playlist_index")
            index_val = pl_index if isinstance(pl_index, int) else (len(items) + 1)

            items.append(
                DetectedVideoItem(
                    id=f"{raw_id}-{offset}",
                    index=index_val,
                    title=title,
                    uploader=uploader,
                    duration_seconds=duration,
                    thumbnail_url=thumb_url,
                    webpage_url=resolved_url,
                    source_kind=item_source,
                    is_selected=True,
                )
            )

        is_playlist = detected_title is not None or len(items) > 1
        return DetectedCollection(
            title=detected_title or fallback_title,
            is_playlist=is_playlist,
            source_kind=fallback_source_kind,
            items=items,
        )

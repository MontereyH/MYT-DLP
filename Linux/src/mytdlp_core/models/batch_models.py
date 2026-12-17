"""Batch download entry, parsing, deduplication, and folder sanitization."""

from __future__ import annotations

import os
import uuid
from dataclasses import dataclass, field
from typing import Iterable

from .app_settings import AppSettings
from .media_format import AudioBitrate, MediaKind, OutputFormat, VideoResolution
from .url_classification import SourceKind, URLInspector

_INVALID_FOLDER_CHARS = frozenset(("/", ":", "\\", "?", "%", "*", "|", '"', "<", ">"))
_RESERVED_NAMES = frozenset(
    {
        "CON", "PRN", "AUX", "NUL",
        "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
        "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9",
    }
)


@dataclass
class BatchEntry:
    url: str
    source_kind: SourceKind
    is_pure_playlist: bool
    is_video_in_playlist: bool
    format: OutputFormat
    resolution: VideoResolution
    bitrate: AudioBitrate
    single_video_only: bool = True
    id: str = field(default_factory=lambda: str(uuid.uuid4()))

    @property
    def should_expand_as_playlist(self) -> bool:
        return self.is_pure_playlist or (self.is_video_in_playlist and not self.single_video_only)

    @property
    def effective_url(self) -> str:
        normalized = URLInspector.normalize_for_yt_dlp(self.url)
        if self.is_video_in_playlist and self.single_video_only:
            return URLInspector.strip_playlist_parameter(normalized)
        return normalized

    @property
    def is_video_format(self) -> bool:
        return self.format.kind is MediaKind.VIDEO

    @property
    def is_audio_with_bitrate(self) -> bool:
        return self.format.supports_bitrate

    @property
    def is_lossless_audio(self) -> bool:
        return self.format.is_lossless_audio

    def reset_to_default(self, settings: AppSettings) -> None:
        fmt, res, br = BatchBuilder.default_format_config(self.source_kind, settings)
        self.format = fmt
        self.resolution = res
        self.bitrate = br


@dataclass(frozen=True)
class BatchParseResult:
    entries: list[BatchEntry]
    duplicate_count: int
    invalid_lines: list[str]


@dataclass(frozen=True)
class BatchEnqueueSummary:
    queued_count: int
    failed_expansion_urls: list[str]
    destination_folder: str
    folder_name: str


class BatchBuilder:
    @staticmethod
    def default_format_config(
        source_kind: SourceKind,
        settings: AppSettings,
    ) -> tuple[OutputFormat, VideoResolution, AudioBitrate]:
        if source_kind is SourceKind.YOUTUBE_MUSIC:
            return (
                settings.default_youtube_music_format,
                settings.default_youtube_resolution,
                settings.default_youtube_music_bitrate,
            )
        return (
            settings.default_youtube_format,
            settings.default_youtube_resolution,
            settings.default_youtube_music_bitrate,
        )

    @staticmethod
    def parse_entries(
        raw_text: str | None,
        settings: AppSettings,
        existing_urls: Iterable[str] | None = None,
    ) -> BatchParseResult:
        non_empty_lines = [line.strip() for line in (raw_text or "").splitlines() if line.strip()]
        seen_normalized: set[str] = {
            URLInspector.normalize_for_yt_dlp(u) for u in (existing_urls or ())
        }

        entries: list[BatchEntry] = []
        duplicate_count = 0
        invalid_lines: list[str] = []

        for line in non_empty_lines:
            analysis = URLInspector.analyze(line)
            if not analysis.items:
                invalid_lines.append(line)
                continue

            item = analysis.items[0]
            normalized_key = URLInspector.normalize_for_yt_dlp(item.url_string)
            if normalized_key in seen_normalized:
                duplicate_count += 1
                continue
            seen_normalized.add(normalized_key)

            fmt, res, br = BatchBuilder.default_format_config(item.source_kind, settings)
            entries.append(
                BatchEntry(
                    url=item.url_string,
                    source_kind=item.source_kind,
                    is_pure_playlist=item.is_pure_playlist,
                    is_video_in_playlist=item.is_video_in_playlist,
                    format=fmt,
                    resolution=res,
                    bitrate=br,
                    single_video_only=True,
                )
            )

        return BatchParseResult(
            entries=entries,
            duplicate_count=duplicate_count,
            invalid_lines=invalid_lines,
        )

    @staticmethod
    def sanitize_batch_folder_name(raw_name: str | None) -> str | None:
        trimmed = (raw_name or "").strip()
        if not trimmed:
            return None

        replaced = "".join("-" if ch in _INVALID_FOLDER_CHARS else ch for ch in trimmed).strip()
        if not replaced or not replaced.strip("."):
            return None

        replaced = replaced.rstrip(". ")
        if not replaced:
            return None

        if len(replaced) > 80:
            replaced = replaced[:80].rstrip(". ")
        if not replaced:
            return None

        base_name = replaced.split(".")[0].upper()
        if base_name in _RESERVED_NAMES:
            replaced = f"{replaced}-folder"

        return replaced

    @staticmethod
    def resolve_destination_folder(base_directory: str, folder_name: str | None) -> str | None:
        sanitized = BatchBuilder.sanitize_batch_folder_name(folder_name)
        if sanitized is None:
            return None
        return os.path.join(base_directory, sanitized)

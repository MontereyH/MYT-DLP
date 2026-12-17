"""Download task status and DownloadItem model."""

from __future__ import annotations

import uuid
from dataclasses import dataclass, field
from datetime import datetime, timezone
from enum import Enum

from .media_format import AudioBitrate, MediaKind, OutputFormat, VideoResolution
from .url_classification import SourceKind


class DownloadStatusKind(str, Enum):
    QUEUED = "Queued"
    FETCHING_INFO = "FetchingInfo"
    DOWNLOADING = "Downloading"
    CONVERTING = "Converting"
    COMPLETED = "Completed"
    FAILED = "Failed"
    CANCELLED = "Cancelled"

    @property
    def label(self) -> str:
        return {
            DownloadStatusKind.QUEUED: "QUEUED",
            DownloadStatusKind.FETCHING_INFO: "FETCHING",
            DownloadStatusKind.DOWNLOADING: "DOWNLOADING",
            DownloadStatusKind.CONVERTING: "CONVERTING",
            DownloadStatusKind.COMPLETED: "DONE",
            DownloadStatusKind.FAILED: "FAILED",
            DownloadStatusKind.CANCELLED: "CANCELLED",
        }[self]

    @property
    def is_terminal(self) -> bool:
        return self in (
            DownloadStatusKind.COMPLETED,
            DownloadStatusKind.FAILED,
            DownloadStatusKind.CANCELLED,
        )

    @property
    def is_active(self) -> bool:
        return self in (
            DownloadStatusKind.FETCHING_INFO,
            DownloadStatusKind.DOWNLOADING,
            DownloadStatusKind.CONVERTING,
        )


@dataclass
class DownloadItem:
    url: str
    title: str
    source_kind: SourceKind
    format: OutputFormat
    resolution: VideoResolution
    bitrate: AudioBitrate
    destination_folder: str
    batch_folder_name: str | None = None
    thumbnail_url: str | None = None
    status: DownloadStatusKind = DownloadStatusKind.QUEUED
    id: str = field(default_factory=lambda: str(uuid.uuid4()))
    created_at: datetime = field(default_factory=lambda: datetime.now(timezone.utc))
    failure_reason: str | None = None
    progress: float = 0.0
    speed_text: str = ""
    eta_text: str = ""
    total_size_text: str = ""
    output_file_path: str | None = None
    is_log_expanded: bool = False
    log_lines: list[str] = field(default_factory=list)

    @property
    def status_label(self) -> str:
        return self.status.label

    @property
    def is_terminal(self) -> bool:
        return self.status.is_terminal

    @property
    def is_active(self) -> bool:
        return self.status.is_active

    @property
    def is_completed(self) -> bool:
        return self.status is DownloadStatusKind.COMPLETED

    @property
    def is_retryable(self) -> bool:
        return self.status in (DownloadStatusKind.FAILED, DownloadStatusKind.CANCELLED)

    @property
    def is_youtube_music(self) -> bool:
        return self.source_kind is SourceKind.YOUTUBE_MUSIC

    @property
    def progress_percent_text(self) -> str:
        clamped = max(0.0, min(1.0, self.progress))
        return f"{int(round(clamped * 100))}%"

    @property
    def format_badge(self) -> str:
        return self.format.display_name

    @property
    def quality_badge(self) -> str | None:
        if self.format.kind is MediaKind.VIDEO and self.resolution is not VideoResolution.BEST:
            return self.resolution.short_label
        if self.format.supports_bitrate and self.bitrate is not AudioBitrate.BEST:
            return self.bitrate.short_label
        return None

    def set_progress(self, value: float) -> None:
        self.progress = max(0.0, min(1.0, float(value)))

    def append_log(self, line: str) -> None:
        self.log_lines.append(line)
        if len(self.log_lines) > 100:
            del self.log_lines[:-100]

    @property
    def log_text(self) -> str:
        if not self.log_lines:
            return "No log output yet."
        return "\n".join(self.log_lines)

"""Parses yt-dlp stdout/stderr lines into structured ProgressEvent instances."""

from __future__ import annotations

import os
import re
from dataclasses import dataclass
from enum import Enum

_TRAILING_ID_RE = re.compile(r" \[[A-Za-z0-9_-]{6,}\]$")


class ProgressEventKind(str, Enum):
    PROGRESS = "Progress"
    CONVERTING = "Converting"
    OUTPUT_FILE = "OutputFile"
    TITLE = "Title"
    ERROR = "Error"
    LOG = "Log"


@dataclass(frozen=True)
class ProgressEvent:
    kind: ProgressEventKind
    progress: float = 0.0
    speed: str = ""
    eta: str = ""
    size: str = ""
    text: str = ""

    @classmethod
    def make_progress(cls, progress: float, speed: str, eta: str, size: str) -> "ProgressEvent":
        return cls(ProgressEventKind.PROGRESS, progress=progress, speed=speed, eta=eta, size=size)

    @classmethod
    def make_converting(cls, line: str) -> "ProgressEvent":
        return cls(ProgressEventKind.CONVERTING, text=line)

    @classmethod
    def make_output_file(cls, path: str) -> "ProgressEvent":
        return cls(ProgressEventKind.OUTPUT_FILE, text=path)

    @classmethod
    def make_title(cls, title: str) -> "ProgressEvent":
        return cls(ProgressEventKind.TITLE, text=title)

    @classmethod
    def make_error(cls, message: str) -> "ProgressEvent":
        return cls(ProgressEventKind.ERROR, text=message)

    @classmethod
    def make_log(cls, line: str) -> "ProgressEvent":
        return cls(ProgressEventKind.LOG, text=line)


class ProgressParser:
    @staticmethod
    def parse(raw_line: str | None) -> ProgressEvent:
        line = (raw_line or "").strip()
        if not line:
            return ProgressEvent.make_log("")

        if line.startswith("MYTDLP|"):
            parts = line.split("|")
            if len(parts) >= 5:
                raw_percent = parts[1].replace("%", "").strip()
                try:
                    percent_val = float(raw_percent)
                except ValueError:
                    percent_val = 0.0
                normalized = max(0.0, min(1.0, percent_val / 100.0))
                speed = ProgressParser._clean_metric(parts[2])
                eta = ProgressParser._clean_metric(parts[3])
                size = ProgressParser._clean_metric(parts[4])
                return ProgressEvent.make_progress(normalized, speed, eta, size)

        if line.startswith("MYTDLP_FILE|"):
            path = line[len("MYTDLP_FILE|"):].strip()
            if path:
                return ProgressEvent.make_output_file(path)

        if line.startswith(
            (
                "[ExtractAudio]",
                "[Merger]",
                "[VideoRemuxer]",
                "[VideoConvertor]",
                "[Metadata]",
                "[EmbedThumbnail]",
            )
        ):
            return ProgressEvent.make_converting(line)

        if line.startswith("[download] Destination:"):
            path = line[len("[download] Destination:"):].strip()
            file_name = ProgressParser._extract_file_name(path)
            if file_name:
                return ProgressEvent.make_title(ProgressParser._strip_id_from_filename(file_name))

        if line.startswith("ERROR:"):
            message = line[len("ERROR:"):].strip()
            return ProgressEvent.make_error(message or line)

        return ProgressEvent.make_log(line)

    @staticmethod
    def _clean_metric(raw: str) -> str:
        trimmed = raw.strip()
        if trimmed in ("NA", "N/A", "~NA"):
            return ""
        return trimmed

    @staticmethod
    def _extract_file_name(path: str) -> str:
        idx = max(path.rfind("/"), path.rfind("\\"))
        return path[idx + 1:] if idx >= 0 else path

    @staticmethod
    def _strip_id_from_filename(file_name: str) -> str:
        stem, _ = os.path.splitext(file_name)
        return _TRAILING_ID_RE.sub("", stem)

"""Media format, resolution, bitrate, and browser cookie enums."""

from __future__ import annotations

from enum import Enum


class MediaKind(str, Enum):
    VIDEO = "Video"
    AUDIO = "Audio"

    @property
    def display_name(self) -> str:
        return "VIDEO" if self is MediaKind.VIDEO else "AUDIO"


class OutputFormat(str, Enum):
    # Video formats
    MP4 = "Mp4"
    MKV = "Mkv"
    WEBM = "Webm"
    MOV = "Mov"
    AVI = "Avi"

    # Audio formats
    MP3 = "Mp3"
    WAV = "Wav"
    FLAC = "Flac"
    M4A = "M4a"
    OPUS = "Opus"
    OGG = "Ogg"

    @property
    def kind(self) -> MediaKind:
        if self in _VIDEO_FORMATS:
            return MediaKind.VIDEO
        return MediaKind.AUDIO

    @property
    def file_extension(self) -> str:
        return self.value.lower()

    @property
    def display_name(self) -> str:
        return self.value.upper()

    @property
    def is_lossless_audio(self) -> bool:
        return self in (OutputFormat.WAV, OutputFormat.FLAC)

    @property
    def supports_bitrate(self) -> bool:
        return self.kind is MediaKind.AUDIO and not self.is_lossless_audio

    @property
    def supports_thumbnail_embed(self) -> bool:
        return self in (
            OutputFormat.MP3,
            OutputFormat.M4A,
            OutputFormat.FLAC,
            OutputFormat.OGG,
            OutputFormat.OPUS,
            OutputFormat.MP4,
            OutputFormat.MKV,
            OutputFormat.MOV,
        )

    @classmethod
    def from_str(cls, raw: str, default: "OutputFormat" = None) -> "OutputFormat":  # type: ignore[assignment]
        lowered = (raw or "").strip().lower()
        for member in cls:
            if member.value.lower() == lowered or member.name.lower() == lowered:
                return member
        return default if default is not None else cls.MP4


_VIDEO_FORMATS = (
    OutputFormat.MP4,
    OutputFormat.MKV,
    OutputFormat.WEBM,
    OutputFormat.MOV,
    OutputFormat.AVI,
)

VIDEO_FORMATS: tuple[OutputFormat, ...] = _VIDEO_FORMATS
AUDIO_FORMATS: tuple[OutputFormat, ...] = (
    OutputFormat.MP3,
    OutputFormat.WAV,
    OutputFormat.FLAC,
    OutputFormat.M4A,
    OutputFormat.OPUS,
    OutputFormat.OGG,
)
ALL_FORMATS: tuple[OutputFormat, ...] = VIDEO_FORMATS + AUDIO_FORMATS


class VideoResolution(str, Enum):
    BEST = "Best"
    P2160 = "P2160"
    P1440 = "P1440"
    P1080 = "P1080"
    P720 = "P720"
    P480 = "P480"

    @property
    def max_height(self) -> int | None:
        return {
            VideoResolution.BEST: None,
            VideoResolution.P2160: 2160,
            VideoResolution.P1440: 1440,
            VideoResolution.P1080: 1080,
            VideoResolution.P720: 720,
            VideoResolution.P480: 480,
        }[self]

    @property
    def short_label(self) -> str:
        return {
            VideoResolution.BEST: "BEST",
            VideoResolution.P2160: "4K",
            VideoResolution.P1440: "1440P",
            VideoResolution.P1080: "1080P",
            VideoResolution.P720: "720P",
            VideoResolution.P480: "480P",
        }[self]

    @classmethod
    def from_str(cls, raw: str, default: "VideoResolution" = None) -> "VideoResolution":  # type: ignore[assignment]
        lowered = (raw or "").strip().lower()
        for member in cls:
            if member.value.lower() == lowered or member.name.lower() == lowered:
                return member
        return default if default is not None else cls.BEST


ALL_RESOLUTIONS: tuple[VideoResolution, ...] = tuple(VideoResolution)


class AudioBitrate(str, Enum):
    BEST = "Best"
    K320 = "K320"
    K256 = "K256"
    K192 = "K192"
    K128 = "K128"

    @property
    def yt_dlp_value(self) -> str:
        return {
            AudioBitrate.BEST: "0",
            AudioBitrate.K320: "320K",
            AudioBitrate.K256: "256K",
            AudioBitrate.K192: "192K",
            AudioBitrate.K128: "128K",
        }[self]

    @property
    def short_label(self) -> str:
        return {
            AudioBitrate.BEST: "BEST",
            AudioBitrate.K320: "320K",
            AudioBitrate.K256: "256K",
            AudioBitrate.K192: "192K",
            AudioBitrate.K128: "128K",
        }[self]

    @classmethod
    def from_str(cls, raw: str, default: "AudioBitrate" = None) -> "AudioBitrate":  # type: ignore[assignment]
        lowered = (raw or "").strip().lower()
        for member in cls:
            if member.value.lower() == lowered or member.name.lower() == lowered:
                return member
        return default if default is not None else cls.K320


ALL_BITRATES: tuple[AudioBitrate, ...] = tuple(AudioBitrate)


class BrowserCookieSource(str, Enum):
    NONE = "None"
    FIREFOX = "Firefox"
    CHROME = "Chrome"
    CHROMIUM = "Chromium"
    BRAVE = "Brave"
    EDGE = "Edge"
    OPERA = "Opera"
    VIVALDI = "Vivaldi"
    COOKIES_FILE = "CookiesFile"

    @property
    def display_name(self) -> str:
        return {
            BrowserCookieSource.NONE: "None",
            BrowserCookieSource.FIREFOX: "Firefox",
            BrowserCookieSource.CHROME: "Chrome",
            BrowserCookieSource.CHROMIUM: "Chromium",
            BrowserCookieSource.BRAVE: "Brave",
            BrowserCookieSource.EDGE: "Edge",
            BrowserCookieSource.OPERA: "Opera",
            BrowserCookieSource.VIVALDI: "Vivaldi",
            BrowserCookieSource.COOKIES_FILE: "Cookies File (cookies.txt)",
        }[self]

    @property
    def yt_dlp_browser_argument(self) -> str | None:
        return {
            BrowserCookieSource.FIREFOX: "firefox",
            BrowserCookieSource.CHROME: "chrome",
            BrowserCookieSource.CHROMIUM: "chromium",
            BrowserCookieSource.BRAVE: "brave",
            BrowserCookieSource.EDGE: "edge",
            BrowserCookieSource.OPERA: "opera",
            BrowserCookieSource.VIVALDI: "vivaldi",
        }.get(self)

    @classmethod
    def from_str(cls, raw: str, default: "BrowserCookieSource" = None) -> "BrowserCookieSource":  # type: ignore[assignment]
        lowered = (raw or "").strip().lower()
        for member in cls:
            if member.value.lower() == lowered or member.name.lower() == lowered:
                return member
        return default if default is not None else cls.NONE


ALL_COOKIE_SOURCES: tuple[BrowserCookieSource, ...] = tuple(BrowserCookieSource)

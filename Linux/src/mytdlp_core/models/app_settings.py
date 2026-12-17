"""Application settings model and JSON-backed SettingsStore for Linux (XDG)."""

from __future__ import annotations

import json
import os
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

from .media_format import AudioBitrate, BrowserCookieSource, OutputFormat, VideoResolution


def default_download_directory() -> str:
    return str(Path.home() / "Downloads" / "MYT-DLP")


def default_config_directory() -> str:
    xdg = os.environ.get("XDG_CONFIG_HOME", "").strip()
    base = Path(xdg) if xdg else (Path.home() / ".config")
    return str(base / "MYT-DLP")


def default_data_directory() -> str:
    xdg = os.environ.get("XDG_DATA_HOME", "").strip()
    base = Path(xdg) if xdg else (Path.home() / ".local" / "share")
    return str(base / "MYT-DLP")


def expand_path(raw_path: str | None) -> str:
    if not raw_path or not raw_path.strip():
        return default_download_directory()
    expanded = os.path.expandvars(raw_path.strip())
    expanded = os.path.expanduser(expanded)
    return expanded


def _clamp_concurrent(value: int) -> int:
    return max(1, min(4, int(value)))


@dataclass
class AppSettings:
    download_directory_path: str = ""
    default_youtube_format: OutputFormat = OutputFormat.MP4
    default_youtube_resolution: VideoResolution = VideoResolution.BEST
    default_youtube_music_format: OutputFormat = OutputFormat.MP3
    default_youtube_music_bitrate: AudioBitrate = AudioBitrate.K320
    embed_metadata: bool = True
    embed_thumbnail: bool = True
    create_playlist_subfolder: bool = True
    max_concurrent_downloads: int = 2
    cookie_browser: BrowserCookieSource = BrowserCookieSource.NONE
    cookies_file_path: str = ""

    def __post_init__(self) -> None:
        if not self.download_directory_path or not self.download_directory_path.strip():
            self.download_directory_path = default_download_directory()
        self.max_concurrent_downloads = _clamp_concurrent(self.max_concurrent_downloads)
        if self.cookies_file_path is None:
            self.cookies_file_path = ""

    @property
    def resolved_download_directory(self) -> str:
        return expand_path(self.download_directory_path)

    def clone(self) -> "AppSettings":
        return AppSettings(
            download_directory_path=self.download_directory_path,
            default_youtube_format=self.default_youtube_format,
            default_youtube_resolution=self.default_youtube_resolution,
            default_youtube_music_format=self.default_youtube_music_format,
            default_youtube_music_bitrate=self.default_youtube_music_bitrate,
            embed_metadata=self.embed_metadata,
            embed_thumbnail=self.embed_thumbnail,
            create_playlist_subfolder=self.create_playlist_subfolder,
            max_concurrent_downloads=self.max_concurrent_downloads,
            cookie_browser=self.cookie_browser,
            cookies_file_path=self.cookies_file_path,
        )

    def to_dict(self) -> dict:
        return {
            "downloadDirectoryPath": self.download_directory_path,
            "defaultYouTubeFormat": self.default_youtube_format.value,
            "defaultYouTubeResolution": self.default_youtube_resolution.value,
            "defaultYouTubeMusicFormat": self.default_youtube_music_format.value,
            "defaultYouTubeMusicBitrate": self.default_youtube_music_bitrate.value,
            "embedMetadata": self.embed_metadata,
            "embedThumbnail": self.embed_thumbnail,
            "createPlaylistSubfolder": self.create_playlist_subfolder,
            "maxConcurrentDownloads": self.max_concurrent_downloads,
            "cookieBrowser": self.cookie_browser.value,
            "cookiesFilePath": self.cookies_file_path,
        }

    @classmethod
    def from_dict(cls, data: dict) -> "AppSettings":
        lowered = {k.lower(): v for k, v in data.items()}
        dl_dir = lowered.get("downloaddirectorypath") or default_download_directory()
        try:
            max_conc = _clamp_concurrent(int(lowered.get("maxconcurrentdownloads", 2)))
        except (TypeError, ValueError):
            max_conc = 2

        return cls(
            download_directory_path=str(dl_dir),
            default_youtube_format=OutputFormat.from_str(
                str(lowered.get("defaultyoutubeformat", "Mp4")), OutputFormat.MP4
            ),
            default_youtube_resolution=VideoResolution.from_str(
                str(lowered.get("defaultyoutuberesolution", "Best")), VideoResolution.BEST
            ),
            default_youtube_music_format=OutputFormat.from_str(
                str(lowered.get("defaultyoutubemusicformat", "Mp3")), OutputFormat.MP3
            ),
            default_youtube_music_bitrate=AudioBitrate.from_str(
                str(lowered.get("defaultyoutubemusicbitrate", "K320")), AudioBitrate.K320
            ),
            embed_metadata=bool(lowered.get("embedmetadata", True)),
            embed_thumbnail=bool(lowered.get("embedthumbnail", True)),
            create_playlist_subfolder=bool(lowered.get("createplaylistsubfolder", True)),
            max_concurrent_downloads=max_conc,
            cookie_browser=BrowserCookieSource.from_str(
                str(lowered.get("cookiebrowser", "None")), BrowserCookieSource.NONE
            ),
            cookies_file_path=str(lowered.get("cookiesfilepath") or ""),
        )


class SettingsStore:
    def __init__(self, settings_file_path: str | None = None) -> None:
        self._settings_file_path = settings_file_path or str(
            Path(default_config_directory()) / "settings.json"
        )
        self._listeners: list[Callable[[], None]] = []
        self._settings: AppSettings = self._load_from_disk() or AppSettings()

    @property
    def settings_file_path(self) -> str:
        return self._settings_file_path

    @property
    def settings(self) -> AppSettings:
        return self._settings

    def subscribe(self, listener: Callable[[], None]) -> None:
        if listener not in self._listeners:
            self._listeners.append(listener)

    def unsubscribe(self, listener: Callable[[], None]) -> None:
        if listener in self._listeners:
            self._listeners.remove(listener)

    def _notify(self) -> None:
        for listener in list(self._listeners):
            try:
                listener()
            except Exception:
                pass

    def _update(self, mutator: Callable[[AppSettings], None]) -> None:
        mutator(self._settings)
        self._save_to_disk()
        self._notify()

    @property
    def download_directory_path(self) -> str:
        return self._settings.download_directory_path

    @download_directory_path.setter
    def download_directory_path(self, value: str) -> None:
        self._update(lambda s: setattr(s, "download_directory_path", value or default_download_directory()))

    @property
    def default_youtube_format(self) -> OutputFormat:
        return self._settings.default_youtube_format

    @default_youtube_format.setter
    def default_youtube_format(self, value: OutputFormat) -> None:
        self._update(lambda s: setattr(s, "default_youtube_format", value))

    @property
    def default_youtube_resolution(self) -> VideoResolution:
        return self._settings.default_youtube_resolution

    @default_youtube_resolution.setter
    def default_youtube_resolution(self, value: VideoResolution) -> None:
        self._update(lambda s: setattr(s, "default_youtube_resolution", value))

    @property
    def default_youtube_music_format(self) -> OutputFormat:
        return self._settings.default_youtube_music_format

    @default_youtube_music_format.setter
    def default_youtube_music_format(self, value: OutputFormat) -> None:
        self._update(lambda s: setattr(s, "default_youtube_music_format", value))

    @property
    def default_youtube_music_bitrate(self) -> AudioBitrate:
        return self._settings.default_youtube_music_bitrate

    @default_youtube_music_bitrate.setter
    def default_youtube_music_bitrate(self, value: AudioBitrate) -> None:
        self._update(lambda s: setattr(s, "default_youtube_music_bitrate", value))

    @property
    def embed_metadata(self) -> bool:
        return self._settings.embed_metadata

    @embed_metadata.setter
    def embed_metadata(self, value: bool) -> None:
        self._update(lambda s: setattr(s, "embed_metadata", bool(value)))

    @property
    def embed_thumbnail(self) -> bool:
        return self._settings.embed_thumbnail

    @embed_thumbnail.setter
    def embed_thumbnail(self, value: bool) -> None:
        self._update(lambda s: setattr(s, "embed_thumbnail", bool(value)))

    @property
    def create_playlist_subfolder(self) -> bool:
        return self._settings.create_playlist_subfolder

    @create_playlist_subfolder.setter
    def create_playlist_subfolder(self, value: bool) -> None:
        self._update(lambda s: setattr(s, "create_playlist_subfolder", bool(value)))

    @property
    def max_concurrent_downloads(self) -> int:
        return self._settings.max_concurrent_downloads

    @max_concurrent_downloads.setter
    def max_concurrent_downloads(self, value: int) -> None:
        self._update(lambda s: setattr(s, "max_concurrent_downloads", _clamp_concurrent(value)))

    @property
    def cookie_browser(self) -> BrowserCookieSource:
        return self._settings.cookie_browser

    @cookie_browser.setter
    def cookie_browser(self, value: BrowserCookieSource) -> None:
        self._update(lambda s: setattr(s, "cookie_browser", value))

    @property
    def cookies_file_path(self) -> str:
        return self._settings.cookies_file_path

    @cookies_file_path.setter
    def cookies_file_path(self, value: str) -> None:
        self._update(lambda s: setattr(s, "cookies_file_path", value or ""))

    def reset_download_directory(self) -> None:
        self.download_directory_path = default_download_directory()

    def ensure_download_directory_exists(self) -> None:
        Path(self._settings.resolved_download_directory).mkdir(parents=True, exist_ok=True)

    def _load_from_disk(self) -> AppSettings | None:
        try:
            path = Path(self._settings_file_path)
            if not path.is_file():
                return None
            raw = json.loads(path.read_text(encoding="utf-8"))
            if not isinstance(raw, dict):
                return None
            return AppSettings.from_dict(raw)
        except Exception:
            return None

    def _save_to_disk(self) -> None:
        try:
            path = Path(self._settings_file_path)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps(self._settings.to_dict(), indent=2), encoding="utf-8")
        except Exception:
            pass

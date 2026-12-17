"""URL inspection, classification, YouTube Music normalization, and playlist stripping."""

from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from urllib.parse import unquote, urlsplit, urlunsplit


class SourceKind(str, Enum):
    YOUTUBE = "YouTube"
    YOUTUBE_MUSIC = "YouTubeMusic"
    OTHER = "Other"

    @property
    def badge_label(self) -> str:
        return {
            SourceKind.YOUTUBE: "YOUTUBE",
            SourceKind.YOUTUBE_MUSIC: "YT MUSIC",
            SourceKind.OTHER: "URL",
        }[self]


@dataclass(frozen=True)
class URLAnalysisItem:
    url_string: str
    source_kind: SourceKind
    is_pure_playlist: bool
    is_video_in_playlist: bool


@dataclass(frozen=True)
class InputAnalysis:
    urls: list[str]
    items: list[URLAnalysisItem]
    primary_source_kind: SourceKind
    is_batch: bool
    is_pure_playlist: bool
    is_video_in_playlist: bool
    has_valid_url: bool

    @property
    def requires_inspection(self) -> bool:
        return self.is_batch or self.is_pure_playlist

    def requires_inspection_for(self, single_video_only: bool) -> bool:
        if self.is_batch:
            return True
        if self.is_pure_playlist:
            return True
        if self.is_video_in_playlist and not single_video_only:
            return True
        return False


class URLInspector:
    @staticmethod
    def analyze(raw_text: str | None) -> InputAnalysis:
        lines = [line.strip() for line in (raw_text or "").splitlines() if line.strip()]
        valid_items: list[URLAnalysisItem] = []

        for line in lines:
            try:
                parsed = urlsplit(line)
            except ValueError:
                continue

            scheme = parsed.scheme.lower()
            if scheme not in ("http", "https"):
                continue

            host = (parsed.hostname or "").lower()
            if not host:
                continue

            source = URLInspector.classify_host(host)
            path = (parsed.path or "").lower()
            query_items = URLInspector._parse_query(parsed.query)

            has_list_param = any(k == "list" and bool(v) for k, v in query_items)
            has_video_param = any(k == "v" and bool(v) for k, v in query_items)
            is_short_link = host == "youtu.be" and len(path) > 1

            is_playlist_path = (
                path.startswith("/playlist")
                or path.startswith("/browse/")
                or path.startswith("/album/")
                or path.endswith("/videos")
                or path.endswith("/releases")
            )

            is_pure_playlist = is_playlist_path or (has_list_param and not has_video_param and not is_short_link)
            is_video_in_playlist = has_list_param and (has_video_param or is_short_link)

            valid_items.append(
                URLAnalysisItem(
                    url_string=line,
                    source_kind=source,
                    is_pure_playlist=is_pure_playlist,
                    is_video_in_playlist=is_video_in_playlist,
                )
            )

        if not valid_items:
            primary = SourceKind.OTHER
        elif all(i.source_kind is SourceKind.YOUTUBE_MUSIC for i in valid_items):
            primary = SourceKind.YOUTUBE_MUSIC
        else:
            primary = valid_items[0].source_kind

        is_batch = len(valid_items) > 1
        is_pure = len(valid_items) == 1 and valid_items[0].is_pure_playlist
        is_vid_in_pl = len(valid_items) == 1 and valid_items[0].is_video_in_playlist

        return InputAnalysis(
            urls=[i.url_string for i in valid_items],
            items=valid_items,
            primary_source_kind=primary,
            is_batch=is_batch,
            is_pure_playlist=is_pure,
            is_video_in_playlist=is_vid_in_pl,
            has_valid_url=bool(valid_items),
        )

    @staticmethod
    def classify_host(host: str | None) -> SourceKind:
        lower = (host or "").lower()
        if lower == "music.youtube.com" or lower.endswith(".music.youtube.com"):
            return SourceKind.YOUTUBE_MUSIC

        if (
            lower == "youtu.be"
            or lower == "youtube.com"
            or lower.endswith(".youtube.com")
            or lower == "youtube-nocookie.com"
            or lower.endswith(".youtube-nocookie.com")
        ):
            return SourceKind.YOUTUBE

        return SourceKind.OTHER

    @staticmethod
    def normalize_for_yt_dlp(url_string: str) -> str:
        try:
            parsed = urlsplit(url_string)
        except ValueError:
            return url_string

        host = (parsed.hostname or "").lower()
        if host != "music.youtube.com" and not host.endswith(".music.youtube.com"):
            return url_string

        path = parsed.path or ""
        if path.startswith("/browse/VL"):
            list_id = path[len("/browse/VL"):]
            if list_id:
                return f"https://music.youtube.com/playlist?list={list_id}"
        elif path.lower() == "/browse/femusic_liked_videos":
            return "https://music.youtube.com/playlist?list=LM"

        return url_string

    @staticmethod
    def strip_playlist_parameter(url_string: str) -> str:
        """
        CRITICAL INVARIANT: Only strips list, index, start_radio when the URL targets a single video
        (v= present or youtu.be/<id>). Never strips list= from /playlist URLs.
        """
        try:
            parsed = urlsplit(url_string)
        except ValueError:
            return url_string

        if not parsed.query:
            return url_string

        host = (parsed.hostname or "").lower()
        query_items = URLInspector._parse_query_raw(parsed.query)

        has_video_param = any(k == "v" and bool(raw_v) for k, _, raw_v, _ in query_items)
        is_short_link = host == "youtu.be" and len(parsed.path or "") > 1

        if not has_video_param and not is_short_link:
            return url_string

        filtered = [
            item for item in query_items if item[0] not in ("list", "index", "start_radio")
        ]

        new_query = "&".join(
            f"{raw_k}={raw_v}" if has_eq else raw_k
            for _, raw_k, raw_v, has_eq in filtered
        )

        return urlunsplit((parsed.scheme, parsed.netloc, parsed.path, new_query, parsed.fragment))

    @staticmethod
    def _parse_query(query: str) -> list[tuple[str, str]]:
        result: list[tuple[str, str]] = []
        if not query:
            return result
        trimmed = query[1:] if query.startswith("?") else query
        for part in trimmed.split("&"):
            if not part:
                continue
            if "=" in part:
                k, v = part.split("=", 1)
                result.append((unquote(k), unquote(v)))
            else:
                result.append((unquote(part), ""))
        return result

    @staticmethod
    def _parse_query_raw(query: str) -> list[tuple[str, str, str, bool]]:
        result: list[tuple[str, str, str, bool]] = []
        if not query:
            return result
        trimmed = query[1:] if query.startswith("?") else query
        for part in trimmed.split("&"):
            if not part:
                continue
            if "=" in part:
                raw_k, raw_v = part.split("=", 1)
                result.append((unquote(raw_k), raw_k, raw_v, True))
            else:
                result.append((unquote(part), part, "", False))
        return result

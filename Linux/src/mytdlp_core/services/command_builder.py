"""Pure yt-dlp CLI argument generator and folder name sanitization."""

from __future__ import annotations

import os
from typing import Iterable

from ..models.media_format import (
    AudioBitrate,
    BrowserCookieSource,
    MediaKind,
    OutputFormat,
    VideoResolution,
)

_INVALID_FOLDER_CHARS = frozenset(("/", ":", "\\", "?", "%", "*", "|", '"', "<", ">"))


class CommandBuilder:
    @staticmethod
    def inspection_arguments(
        urls: Iterable[str],
        no_playlist: bool,
        cookie_browser: BrowserCookieSource,
        bin_directory: str,
        deno_path: str | None,
        cookies_file_path: str | None = None,
    ) -> list[str]:
        args: list[str] = [
            "--ignore-errors",
            "--flat-playlist",
            "--dump-json",
            "--no-warnings",
        ]

        if no_playlist:
            args.append("--no-playlist")

        if deno_path and deno_path.strip():
            args.extend(["--js-runtimes", f"deno:{deno_path}"])

        args.extend(["--ffmpeg-location", bin_directory])
        CommandBuilder._append_cookie_arguments(args, cookie_browser, cookies_file_path)
        args.extend(urls)
        return args

    @staticmethod
    def download_arguments(
        url: str,
        fmt: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate,
        destination_folder: str,
        embed_metadata: bool,
        embed_thumbnail: bool,
        cookie_browser: BrowserCookieSource,
        bin_directory: str,
        deno_path: str | None,
        cookies_file_path: str | None = None,
    ) -> list[str]:
        args: list[str] = [
            "--newline",
            "--no-playlist",
            "--progress",
            "--progress-template",
            "download:MYTDLP|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_estimate_str)s",
            "--print",
            "after_move:MYTDLP_FILE|%(filepath)s",
            "--ffmpeg-location",
            bin_directory,
        ]

        if deno_path and deno_path.strip():
            args.extend(["--js-runtimes", f"deno:{deno_path}"])

        CommandBuilder._append_cookie_arguments(args, cookie_browser, cookies_file_path)

        output_template = os.path.join(destination_folder, "%(title).180B [%(id)s].%(ext)s")
        args.extend(["-o", output_template])

        if fmt.kind is MediaKind.AUDIO:
            args.extend(["-f", "bestaudio/best", "-x", "--audio-format", fmt.file_extension])
            if fmt.supports_bitrate:
                args.extend(["--audio-quality", bitrate.yt_dlp_value])
        else:
            height_filter = f"[height<={resolution.max_height}]" if resolution.max_height is not None else ""
            if fmt is OutputFormat.MP4:
                selector = (
                    f"bestvideo[ext=mp4]{height_filter}+bestaudio[ext=m4a]"
                    f"/bestvideo{height_filter}+bestaudio/best{height_filter}/best"
                )
                args.extend(["-f", selector, "--merge-output-format", "mp4", "--remux-video", "mp4"])
            elif fmt is OutputFormat.MKV:
                selector = f"bestvideo{height_filter}+bestaudio/best{height_filter}/best"
                args.extend(["-f", selector, "--merge-output-format", "mkv", "--remux-video", "mkv"])
            elif fmt is OutputFormat.WEBM:
                selector = (
                    f"bestvideo[ext=webm]{height_filter}+bestaudio[ext=webm]"
                    f"/bestvideo{height_filter}+bestaudio/best{height_filter}/best"
                )
                args.extend(["-f", selector, "--merge-output-format", "webm"])
            elif fmt is OutputFormat.MOV:
                selector = f"bestvideo{height_filter}+bestaudio/best{height_filter}/best"
                args.extend(["-f", selector, "--recode-video", "mov"])
            elif fmt is OutputFormat.AVI:
                selector = f"bestvideo{height_filter}+bestaudio/best{height_filter}/best"
                args.extend(["-f", selector, "--recode-video", "avi"])

        if embed_metadata:
            args.append("--embed-metadata")

        if embed_thumbnail and fmt.supports_thumbnail_embed:
            args.extend(["--embed-thumbnail", "--convert-thumbnails", "jpg"])

        args.append(url)
        return args

    @staticmethod
    def sanitize_folder_name(name: str | None) -> str:
        raw = name or ""
        cleaned = "".join("-" if ch in _INVALID_FOLDER_CHARS else ch for ch in raw).strip().rstrip(". ")
        if not cleaned:
            return "Playlist"
        if len(cleaned) > 80:
            return cleaned[:80].rstrip(". ")
        return cleaned

    @staticmethod
    def _append_cookie_arguments(
        args: list[str],
        cookie_browser: BrowserCookieSource,
        cookies_file_path: str | None,
    ) -> None:
        if cookie_browser is BrowserCookieSource.COOKIES_FILE:
            if cookies_file_path and cookies_file_path.strip():
                args.extend(["--cookies", cookies_file_path.strip()])
            return

        cookie_arg = cookie_browser.yt_dlp_browser_argument
        if cookie_arg:
            args.extend(["--cookies-from-browser", cookie_arg])

"""Self-managed Linux static dependency installer/updater (yt-dlp, ffmpeg+ffprobe, deno)."""

from __future__ import annotations

import json
import os
import platform
import shutil
import stat
import tarfile
import tempfile
import threading
import time
import urllib.request
import zipfile
from dataclasses import dataclass
from datetime import datetime
from enum import Enum
from pathlib import Path
from typing import Callable

from ..models.app_settings import default_data_directory
from .process_runner import DEFAULT_PROCESS_RUNNER, ProcessRunnerProtocol


class ManagedToolId(str, Enum):
    YT_DLP = "YtDlp"
    FFMPEG = "Ffmpeg"
    DENO = "Deno"

    @property
    def display_name(self) -> str:
        return {
            ManagedToolId.YT_DLP: "yt-dlp",
            ManagedToolId.FFMPEG: "ffmpeg + ffprobe",
            ManagedToolId.DENO: "deno (JS Runtime)",
        }[self]

    @property
    def subtitle(self) -> str:
        return {
            ManagedToolId.YT_DLP: "Core YouTube & YT Music downloader",
            ManagedToolId.FFMPEG: "Media muxing, conversion & cover art",
            ManagedToolId.DENO: "JavaScript runtime for YouTube extraction",
        }[self]

    @property
    def is_required(self) -> bool:
        return self in (ManagedToolId.YT_DLP, ManagedToolId.FFMPEG)


ALL_TOOLS: tuple[ManagedToolId, ...] = (
    ManagedToolId.YT_DLP,
    ManagedToolId.FFMPEG,
    ManagedToolId.DENO,
)


@dataclass
class DependencyInfo:
    id: ManagedToolId
    is_installed: bool = False
    installed_version: str | None = None
    latest_version: str | None = None
    update_available: bool = False
    is_working: bool = False
    progress: float = 0.0
    status_message: str = "Not checked"

    @property
    def display_name(self) -> str:
        return self.id.display_name

    @property
    def subtitle(self) -> str:
        return self.id.subtitle

    @property
    def is_required(self) -> bool:
        return self.id.is_required

    @property
    def installed_badge_text(self) -> str:
        return self.installed_version or "INSTALLED"

    @property
    def missing_badge_text(self) -> str:
        return "MISSING (REQUIRED)" if self.is_required else "NOT INSTALLED"

    @property
    def latest_badge_text(self) -> str:
        return f"LATEST: {self.latest_version}" if self.latest_version else ""

    @property
    def action_button_title(self) -> str:
        if self.is_working:
            return "WORKING..."
        if not self.is_installed:
            return "INSTALL"
        if self.update_available:
            return "UPDATE"
        return "REINSTALL / UPDATE"


def _is_arm64() -> bool:
    machine = platform.machine().lower()
    return machine in ("aarch64", "arm64")


def _yt_dlp_download_url() -> str:
    if _is_arm64():
        return "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux_aarch64"
    return "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_linux"


def _ffmpeg_archive_download_url() -> str:
    if _is_arm64():
        return "https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-linuxarm64-gpl.tar.xz"
    return "https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-linux64-gpl.tar.xz"


def _deno_zip_download_url() -> str:
    if _is_arm64():
        return "https://github.com/denoland/deno/releases/latest/download/deno-aarch64-unknown-linux-gnu.zip"
    return "https://github.com/denoland/deno/releases/latest/download/deno-x86_64-unknown-linux-gnu.zip"


def _is_executable_file(path: str) -> bool:
    return os.path.isfile(path) and os.access(path, os.X_OK)


def _normalize_version(raw: str) -> str:
    trimmed = raw.strip()
    if trimmed.startswith(("v", "V")):
        return trimmed[1:]
    return trimmed


class DependencyManager:
    def __init__(
        self,
        bin_directory: str | None = None,
        process_runner: ProcessRunnerProtocol | None = None,
        dispatch: Callable[[Callable[[], None]], None] | None = None,
    ) -> None:
        self.bin_directory = bin_directory or str(Path(default_data_directory()) / "bin")
        self._process_runner = process_runner or DEFAULT_PROCESS_RUNNER
        self._dispatch_fn = dispatch or (lambda fn: fn())
        self._listeners: list[Callable[[], None]] = []

        self.is_busy: bool = False
        self.is_checking_updates: bool = False
        self.has_completed_initial_check: bool = False
        self.is_ready_to_prompt_install: bool = False
        self.last_error: str | None = None
        self.install_logs: list[str] = []

        has_yt_dlp = _is_executable_file(self.yt_dlp_path)
        has_ffmpeg = _is_executable_file(self.ffmpeg_path) and _is_executable_file(self.ffprobe_path)
        has_deno = _is_executable_file(self.deno_path)

        self._tools: dict[ManagedToolId, DependencyInfo] = {
            ManagedToolId.YT_DLP: DependencyInfo(
                ManagedToolId.YT_DLP,
                is_installed=has_yt_dlp,
                status_message="Checking version..." if has_yt_dlp else "Checking...",
            ),
            ManagedToolId.FFMPEG: DependencyInfo(
                ManagedToolId.FFMPEG,
                is_installed=has_ffmpeg,
                status_message="Checking version..." if has_ffmpeg else "Checking...",
            ),
            ManagedToolId.DENO: DependencyInfo(
                ManagedToolId.DENO,
                is_installed=has_deno,
                status_message="Checking version..." if has_deno else "Checking...",
            ),
        }

    @property
    def yt_dlp_path(self) -> str:
        return os.path.join(self.bin_directory, "yt-dlp")

    @property
    def ffmpeg_path(self) -> str:
        return os.path.join(self.bin_directory, "ffmpeg")

    @property
    def ffprobe_path(self) -> str:
        return os.path.join(self.bin_directory, "ffprobe")

    @property
    def deno_path(self) -> str:
        return os.path.join(self.bin_directory, "deno")

    @property
    def tool_list(self) -> list[DependencyInfo]:
        return [self._tools[t] for t in ALL_TOOLS]

    def info(self, tool_id: ManagedToolId) -> DependencyInfo:
        return self._tools[tool_id]

    @property
    def are_core_dependencies_ready(self) -> bool:
        return self.info(ManagedToolId.YT_DLP).is_installed and self.info(ManagedToolId.FFMPEG).is_installed

    @property
    def should_show_install_prompt(self) -> bool:
        return (
            self.has_completed_initial_check
            and self.is_ready_to_prompt_install
            and not self.are_core_dependencies_ready
        )

    @property
    def any_update_available(self) -> bool:
        return any(t.update_available for t in self._tools.values())

    @property
    def install_log_text(self) -> str:
        return "\n".join(self.install_logs)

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

    def _dispatch(self, action: Callable[[], None]) -> None:
        def _wrapped() -> None:
            action()
            self._notify()

        self._dispatch_fn(_wrapped)

    def wait_for_install_prompt_grace_period(
        self,
        delay_seconds: float = 1.5,
        cancel_event: threading.Event | None = None,
    ) -> None:
        if cancel_event is not None:
            if cancel_event.wait(timeout=max(0.0, delay_seconds)):
                return
        elif delay_seconds > 0:
            time.sleep(delay_seconds)

        self._dispatch(lambda: setattr(self, "is_ready_to_prompt_install", True))

    def start_startup_checks(self, grace_seconds: float = 1.5) -> None:
        threading.Thread(
            target=self.wait_for_install_prompt_grace_period,
            args=(grace_seconds,),
            daemon=True,
        ).start()
        threading.Thread(target=self.refresh_status, daemon=True).start()

    def refresh_status(self) -> None:
        try:
            Path(self.bin_directory).mkdir(parents=True, exist_ok=True)
        except OSError:
            pass

        # yt-dlp
        if _is_executable_file(self.yt_dlp_path):
            ver = self._read_version(self.yt_dlp_path, ["--version"])

            def _set_yt() -> None:
                entry = self.info(ManagedToolId.YT_DLP)
                entry.is_installed = True
                entry.installed_version = ver
                entry.status_message = f"Installed ({ver})" if ver else "Installed"
                if entry.latest_version and ver:
                    entry.update_available = _normalize_version(ver) != _normalize_version(entry.latest_version)

            self._dispatch(_set_yt)
        else:
            def _clear_yt() -> None:
                entry = self.info(ManagedToolId.YT_DLP)
                entry.is_installed = False
                entry.installed_version = None
                entry.update_available = False
                entry.status_message = "Not installed"

            self._dispatch(_clear_yt)

        # ffmpeg + ffprobe
        has_ffmpeg = _is_executable_file(self.ffmpeg_path)
        has_ffprobe = _is_executable_file(self.ffprobe_path)
        if has_ffmpeg and has_ffprobe:
            ver = self._read_ffmpeg_version()

            def _set_ff() -> None:
                entry = self.info(ManagedToolId.FFMPEG)
                entry.is_installed = True
                entry.installed_version = ver
                entry.status_message = f"Installed ({ver})" if ver else "Installed"

            self._dispatch(_set_ff)
        else:
            def _clear_ff() -> None:
                entry = self.info(ManagedToolId.FFMPEG)
                entry.is_installed = False
                entry.installed_version = None
                entry.update_available = False
                entry.status_message = "Missing ffprobe" if has_ffmpeg else "Not installed"

            self._dispatch(_clear_ff)

        # deno
        if _is_executable_file(self.deno_path):
            ver = self._read_deno_version()

            def _set_deno() -> None:
                entry = self.info(ManagedToolId.DENO)
                entry.is_installed = True
                entry.installed_version = ver
                entry.status_message = f"Installed ({ver})" if ver else "Installed"
                if entry.latest_version and ver:
                    entry.update_available = _normalize_version(ver) != _normalize_version(entry.latest_version)

            self._dispatch(_set_deno)
        else:
            def _clear_deno() -> None:
                entry = self.info(ManagedToolId.DENO)
                entry.is_installed = False
                entry.installed_version = None
                entry.update_available = False
                entry.status_message = "Not installed (recommended)"

            self._dispatch(_clear_deno)

        self._dispatch(lambda: setattr(self, "has_completed_initial_check", True))

    def check_latest_versions(self) -> None:
        self._dispatch(lambda: setattr(self, "is_checking_updates", True))
        try:
            yt_latest = self._fetch_latest_github_tag("yt-dlp/yt-dlp")
            if yt_latest:
                def _apply_yt() -> None:
                    entry = self.info(ManagedToolId.YT_DLP)
                    entry.latest_version = yt_latest
                    if entry.installed_version:
                        entry.update_available = _normalize_version(entry.installed_version) != _normalize_version(yt_latest)

                self._dispatch(_apply_yt)

            deno_latest = self._fetch_latest_github_tag("denoland/deno")
            if deno_latest:
                def _apply_deno() -> None:
                    entry = self.info(ManagedToolId.DENO)
                    entry.latest_version = deno_latest
                    if entry.installed_version:
                        entry.update_available = _normalize_version(entry.installed_version) != _normalize_version(deno_latest)

                self._dispatch(_apply_deno)
        finally:
            self._dispatch(lambda: setattr(self, "is_checking_updates", False))

    def install_or_update_all(self) -> None:
        if self.is_busy:
            return

        def _start() -> None:
            self.is_busy = True
            self.last_error = None
            self._append_log("Starting full dependency install/update...")

        self._dispatch(_start)
        try:
            self._perform_install_yt_dlp()
            self._perform_install_ffmpeg()
            self._perform_install_deno()
            self.refresh_status()
            self.check_latest_versions()
            self._dispatch(lambda: self._append_log("All dependency tasks finished."))
        finally:
            self._dispatch(lambda: setattr(self, "is_busy", False))

    def install_or_update(self, tool_id: ManagedToolId) -> None:
        if self.is_busy:
            return

        def _start() -> None:
            self.is_busy = True
            self.last_error = None

        self._dispatch(_start)
        try:
            if tool_id is ManagedToolId.YT_DLP:
                self._perform_install_yt_dlp()
            elif tool_id is ManagedToolId.FFMPEG:
                self._perform_install_ffmpeg()
            elif tool_id is ManagedToolId.DENO:
                self._perform_install_deno()
            self.refresh_status()
            self.check_latest_versions()
        finally:
            self._dispatch(lambda: setattr(self, "is_busy", False))

    def install_or_update_all_async(self) -> None:
        threading.Thread(target=self.install_or_update_all, daemon=True).start()

    def install_or_update_async(self, tool_id: ManagedToolId) -> None:
        threading.Thread(target=self.install_or_update, args=(tool_id,), daemon=True).start()

    def check_latest_versions_async(self) -> None:
        threading.Thread(target=self.check_latest_versions, daemon=True).start()

    def clear_logs(self) -> None:
        self._dispatch(lambda: self.install_logs.clear())

    # MARK: - Individual Installers

    def _perform_install_yt_dlp(self) -> None:
        self._set_tool_working(ManagedToolId.YT_DLP, 0.0, "Downloading yt-dlp...")
        url = _yt_dlp_download_url()
        self._dispatch(lambda: self._append_log(f"Downloading yt-dlp from {url}..."))
        downloaded: str | None = None
        try:
            Path(self.bin_directory).mkdir(parents=True, exist_ok=True)
            downloaded = self._download_file(url, ManagedToolId.YT_DLP, scale=0.9, offset=0.0)
            self._set_tool_working(ManagedToolId.YT_DLP, 0.94, "Installing yt-dlp...")
            self._install_binary(downloaded, self.yt_dlp_path)
            self._dispatch(lambda: self._append_log(f"Installed yt-dlp to {self.yt_dlp_path}"))
            self._finish_tool_working(ManagedToolId.YT_DLP, "Installed")
        except Exception as exc:
            msg = f"yt-dlp install failed: {exc}"
            self._dispatch(lambda: self._record_error(msg))
            self._finish_tool_working(ManagedToolId.YT_DLP, "Install failed")
        finally:
            self._try_delete(downloaded)

    def _perform_install_ffmpeg(self) -> None:
        self._set_tool_working(ManagedToolId.FFMPEG, 0.0, "Downloading static ffmpeg + ffprobe...")
        url = _ffmpeg_archive_download_url()
        self._dispatch(lambda: self._append_log(f"Downloading static Linux ffmpeg & ffprobe from {url}..."))
        archive_path: str | None = None
        try:
            Path(self.bin_directory).mkdir(parents=True, exist_ok=True)
            archive_path = self._download_file(url, ManagedToolId.FFMPEG, scale=0.80, offset=0.0)
            self._set_tool_working(ManagedToolId.FFMPEG, 0.86, "Extracting ffmpeg & ffprobe...")
            self._extract_binaries_from_tar_xz(
                archive_path,
                {"ffmpeg": self.ffmpeg_path, "ffprobe": self.ffprobe_path},
            )
            self._dispatch(
                lambda: (
                    self._append_log(f"Installed ffmpeg to {self.ffmpeg_path}"),
                    self._append_log(f"Installed ffprobe to {self.ffprobe_path}"),
                )
            )
            self._finish_tool_working(ManagedToolId.FFMPEG, "Installed")
        except Exception as exc:
            msg = f"ffmpeg install failed: {exc}"
            self._dispatch(lambda: self._record_error(msg))
            self._finish_tool_working(ManagedToolId.FFMPEG, "Install failed")
        finally:
            self._try_delete(archive_path)

    def _perform_install_deno(self) -> None:
        self._set_tool_working(ManagedToolId.DENO, 0.0, "Downloading deno runtime...")
        url = _deno_zip_download_url()
        self._dispatch(lambda: self._append_log(f"Downloading deno from {url}..."))
        zip_path: str | None = None
        try:
            Path(self.bin_directory).mkdir(parents=True, exist_ok=True)
            zip_path = self._download_file(url, ManagedToolId.DENO, scale=0.85, offset=0.0)
            self._set_tool_working(ManagedToolId.DENO, 0.90, "Extracting deno...")
            self._extract_binaries_from_zip(zip_path, {"deno": self.deno_path})
            self._dispatch(lambda: self._append_log(f"Installed deno to {self.deno_path}"))
            self._finish_tool_working(ManagedToolId.DENO, "Installed")
        except Exception as exc:
            msg = f"deno install failed: {exc}"
            self._dispatch(lambda: self._record_error(msg))
            self._finish_tool_working(ManagedToolId.DENO, "Install failed")
        finally:
            self._try_delete(zip_path)

    # MARK: - Helpers

    def _download_file(self, url: str, tool_id: ManagedToolId, scale: float, offset: float) -> str:
        req = urllib.request.Request(url, headers={"User-Agent": "MYT-DLP-Linux/1.0"})
        fd, temp_path = tempfile.mkstemp(prefix="mytdlp-dl-", suffix=".tmp")
        os.close(fd)

        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                content_length = resp.headers.get("Content-Length")
                total_bytes = int(content_length) if content_length and content_length.isdigit() else -1
                total_read = 0
                last_reported = 0.0

                with open(temp_path, "wb") as out_f:
                    while True:
                        chunk = resp.read(65536)
                        if not chunk:
                            break
                        out_f.write(chunk)
                        total_read += len(chunk)
                        if total_bytes > 0:
                            ratio = max(0.0, min(1.0, total_read / total_bytes))
                            progress = min(offset + ratio * scale, 0.98)
                            if progress - last_reported >= 0.01 or ratio >= 0.999:
                                last_reported = progress
                                p_val = progress

                                def _upd() -> None:
                                    entry = self.info(tool_id)
                                    if entry.is_working:
                                        entry.progress = p_val

                                self._dispatch(_upd)
            return temp_path
        except Exception:
            self._try_delete(temp_path)
            raise

    @staticmethod
    def _extract_binaries_from_tar_xz(archive_path: str, targets: dict[str, str]) -> None:
        remaining = set(targets.keys())
        with tarfile.open(archive_path, mode="r:xz") as tf:
            for member in tf.getmembers():
                if not member.isfile():
                    continue
                base = os.path.basename(member.name)
                if base in remaining:
                    src = tf.extractfile(member)
                    if src is None:
                        continue
                    fd, tmp = tempfile.mkstemp(prefix=f"mytdlp-ext-{base}-")
                    os.close(fd)
                    try:
                        with open(tmp, "wb") as out_f:
                            shutil.copyfileobj(src, out_f)
                        DependencyManager._install_binary(tmp, targets[base])
                        remaining.remove(base)
                    finally:
                        DependencyManager._try_delete(tmp)
        if remaining:
            raise FileNotFoundError(f"Extracted archive did not contain: {', '.join(sorted(remaining))}")

    @staticmethod
    def _extract_binaries_from_zip(zip_path: str, targets: dict[str, str]) -> None:
        remaining = set(targets.keys())
        with zipfile.ZipFile(zip_path, "r") as zf:
            for info in zf.infolist():
                if info.is_dir():
                    continue
                base = os.path.basename(info.filename)
                if base in remaining:
                    fd, tmp = tempfile.mkstemp(prefix=f"mytdlp-ext-{base}-")
                    os.close(fd)
                    try:
                        with zf.open(info, "r") as src, open(tmp, "wb") as out_f:
                            shutil.copyfileobj(src, out_f)
                        DependencyManager._install_binary(tmp, targets[base])
                        remaining.remove(base)
                    finally:
                        DependencyManager._try_delete(tmp)
        if remaining:
            raise FileNotFoundError(f"Extracted archive did not contain: {', '.join(sorted(remaining))}")

    @staticmethod
    def _install_binary(source_path: str, destination_path: str) -> None:
        Path(destination_path).parent.mkdir(parents=True, exist_ok=True)
        shutil.move(source_path, destination_path)
        os.chmod(
            destination_path,
            stat.S_IRWXU | stat.S_IRGRP | stat.S_IXGRP | stat.S_IROTH | stat.S_IXOTH,
        )

    @staticmethod
    def _try_delete(path: str | None) -> None:
        if path and os.path.exists(path):
            try:
                os.remove(path)
            except OSError:
                pass

    def _read_version(self, executable_path: str, arguments: list[str]) -> str | None:
        try:
            res = self._process_runner.run_capturing_output(executable_path, arguments, self.bin_directory)
            if res.exit_code != 0:
                return None
            for line in res.stdout.splitlines():
                stripped = line.strip()
                if stripped:
                    return stripped
            return None
        except Exception:
            return None

    def _read_ffmpeg_version(self) -> str | None:
        line = self._read_version(self.ffmpeg_path, ["-version"])
        if not line:
            return None
        parts = line.split()
        if len(parts) >= 3 and parts[0] == "ffmpeg" and parts[1] == "version":
            return parts[2]
        return line

    def _read_deno_version(self) -> str | None:
        line = self._read_version(self.deno_path, ["--version"])
        if not line:
            return None
        parts = line.split()
        if len(parts) >= 2 and parts[0] == "deno":
            return parts[1]
        return line

    @staticmethod
    def _fetch_latest_github_tag(repo: str) -> str | None:
        try:
            req = urllib.request.Request(
                f"https://api.github.com/repos/{repo}/releases/latest",
                headers={
                    "Accept": "application/vnd.github+json",
                    "User-Agent": "MYT-DLP-Linux/1.0",
                },
            )
            with urllib.request.urlopen(req, timeout=15) as resp:
                if resp.status != 200:
                    return None
                data = json.loads(resp.read().decode("utf-8"))
                tag = data.get("tag_name")
                return str(tag) if isinstance(tag, str) and tag else None
        except Exception:
            return None

    def _set_tool_working(self, tool_id: ManagedToolId, progress: float, message: str) -> None:
        def _upd() -> None:
            entry = self.info(tool_id)
            entry.is_working = True
            entry.progress = max(0.0, min(1.0, progress))
            entry.status_message = message

        self._dispatch(_upd)

    def _finish_tool_working(self, tool_id: ManagedToolId, message: str) -> None:
        def _upd() -> None:
            entry = self.info(tool_id)
            entry.is_working = False
            entry.progress = 1.0
            entry.status_message = message

        self._dispatch(_upd)

    def _record_error(self, message: str) -> None:
        self.last_error = message
        self._append_log(f"ERROR: {message}")

    def _append_log(self, message: str) -> None:
        stamp = datetime.now().strftime("%H:%M:%S")
        self.install_logs.append(f"[{stamp}] {message}")
        if len(self.install_logs) > 120:
            del self.install_logs[:-120]

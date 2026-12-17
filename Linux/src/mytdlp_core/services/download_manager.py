"""Playlist inspection, batch expansion, and concurrent download queue coordinator."""

from __future__ import annotations

import os
import threading
from pathlib import Path
from typing import Callable, Sequence

from ..models.app_settings import SettingsStore, expand_path
from ..models.batch_models import BatchBuilder, BatchEnqueueSummary, BatchEntry, BatchParseResult
from ..models.download_task import DownloadItem, DownloadStatusKind
from ..models.media_format import AudioBitrate, OutputFormat, VideoResolution
from ..models.playlist_models import DetectedCollection, PlaylistJSONParser
from ..models.url_classification import SourceKind, URLInspector
from .command_builder import CommandBuilder
from .dependency_manager import DependencyManager
from .process_runner import (
    DEFAULT_PROCESS_RUNNER,
    ProcessCancelledError,
    ProcessRunnerProtocol,
)
from .progress_parser import ProgressEventKind, ProgressParser


class DownloadManager:
    def __init__(
        self,
        settings_store: SettingsStore,
        dependency_manager: DependencyManager,
        process_runner: ProcessRunnerProtocol | None = None,
        dispatch: Callable[[Callable[[], None]], None] | None = None,
    ) -> None:
        self._settings_store = settings_store
        self._dependency_manager = dependency_manager
        self._process_runner = process_runner or DEFAULT_PROCESS_RUNNER
        self._dispatch_fn = dispatch or (lambda fn: fn())

        self._listeners: list[Callable[[], None]] = []
        self._running_cancels: dict[str, threading.Event] = {}
        self._inspection_cancel: threading.Event | None = None
        self._batch_expansion_cancel: threading.Event | None = None

        self.items: list[DownloadItem] = []
        self.batch_entries: list[BatchEntry] = []

        self.detected_collection: DetectedCollection | None = None
        self.is_inspecting: bool = False
        self.inspection_error: str | None = None

        # Persistent batch draft state
        self.batch_folder_name: str = ""
        self.batch_custom_parent_path: str | None = None
        self.is_expanding_batch: bool = False
        self.batch_expansion_progress_text: str = ""
        self.batch_error: str | None = None

        self._settings_store.subscribe(self._on_settings_changed)

    def _on_settings_changed(self) -> None:
        def _upd() -> None:
            self._pump_queue()

        self._dispatch(_upd)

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

    # MARK: - Derived Queue & Batch Properties

    @property
    def active_count(self) -> int:
        return sum(1 for i in self.items if i.status.is_active)

    @property
    def queued_count(self) -> int:
        return sum(1 for i in self.items if i.status is DownloadStatusKind.QUEUED)

    @property
    def completed_count(self) -> int:
        return sum(1 for i in self.items if i.status is DownloadStatusKind.COMPLETED)

    @property
    def failed_count(self) -> int:
        return sum(1 for i in self.items if i.status is DownloadStatusKind.FAILED)

    @property
    def has_finished_items(self) -> bool:
        return any(
            i.status in (DownloadStatusKind.COMPLETED, DownloadStatusKind.CANCELLED)
            for i in self.items
        )

    @property
    def first_active_or_queued_item(self) -> DownloadItem | None:
        for item in self.items:
            if item.status.is_active or item.status is DownloadStatusKind.QUEUED:
                return item
        return None

    @property
    def batch_parent_directory_path(self) -> str:
        custom = (self.batch_custom_parent_path or "").strip()
        if custom:
            return expand_path(custom)
        return self._settings_store.settings.resolved_download_directory

    @property
    def sanitized_batch_folder_name(self) -> str | None:
        return BatchBuilder.sanitize_batch_folder_name(self.batch_folder_name)

    @property
    def resolved_batch_destination_path(self) -> str | None:
        return BatchBuilder.resolve_destination_folder(
            self.batch_parent_directory_path, self.batch_folder_name
        )

    # MARK: - Playlist / Batch Inspection

    def inspect(self, raw_input: str, single_video_only: bool) -> None:
        self.cancel_inspection()
        self.inspection_error = None
        self.detected_collection = None

        analysis = URLInspector.analyze(raw_input)
        if not analysis.has_valid_url:
            self.inspection_error = "Enter a valid YouTube, YouTube Music, or video URL."
            self._notify()
            return

        if not self._dependency_manager.are_core_dependencies_ready:
            self.inspection_error = "Install yt-dlp and ffmpeg in Settings before inspecting playlists."
            self._notify()
            return

        target_urls: list[str] = []
        for item in analysis.items:
            normalized = URLInspector.normalize_for_yt_dlp(item.url_string)
            if single_video_only and item.is_video_in_playlist:
                target_urls.append(URLInspector.strip_playlist_parameter(normalized))
            else:
                target_urls.append(normalized)

        pass_no_playlist = (
            single_video_only
            and not any(i.is_pure_playlist for i in analysis.items)
            and not (analysis.is_video_in_playlist and not single_video_only)
        )

        deno_path = self._dependency_manager.deno_path if os.path.isfile(self._dependency_manager.deno_path) else None
        args = CommandBuilder.inspection_arguments(
            urls=target_urls,
            no_playlist=pass_no_playlist,
            cookie_browser=self._settings_store.settings.cookie_browser,
            bin_directory=self._dependency_manager.bin_directory,
            deno_path=deno_path,
            cookies_file_path=self._settings_store.settings.cookies_file_path,
        )

        cancel_event = threading.Event()
        self._inspection_cancel = cancel_event
        self.is_inspecting = True
        self._notify()

        yt_dlp_path = self._dependency_manager.yt_dlp_path
        bin_dir = self._dependency_manager.bin_directory
        fallback_title = f"Batch ({len(target_urls)} URLs)" if analysis.is_batch else "Playlist"
        fallback_source = analysis.primary_source_kind

        def _worker() -> None:
            try:
                result = self._process_runner.run_capturing_output(
                    yt_dlp_path, args, bin_dir, cancel_event
                )
                if cancel_event.is_set():
                    return
                collection = PlaylistJSONParser.parse(
                    result.stdout.splitlines(), fallback_source, fallback_title
                )

                def _finish() -> None:
                    if cancel_event.is_set():
                        return
                    self.is_inspecting = False
                    if not collection.items:
                        err_lines = [l.strip() for l in result.stderr.splitlines() if l.strip()]
                        self.inspection_error = (
                            err_lines[-1] if err_lines else "No videos or tracks were found at that URL."
                        )
                    else:
                        self.detected_collection = collection

                self._dispatch(_finish)
            except ProcessCancelledError:
                pass
            except Exception as exc:
                msg = str(exc)

                def _fail() -> None:
                    if cancel_event.is_set():
                        return
                    self.is_inspecting = False
                    self.inspection_error = msg

                self._dispatch(_fail)

        threading.Thread(target=_worker, daemon=True).start()

    def cancel_inspection(self) -> None:
        if self._inspection_cancel is not None:
            self._inspection_cancel.set()
            self._inspection_cancel = None
        self.is_inspecting = False

    def clear_detected_collection(self) -> None:
        self.cancel_inspection()
        self.detected_collection = None
        self.inspection_error = None
        self._notify()

    def toggle_selection(self, item_id: str) -> None:
        if not self.detected_collection:
            return
        for item in self.detected_collection.items:
            if item.id == item_id:
                item.is_selected = not item.is_selected
                self._notify()
                return

    def set_all_selected(self, selected: bool, matching_ids: set[str] | None = None) -> None:
        if not self.detected_collection:
            return
        for item in self.detected_collection.items:
            if matching_ids is not None and item.id not in matching_ids:
                continue
            item.is_selected = selected
        self._notify()

    def invert_selection(self, matching_ids: set[str] | None = None) -> None:
        if not self.detected_collection:
            return
        for item in self.detected_collection.items:
            if matching_ids is not None and item.id not in matching_ids:
                continue
            item.is_selected = not item.is_selected
        self._notify()

    # MARK: - Enqueue Downloads

    def enqueue_single(
        self,
        url: str,
        source_kind: SourceKind,
        fmt: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate,
    ) -> DownloadItem:
        normalized_url = URLInspector.normalize_for_yt_dlp(url)
        dest = self._settings_store.settings.resolved_download_directory
        try:
            Path(dest).mkdir(parents=True, exist_ok=True)
        except OSError:
            pass

        item = DownloadItem(
            url=normalized_url,
            title=normalized_url,
            source_kind=source_kind,
            format=fmt,
            resolution=resolution,
            bitrate=bitrate,
            destination_folder=dest,
        )
        self.items.insert(0, item)
        self._pump_queue()
        self._notify()
        return item

    def enqueue_selected_from_collection(
        self,
        fmt: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate,
    ) -> int:
        collection = self.detected_collection
        if collection is None:
            return 0
        selected = [i for i in collection.items if i.is_selected]
        if not selected:
            return 0

        dest = self._settings_store.settings.resolved_download_directory
        if self._settings_store.settings.create_playlist_subfolder and collection.is_playlist:
            safe_name = CommandBuilder.sanitize_folder_name(collection.title)
            dest = os.path.join(dest, safe_name)
        try:
            Path(dest).mkdir(parents=True, exist_ok=True)
        except OSError:
            pass

        new_items = [
            DownloadItem(
                url=video.webpage_url,
                title=video.title,
                source_kind=video.source_kind,
                format=fmt,
                resolution=resolution,
                bitrate=bitrate,
                destination_folder=dest,
                thumbnail_url=video.thumbnail_url,
            )
            for video in selected
        ]

        for item in reversed(new_items):
            self.items.insert(0, item)

        self._pump_queue()
        self._notify()
        return len(new_items)

    # MARK: - Batch Download Workspace

    def add_batch_urls(self, raw_text: str) -> BatchParseResult:
        existing = [e.url for e in self.batch_entries]
        result = BatchBuilder.parse_entries(raw_text, self._settings_store.settings, existing)
        if result.entries:
            self.batch_entries.extend(result.entries)
            self.batch_error = None
            self._notify()
        return result

    def remove_batch_entry(self, entry_id: str) -> None:
        self.batch_entries = [e for e in self.batch_entries if e.id != entry_id]
        self._notify()

    def clear_batch_entries(self) -> None:
        self.cancel_batch_expansion()
        self.batch_entries.clear()
        self.batch_error = None
        self._notify()

    def reset_batch_formats_to_defaults(self) -> None:
        current = self._settings_store.settings
        for entry in self.batch_entries:
            entry.reset_to_default(current)
        self._notify()

    def cancel_batch_expansion(self) -> None:
        if self._batch_expansion_cancel is not None:
            self._batch_expansion_cancel.set()
            self._batch_expansion_cancel = None
        self.is_expanding_batch = False
        self.batch_expansion_progress_text = ""

    def start_batch_download_async(
        self, on_complete: Callable[[BatchEnqueueSummary | None], None] | None = None
    ) -> None:
        entries_snapshot = list(self.batch_entries)
        folder_snapshot = self.batch_folder_name
        parent_snapshot = self.batch_parent_directory_path

        def _worker() -> None:
            summary = self.enqueue_batch(entries_snapshot, folder_snapshot, parent_snapshot)

            def _apply_result() -> None:
                if summary is not None:
                    if not summary.failed_expansion_urls:
                        if summary.queued_count > 0:
                            self.batch_entries.clear()
                            self.batch_folder_name = ""
                    else:
                        failed_set = set(summary.failed_expansion_urls)
                        self.batch_entries = [e for e in self.batch_entries if e.url in failed_set]
                if on_complete is not None:
                    on_complete(summary)

            self._dispatch(_apply_result)

        threading.Thread(target=_worker, daemon=True).start()

    def enqueue_batch(
        self,
        entries: Sequence[BatchEntry],
        folder_name: str,
        parent_directory: str | None = None,
    ) -> BatchEnqueueSummary | None:
        self.cancel_batch_expansion()
        self._dispatch(lambda: setattr(self, "batch_error", None))

        sanitized_name = BatchBuilder.sanitize_batch_folder_name(folder_name)
        if sanitized_name is None:
            self._dispatch(
                lambda: setattr(
                    self, "batch_error", "Enter a valid folder name before starting the batch download."
                )
            )
            return None

        if not entries:
            self._dispatch(
                lambda: setattr(
                    self, "batch_error", "Add at least one YouTube or YouTube Music link to the batch."
                )
            )
            return None

        if not self._dependency_manager.are_core_dependencies_ready:
            self._dispatch(
                lambda: setattr(
                    self, "batch_error", "Install yt-dlp and ffmpeg in Settings before starting batch downloads."
                )
            )
            return None

        base_dir = parent_directory or self._settings_store.settings.resolved_download_directory
        dest = os.path.join(base_dir, sanitized_name)
        try:
            Path(dest).mkdir(parents=True, exist_ok=True)
        except OSError as exc:
            msg = f'Could not create folder "{sanitized_name}": {exc}'
            self._dispatch(lambda: setattr(self, "batch_error", msg))
            return None

        has_playlists = any(e.should_expand_as_playlist for e in entries)
        if not has_playlists:
            new_items = [
                DownloadItem(
                    url=entry.effective_url,
                    title=entry.effective_url,
                    source_kind=entry.source_kind,
                    format=entry.format,
                    resolution=entry.resolution,
                    bitrate=entry.bitrate,
                    destination_folder=dest,
                    batch_folder_name=sanitized_name,
                )
                for entry in entries
            ]

            def _insert_all() -> None:
                for item in reversed(new_items):
                    self.items.insert(0, item)
                self._pump_queue()

            self._dispatch(_insert_all)
            return BatchEnqueueSummary(
                queued_count=len(new_items),
                failed_expansion_urls=[],
                destination_folder=dest,
                folder_name=sanitized_name,
            )

        cancel_event = threading.Event()
        self._batch_expansion_cancel = cancel_event
        self._dispatch(lambda: setattr(self, "is_expanding_batch", True))

        try:
            yt_dlp_path = self._dependency_manager.yt_dlp_path
            bin_dir = self._dependency_manager.bin_directory
            cookie_browser = self._settings_store.settings.cookie_browser
            cookies_file = self._settings_store.settings.cookies_file_path
            deno_path = self._dependency_manager.deno_path if os.path.isfile(self._dependency_manager.deno_path) else None

            total_playlists = sum(1 for e in entries if e.should_expand_as_playlist)
            expanded_playlists = 0
            total_queued = 0
            failed_urls: list[str] = []
            last_failure_message: str | None = None

            for entry in entries:
                if cancel_event.is_set():
                    break

                if not entry.should_expand_as_playlist:
                    single_item = DownloadItem(
                        url=entry.effective_url,
                        title=entry.effective_url,
                        source_kind=entry.source_kind,
                        format=entry.format,
                        resolution=entry.resolution,
                        bitrate=entry.bitrate,
                        destination_folder=dest,
                        batch_folder_name=sanitized_name,
                    )
                    total_queued += 1

                    def _add_single(si: DownloadItem = single_item) -> None:
                        self.items.insert(0, si)
                        self._pump_queue()

                    self._dispatch(_add_single)
                    continue

                expanded_playlists += 1
                idx_now = expanded_playlists
                self._dispatch(
                    lambda i=idx_now: setattr(
                        self,
                        "batch_expansion_progress_text",
                        f"Expanding playlist {i} of {total_playlists}...",
                    )
                )

                args = CommandBuilder.inspection_arguments(
                    urls=[entry.effective_url],
                    no_playlist=False,
                    cookie_browser=cookie_browser,
                    bin_directory=bin_dir,
                    deno_path=deno_path,
                    cookies_file_path=cookies_file,
                )

                try:
                    result = self._process_runner.run_capturing_output(
                        yt_dlp_path, args, bin_dir, cancel_event
                    )
                    if cancel_event.is_set():
                        break

                    collection = PlaylistJSONParser.parse(
                        result.stdout.splitlines(), entry.source_kind, sanitized_name
                    )
                    if not collection.items:
                        failed_urls.append(entry.url)
                        err_lines = [l.strip() for l in result.stderr.splitlines() if l.strip()]
                        last_failure_message = err_lines[-1] if err_lines else "No tracks found in playlist URL."
                    else:
                        expanded_items = [
                            DownloadItem(
                                url=video.webpage_url,
                                title=video.title,
                                source_kind=video.source_kind,
                                format=entry.format,
                                resolution=entry.resolution,
                                bitrate=entry.bitrate,
                                destination_folder=dest,
                                batch_folder_name=sanitized_name,
                                thumbnail_url=video.thumbnail_url,
                            )
                            for video in collection.items
                        ]
                        total_queued += len(expanded_items)

                        def _add_expanded(batch: list[DownloadItem] = expanded_items) -> None:
                            for it in reversed(batch):
                                self.items.insert(0, it)
                            self._pump_queue()

                        self._dispatch(_add_expanded)
                except ProcessCancelledError:
                    break
                except Exception as exc:
                    failed_urls.append(entry.url)
                    last_failure_message = str(exc)

            if failed_urls:
                prefix = (
                    "1 playlist link could not be expanded"
                    if len(failed_urls) == 1
                    else f"{len(failed_urls)} playlist links could not be expanded"
                )
                err_text = f"{prefix}: {last_failure_message}" if last_failure_message else f"{prefix}."
                self._dispatch(lambda: setattr(self, "batch_error", err_text))

            return BatchEnqueueSummary(
                queued_count=total_queued,
                failed_expansion_urls=failed_urls,
                destination_folder=dest,
                folder_name=sanitized_name,
            )
        finally:
            def _cleanup() -> None:
                self.is_expanding_batch = False
                self.batch_expansion_progress_text = ""
                if self._batch_expansion_cancel is cancel_event:
                    self._batch_expansion_cancel = None

            self._dispatch(_cleanup)

    # MARK: - Queue Controls

    def cancel(self, item_id: str) -> None:
        ev = self._running_cancels.pop(item_id, None)
        if ev is not None:
            ev.set()

        item = self._find_item(item_id)
        if item is not None and not item.status.is_terminal:
            item.status = DownloadStatusKind.CANCELLED
            item.speed_text = ""
            item.eta_text = ""

        self._pump_queue()
        self._notify()

    def cancel_all(self) -> None:
        for ev in list(self._running_cancels.values()):
            ev.set()
        self._running_cancels.clear()

        for item in self.items:
            if not item.status.is_terminal:
                item.status = DownloadStatusKind.CANCELLED
                item.speed_text = ""
                item.eta_text = ""

        self._notify()

    def retry(self, item_id: str) -> None:
        item = self._find_item(item_id)
        if item is None:
            return

        ev = self._running_cancels.pop(item_id, None)
        if ev is not None:
            ev.set()

        item.status = DownloadStatusKind.QUEUED
        item.failure_reason = None
        item.progress = 0.0
        item.speed_text = ""
        item.eta_text = ""
        item.output_file_path = None
        item.append_log("--- Retrying download ---")

        self._pump_queue()
        self._notify()

    def remove(self, item_id: str) -> None:
        ev = self._running_cancels.pop(item_id, None)
        if ev is not None:
            ev.set()

        self.items = [i for i in self.items if i.id != item_id]
        self._pump_queue()
        self._notify()

    def clear_completed(self) -> None:
        self.items = [
            i
            for i in self.items
            if i.status not in (DownloadStatusKind.COMPLETED, DownloadStatusKind.CANCELLED)
        ]
        self._notify()

    # MARK: - Scheduler

    def _find_item(self, item_id: str) -> DownloadItem | None:
        for item in self.items:
            if item.id == item_id:
                return item
        return None

    def _pump_queue(self) -> None:
        max_concurrent = self._settings_store.settings.max_concurrent_downloads
        active = len(self._running_cancels)
        if active >= max_concurrent:
            return

        for item in reversed(self.items):
            if active >= max_concurrent:
                break
            if item.status is DownloadStatusKind.QUEUED:
                self._start_task(item)
                active += 1

    def _start_task(self, item: DownloadItem) -> None:
        if not self._dependency_manager.are_core_dependencies_ready:
            item.status = DownloadStatusKind.FAILED
            item.failure_reason = "yt-dlp or ffmpeg is not installed. Open Settings to install."
            return

        item.status = DownloadStatusKind.FETCHING_INFO
        item.failure_reason = None
        item.progress = 0.0

        settings = self._settings_store.settings.clone()
        deno_path = self._dependency_manager.deno_path if os.path.isfile(self._dependency_manager.deno_path) else None

        args = CommandBuilder.download_arguments(
            url=item.url,
            fmt=item.format,
            resolution=item.resolution,
            bitrate=item.bitrate,
            destination_folder=item.destination_folder,
            embed_metadata=settings.embed_metadata,
            embed_thumbnail=settings.embed_thumbnail,
            cookie_browser=settings.cookie_browser,
            bin_directory=self._dependency_manager.bin_directory,
            deno_path=deno_path,
            cookies_file_path=settings.cookies_file_path,
        )

        cancel_event = threading.Event()
        self._running_cancels[item.id] = cancel_event

        yt_dlp_path = self._dependency_manager.yt_dlp_path
        bin_dir = self._dependency_manager.bin_directory

        def _worker() -> None:
            last_error: str | None = None

            def _on_line(line: str) -> None:
                nonlocal last_error
                event = ProgressParser.parse(line)

                def _apply_event() -> None:
                    nonlocal last_error
                    if item.status is DownloadStatusKind.CANCELLED:
                        return
                    if event.kind is ProgressEventKind.PROGRESS:
                        item.status = DownloadStatusKind.DOWNLOADING
                        item.set_progress(event.progress)
                        if event.speed:
                            item.speed_text = event.speed
                        if event.eta:
                            item.eta_text = event.eta
                        if event.size:
                            item.total_size_text = event.size
                    elif event.kind is ProgressEventKind.CONVERTING:
                        item.status = DownloadStatusKind.CONVERTING
                        item.speed_text = ""
                        item.eta_text = ""
                        item.append_log(event.text)
                    elif event.kind is ProgressEventKind.OUTPUT_FILE:
                        item.output_file_path = event.text
                        item.append_log(f"Saved: {event.text}")
                    elif event.kind is ProgressEventKind.TITLE:
                        if item.title == item.url or not item.title:
                            item.title = event.text
                    elif event.kind is ProgressEventKind.ERROR:
                        last_error = event.text
                        item.append_log(f"ERROR: {event.text}")
                    elif event.kind is ProgressEventKind.LOG and event.text:
                        item.append_log(event.text)

                self._dispatch(_apply_event)

            try:
                exit_code = self._process_runner.run_streaming(
                    yt_dlp_path, args, bin_dir, _on_line, cancel_event
                )

                def _finish() -> None:
                    self._running_cancels.pop(item.id, None)
                    if item.status is DownloadStatusKind.CANCELLED:
                        self._pump_queue()
                        return
                    if exit_code == 0:
                        item.status = DownloadStatusKind.COMPLETED
                        item.set_progress(1.0)
                        item.speed_text = ""
                        item.eta_text = ""
                    else:
                        item.status = DownloadStatusKind.FAILED
                        item.failure_reason = last_error or f"yt-dlp exited with code {exit_code}."
                        item.speed_text = ""
                        item.eta_text = ""
                    self._pump_queue()

                self._dispatch(_finish)
            except ProcessCancelledError:
                def _cancelled() -> None:
                    self._running_cancels.pop(item.id, None)
                    if not item.status.is_terminal:
                        item.status = DownloadStatusKind.CANCELLED
                        item.speed_text = ""
                        item.eta_text = ""
                    self._pump_queue()

                self._dispatch(_cancelled)
            except Exception as exc:
                msg = str(exc)

                def _errored() -> None:
                    self._running_cancels.pop(item.id, None)
                    if not item.status.is_terminal:
                        item.status = DownloadStatusKind.FAILED
                        item.failure_reason = msg
                        item.speed_text = ""
                        item.eta_text = ""
                        item.append_log(f"ERROR: {msg}")
                    self._pump_queue()

                self._dispatch(_errored)

        threading.Thread(target=_worker, daemon=True).start()

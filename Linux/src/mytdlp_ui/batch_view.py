"""Batch Workspace view: folder naming, quick-add links, per-link format/quality pickers."""

from __future__ import annotations

from typing import Callable

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gtk  # noqa: E402

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.models.batch_models import BatchEntry
from mytdlp_core.models.media_format import (
    ALL_BITRATES,
    ALL_FORMATS,
    ALL_RESOLUTIONS,
    AudioBitrate,
    OutputFormat,
    VideoResolution,
)
from mytdlp_core.models.url_classification import SourceKind
from mytdlp_core.services.dependency_manager import DependencyManager
from mytdlp_core.services.download_manager import DownloadManager

from .file_manager import choose_folder
from .theme import make_badge, make_neo_button, make_neo_card


class BatchWorkspaceView(Gtk.ScrolledWindow):
    def __init__(
        self,
        window: Gtk.Window,
        settings_store: SettingsStore,
        dependency_manager: DependencyManager,
        download_manager: DownloadManager,
        on_open_settings: Callable[[], None],
        on_open_queue: Callable[[], None],
    ) -> None:
        super().__init__()
        self.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.set_vexpand(True)

        self._window = window
        self._settings_store = settings_store
        self._dependency_manager = dependency_manager
        self._download_manager = download_manager
        self._on_open_settings = on_open_settings
        self._on_open_queue = on_open_queue

        container = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        container.set_margin_top(16)
        container.set_margin_bottom(20)
        container.set_margin_start(18)
        container.set_margin_end(18)
        self.set_child(container)

        # 1. Missing dependency banner
        self._dep_banner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self._dep_banner.add_css_class("neo-banner-warn")
        dep_lbl = Gtk.Label(
            label="yt-dlp and ffmpeg are required before starting batch downloads."
        )
        dep_lbl.set_hexpand(True)
        dep_lbl.set_xalign(0)
        dep_lbl.add_css_class("neo-section-title")
        self._dep_banner.append(dep_lbl)
        self._dep_banner.append(
            make_neo_button("OPEN SETTINGS", "", lambda _b: self._on_open_settings())
        )
        self._dep_banner.set_visible(False)
        container.append(self._dep_banner)

        # 2. Destination Folder Card
        folder_card = make_neo_card(spacing=8)
        folder_title = Gtk.Label(label="BATCH DESTINATION FOLDER")
        folder_title.add_css_class("neo-section-title")
        folder_title.set_xalign(0)
        folder_card.append(folder_title)

        folder_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._folder_entry = Gtk.Entry()
        self._folder_entry.add_css_class("neo-input")
        self._folder_entry.set_placeholder_text("Enter folder name (e.g. Road Trip Mix 2026)")
        self._folder_entry.set_hexpand(True)
        self._folder_entry.connect("changed", self._on_folder_name_changed)
        folder_row.append(self._folder_entry)
        folder_row.append(make_neo_button("PARENT DIR", "neo-btn-cyan", self._on_pick_parent))
        folder_row.append(make_neo_button("DEFAULT", "", self._on_reset_parent))
        folder_card.append(folder_row)

        self._dest_preview = Gtk.Label(label="")
        self._dest_preview.add_css_class("neo-mono")
        self._dest_preview.set_xalign(0)
        self._dest_preview.set_ellipsize(3)
        folder_card.append(self._dest_preview)
        container.append(folder_card)

        # 3. Quick-add URLs Card
        add_card = make_neo_card(spacing=8)
        add_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        add_title = Gtk.Label(label="ADD LINKS TO BATCH (ONE PER LINE)")
        add_title.add_css_class("neo-section-title")
        add_title.set_hexpand(True)
        add_title.set_xalign(0)
        add_hdr.append(add_title)
        add_hdr.append(make_neo_button("ADD LINKS", "neo-btn-yellow", self._on_add_links))
        add_card.append(add_hdr)

        tv_frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        tv_frame.add_css_class("neo-textview-frame")
        self._add_buffer = Gtk.TextBuffer()
        tv = Gtk.TextView(buffer=self._add_buffer)
        tv.add_css_class("neo-textview")
        tv.set_wrap_mode(Gtk.WrapMode.CHAR)
        tv_scroll = Gtk.ScrolledWindow()
        tv_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        tv_scroll.set_min_content_height(68)
        tv_scroll.set_max_content_height(110)
        tv_scroll.set_child(tv)
        tv_frame.append(tv_scroll)
        add_card.append(tv_frame)

        self._feedback_lbl = Gtk.Label(label="")
        self._feedback_lbl.add_css_class("neo-muted")
        self._feedback_lbl.set_xalign(0)
        add_card.append(self._feedback_lbl)
        container.append(add_card)

        # 4. Batch Error Banner
        self._error_banner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._error_banner.add_css_class("neo-banner-error")
        self._error_label = Gtk.Label(label="")
        self._error_label.set_xalign(0)
        self._error_label.set_wrap(True)
        self._error_label.set_hexpand(True)
        self._error_banner.append(self._error_label)
        self._error_banner.set_visible(False)
        container.append(self._error_banner)

        # 5. Batch Entries List Card
        list_card = make_neo_card(spacing=10)
        list_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._list_title = Gtk.Label(label="BATCH QUEUE (0 LINKS)")
        self._list_title.add_css_class("neo-section-title")
        self._list_title.set_hexpand(True)
        self._list_title.set_xalign(0)
        list_hdr.append(self._list_title)
        list_hdr.append(
            make_neo_button(
                "RESET DEFAULTS",
                "",
                lambda _b: self._download_manager.reset_batch_formats_to_defaults(),
            )
        )
        list_hdr.append(
            make_neo_button(
                "CLEAR ALL",
                "neo-btn-coral",
                lambda _b: self._download_manager.clear_batch_entries(),
            )
        )
        list_card.append(list_hdr)

        self._entries_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        list_card.append(self._entries_box)

        # Start Batch Action Row
        start_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self._start_btn = make_neo_button("START BATCH DOWNLOAD", "neo-btn-mint", self._on_start_batch)
        self._start_btn.set_hexpand(True)
        start_row.append(self._start_btn)
        self._cancel_expand_btn = make_neo_button(
            "CANCEL", "neo-btn-coral", lambda _b: self._download_manager.cancel_batch_expansion()
        )
        self._cancel_expand_btn.set_visible(False)
        start_row.append(self._cancel_expand_btn)
        list_card.append(start_row)

        container.append(list_card)
        self.refresh()

    def _on_folder_name_changed(self, entry: Gtk.Entry) -> None:
        self._download_manager.batch_folder_name = entry.get_text()
        self._update_dest_preview()
        self._update_start_button()

    def _on_pick_parent(self, _btn: Gtk.Button) -> None:
        choose_folder(
            self._window,
            "Choose Batch Parent Folder",
            self._download_manager.batch_parent_directory_path,
            self._set_parent_path,
        )

    def _set_parent_path(self, path: str) -> None:
        self._download_manager.batch_custom_parent_path = path
        self._update_dest_preview()

    def _on_reset_parent(self, _btn: Gtk.Button) -> None:
        self._download_manager.batch_custom_parent_path = None
        self._update_dest_preview()

    def _on_add_links(self, _btn: Gtk.Button) -> None:
        start = self._add_buffer.get_start_iter()
        end = self._add_buffer.get_end_iter()
        raw = self._add_buffer.get_text(start, end, True)
        if not raw.strip():
            return

        res = self._download_manager.add_batch_urls(raw)
        self._add_buffer.set_text("")
        parts = [f"Added {len(res.entries)}"]
        if res.duplicate_count:
            parts.append(f"{res.duplicate_count} duplicate(s) skipped")
        if res.invalid_lines:
            parts.append(f"{len(res.invalid_lines)} invalid line(s) ignored")
        self._feedback_lbl.set_label(" • ".join(parts))

    def _on_start_batch(self, _btn: Gtk.Button) -> None:
        def _done(summary) -> None:
            if summary is not None and summary.queued_count > 0:
                self._folder_entry.set_text(self._download_manager.batch_folder_name)
                self._on_open_queue()

        self._download_manager.start_batch_download_async(on_complete=_done)

    def _update_dest_preview(self) -> None:
        resolved = self._download_manager.resolved_batch_destination_path
        if resolved:
            self._dest_preview.set_label(f"Destination: {resolved}")
        else:
            self._dest_preview.set_label(
                f"Parent: {self._download_manager.batch_parent_directory_path}  (enter a valid folder name)"
            )

    def _update_start_button(self) -> None:
        expanding = self._download_manager.is_expanding_batch
        count = len(self._download_manager.batch_entries)
        valid_folder = self._download_manager.sanitized_batch_folder_name is not None
        self._cancel_expand_btn.set_visible(expanding)
        if expanding:
            self._start_btn.set_label(
                self._download_manager.batch_expansion_progress_text or "EXPANDING PLAYLISTS..."
            )
            self._start_btn.set_sensitive(False)
        else:
            self._start_btn.set_label(f"START BATCH DOWNLOAD ({count})")
            self._start_btn.set_sensitive(count > 0 and valid_folder)

    def _clear_box(self, box: Gtk.Box) -> None:
        child = box.get_first_child()
        while child is not None:
            nxt = child.get_next_sibling()
            box.remove(child)
            child = nxt

    def _build_entry_row(self, entry: BatchEntry) -> Gtk.Box:
        row = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        row.add_css_class("neo-card-muted")

        top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        badge_cls = (
            "neo-badge-magenta"
            if entry.source_kind is SourceKind.YOUTUBE_MUSIC
            else ("neo-badge-coral" if entry.source_kind is SourceKind.YOUTUBE else "neo-badge-cyan")
        )
        top.append(make_badge(entry.source_kind.badge_label, badge_cls))
        if entry.is_pure_playlist:
            top.append(make_badge("PLAYLIST", "neo-badge-lavender"))

        url_lbl = Gtk.Label(label=entry.url)
        url_lbl.add_css_class("neo-mono")
        url_lbl.set_hexpand(True)
        url_lbl.set_xalign(0)
        url_lbl.set_ellipsize(3)
        top.append(url_lbl)

        top.append(
            make_neo_button(
                "✕",
                "neo-btn-coral",
                lambda _b, eid=entry.id: self._download_manager.remove_batch_entry(eid),
            )
        )
        row.append(top)

        controls = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)

        # Format dropdown
        fmt_labels = Gtk.StringList.new([f.display_name for f in ALL_FORMATS])
        fmt_dd = Gtk.DropDown(model=fmt_labels)
        fmt_dd.add_css_class("neo-dropdown")
        fmt_dd.set_selected(ALL_FORMATS.index(entry.format))

        def _on_fmt_changed(dd: Gtk.DropDown, _pspec, e: BatchEntry = entry) -> None:
            e.format = ALL_FORMATS[dd.get_selected()]
            self.refresh()

        fmt_dd.connect("notify::selected", _on_fmt_changed)
        controls.append(fmt_dd)

        # Resolution or Bitrate dropdown
        if entry.is_video_format:
            res_labels = Gtk.StringList.new([r.short_label for r in ALL_RESOLUTIONS])
            res_dd = Gtk.DropDown(model=res_labels)
            res_dd.add_css_class("neo-dropdown")
            res_dd.set_selected(ALL_RESOLUTIONS.index(entry.resolution))

            def _on_res_changed(dd: Gtk.DropDown, _pspec, e: BatchEntry = entry) -> None:
                e.resolution = ALL_RESOLUTIONS[dd.get_selected()]

            res_dd.connect("notify::selected", _on_res_changed)
            controls.append(res_dd)
        elif entry.is_audio_with_bitrate:
            br_labels = Gtk.StringList.new([b.short_label for b in ALL_BITRATES])
            br_dd = Gtk.DropDown(model=br_labels)
            br_dd.add_css_class("neo-dropdown")
            br_dd.set_selected(ALL_BITRATES.index(entry.bitrate))

            def _on_br_changed(dd: Gtk.DropDown, _pspec, e: BatchEntry = entry) -> None:
                e.bitrate = ALL_BITRATES[dd.get_selected()]

            br_dd.connect("notify::selected", _on_br_changed)
            controls.append(br_dd)
        else:
            controls.append(make_badge("LOSSLESS", "neo-badge-mint"))

        if entry.is_video_in_playlist:
            mode_btn = make_neo_button(
                "VIDEO ONLY" if entry.single_video_only else "FULL PLAYLIST",
                "neo-btn-yellow" if entry.single_video_only else "neo-btn-lavender",
                lambda _b, e=entry: self._toggle_entry_playlist_mode(e),
            )
            controls.append(mode_btn)

        row.append(controls)
        return row

    def _toggle_entry_playlist_mode(self, entry: BatchEntry) -> None:
        entry.single_video_only = not entry.single_video_only
        self.refresh()

    def refresh(self) -> None:
        self._dep_banner.set_visible(self._dependency_manager.should_show_install_prompt)
        self._update_dest_preview()

        err = self._download_manager.batch_error
        self._error_banner.set_visible(bool(err))
        if err:
            self._error_label.set_label(err)

        entries = self._download_manager.batch_entries
        self._list_title.set_label(f"BATCH QUEUE ({len(entries)} LINKS)")
        self._clear_box(self._entries_box)
        if not entries:
            empty = Gtk.Label(label="No links in batch yet. Paste one or more URLs above and click ADD LINKS.")
            empty.add_css_class("neo-muted")
            empty.set_xalign(0)
            self._entries_box.append(empty)
        else:
            for entry in entries:
                self._entries_box.append(self._build_entry_row(entry))

        self._update_start_button()

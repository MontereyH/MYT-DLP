"""Download Workspace view: URL input, auto-switching format bar, playlist picker, active strip."""

from __future__ import annotations

from typing import Callable

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gtk  # noqa: E402

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.models.download_task import DownloadStatusKind
from mytdlp_core.models.media_format import (
    ALL_BITRATES,
    ALL_RESOLUTIONS,
    AUDIO_FORMATS,
    VIDEO_FORMATS,
    AudioBitrate,
    MediaKind,
    OutputFormat,
    VideoResolution,
)
from mytdlp_core.models.url_classification import SourceKind, URLInspector
from mytdlp_core.services.dependency_manager import DependencyManager
from mytdlp_core.services.download_manager import DownloadManager

from .theme import make_badge, make_neo_button, make_neo_card, set_badge_color


class DownloadWorkspaceView(Gtk.ScrolledWindow):
    def __init__(
        self,
        settings_store: SettingsStore,
        dependency_manager: DependencyManager,
        download_manager: DownloadManager,
        on_open_settings: Callable[[], None],
        on_open_queue: Callable[[], None],
    ) -> None:
        super().__init__()
        self.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.set_vexpand(True)

        self._settings_store = settings_store
        self._dependency_manager = dependency_manager
        self._download_manager = download_manager
        self._on_open_settings = on_open_settings
        self._on_open_queue = on_open_queue

        self._selected_format: OutputFormat = settings_store.default_youtube_format
        self._selected_resolution: VideoResolution = settings_store.default_youtube_resolution
        self._selected_bitrate: AudioBitrate = settings_store.default_youtube_music_bitrate
        self._has_manual_override: bool = False
        self._single_video_only: bool = True
        self._playlist_filter_text: str = ""

        container = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        container.set_margin_top(16)
        container.set_margin_bottom(20)
        container.set_margin_start(18)
        container.set_margin_end(18)
        self.set_child(container)

        # 1. Missing dependency banner (gated by startup grace period)
        self._dep_banner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        self._dep_banner.add_css_class("neo-banner-warn")
        dep_lbl = Gtk.Label(
            label="yt-dlp and ffmpeg are required before downloading. Install them in Settings with one click."
        )
        dep_lbl.set_hexpand(True)
        dep_lbl.set_xalign(0)
        dep_lbl.set_wrap(True)
        dep_lbl.add_css_class("neo-section-title")
        self._dep_banner.append(dep_lbl)
        self._dep_banner.append(
            make_neo_button("OPEN SETTINGS", "neo-btn-surface", lambda _b: self._on_open_settings())
        )
        self._dep_banner.set_visible(False)
        container.append(self._dep_banner)

        # 2. URL Input Card
        url_card = make_neo_card(spacing=10)
        url_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        url_title = Gtk.Label(label="PASTE YOUTUBE OR YOUTUBE MUSIC URL(S)")
        url_title.add_css_class("neo-section-title")
        url_title.set_hexpand(True)
        url_title.set_xalign(0)
        url_hdr.append(url_title)

        self._source_badge = make_badge("READY", "neo-badge-muted")
        url_hdr.append(self._source_badge)
        url_hdr.append(make_neo_button("PASTE", "neo-btn-cyan", self._on_paste_clicked))
        url_hdr.append(make_neo_button("CLEAR", "", self._on_clear_clicked))
        url_card.append(url_hdr)

        text_frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        text_frame.add_css_class("neo-textview-frame")
        self._url_buffer = Gtk.TextBuffer()
        self._url_buffer.connect("changed", self._on_url_changed)
        self._url_view = Gtk.TextView(buffer=self._url_buffer)
        self._url_view.add_css_class("neo-textview")
        self._url_view.set_wrap_mode(Gtk.WrapMode.CHAR)
        self._url_view.set_size_request(-1, 82)

        tv_scroll = Gtk.ScrolledWindow()
        tv_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        tv_scroll.set_min_content_height(78)
        tv_scroll.set_max_content_height(130)
        tv_scroll.set_child(self._url_view)
        text_frame.append(tv_scroll)
        url_card.append(text_frame)

        # Video-in-playlist mode toggle row
        self._playlist_mode_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        mode_lbl = Gtk.Label(label="URL IS INSIDE A PLAYLIST:")
        mode_lbl.add_css_class("neo-muted")
        self._playlist_mode_row.append(mode_lbl)
        self._btn_single_video = make_neo_button("SINGLE VIDEO ONLY", "neo-btn-yellow", lambda _b: self._set_single_video_only(True))
        self._btn_full_playlist = make_neo_button("INSPECT FULL PLAYLIST", "", lambda _b: self._set_single_video_only(False))
        self._playlist_mode_row.append(self._btn_single_video)
        self._playlist_mode_row.append(self._btn_full_playlist)
        self._playlist_mode_row.set_visible(False)
        url_card.append(self._playlist_mode_row)

        container.append(url_card)

        # 3. Format & Quality Card
        fmt_card = make_neo_card(spacing=10)
        fmt_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        fmt_title = Gtk.Label(label="FORMAT & QUALITY")
        fmt_title.add_css_class("neo-section-title")
        fmt_title.set_hexpand(True)
        fmt_title.set_xalign(0)
        fmt_hdr.append(fmt_title)

        self._auto_badge = make_badge("AUTO-DEFAULT", "neo-badge-mint")
        fmt_hdr.append(self._auto_badge)
        self._btn_kind_video = make_neo_button("VIDEO", "neo-btn-yellow", lambda _b: self._select_media_kind(MediaKind.VIDEO))
        self._btn_kind_audio = make_neo_button("AUDIO", "", lambda _b: self._select_media_kind(MediaKind.AUDIO))
        fmt_hdr.append(self._btn_kind_video)
        fmt_hdr.append(self._btn_kind_audio)
        fmt_card.append(fmt_hdr)

        self._format_chips_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        fmt_card.append(self._format_chips_box)

        quality_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._quality_label = Gtk.Label(label="QUALITY:")
        self._quality_label.add_css_class("neo-section-title")
        quality_row.append(self._quality_label)
        self._quality_chips_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        quality_row.append(self._quality_chips_box)
        fmt_card.append(quality_row)

        # Primary Action Row
        action_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        action_row.set_margin_top(4)
        self._primary_btn = make_neo_button("DOWNLOAD NOW", "neo-btn-yellow", self._on_primary_clicked)
        self._primary_btn.set_hexpand(True)
        action_row.append(self._primary_btn)

        self._cancel_inspect_btn = make_neo_button("CANCEL", "neo-btn-coral", lambda _b: self._download_manager.cancel_inspection())
        self._cancel_inspect_btn.set_visible(False)
        action_row.append(self._cancel_inspect_btn)
        fmt_card.append(action_row)

        container.append(fmt_card)

        # 4. Inspection Error Banner
        self._error_banner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._error_banner.add_css_class("neo-banner-error")
        self._error_label = Gtk.Label(label="")
        self._error_label.set_xalign(0)
        self._error_label.set_wrap(True)
        self._error_label.set_hexpand(True)
        self._error_banner.append(self._error_label)
        self._error_banner.set_visible(False)
        container.append(self._error_banner)

        # 5. Playlist / Collection Picker Card
        self._collection_card = make_neo_card(spacing=10)
        col_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._col_title = Gtk.Label(label="")
        self._col_title.add_css_class("neo-section-title")
        self._col_title.set_hexpand(True)
        self._col_title.set_xalign(0)
        self._col_title.set_wrap(True)
        col_hdr.append(self._col_title)
        self._col_count_badge = make_badge("0 SELECTED", "neo-badge-cyan")
        col_hdr.append(self._col_count_badge)
        col_hdr.append(make_neo_button("DISMISS", "", lambda _b: self._download_manager.clear_detected_collection()))
        self._collection_card.append(col_hdr)

        col_tools = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._filter_entry = Gtk.Entry()
        self._filter_entry.add_css_class("neo-input")
        self._filter_entry.set_placeholder_text("Filter tracks by title or uploader...")
        self._filter_entry.set_hexpand(True)
        self._filter_entry.connect("changed", self._on_filter_changed)
        col_tools.append(self._filter_entry)
        col_tools.append(make_neo_button("ALL", "", lambda _b: self._select_filtered(True)))
        col_tools.append(make_neo_button("NONE", "", lambda _b: self._select_filtered(False)))
        col_tools.append(make_neo_button("INVERT", "", lambda _b: self._invert_filtered()))
        self._collection_card.append(col_tools)

        self._col_list_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        col_scroll = Gtk.ScrolledWindow()
        col_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        col_scroll.set_min_content_height(180)
        col_scroll.set_max_content_height(320)
        col_scroll.set_child(self._col_list_box)
        self._collection_card.append(col_scroll)

        self._download_selected_btn = make_neo_button(
            "DOWNLOAD SELECTED", "neo-btn-mint", self._on_download_selected_clicked
        )
        self._collection_card.append(self._download_selected_btn)
        self._collection_card.set_visible(False)
        container.append(self._collection_card)

        # 6. Active Download Strip
        self._active_strip = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        self._active_strip.add_css_class("neo-strip-active")
        active_info = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        active_info.set_hexpand(True)
        self._active_title = Gtk.Label(label="")
        self._active_title.add_css_class("neo-section-title")
        self._active_title.set_xalign(0)
        self._active_title.set_ellipsize(3)  # Pango.EllipsizeMode.END
        active_info.append(self._active_title)
        self._active_progress = Gtk.ProgressBar()
        self._active_progress.add_css_class("neo-progress")
        active_info.append(self._active_progress)
        self._active_meta = Gtk.Label(label="")
        self._active_meta.add_css_class("neo-muted")
        self._active_meta.set_xalign(0)
        active_info.append(self._active_meta)
        self._active_strip.append(active_info)
        self._active_strip.append(
            make_neo_button("VIEW QUEUE", "neo-btn-yellow", lambda _b: self._on_open_queue())
        )
        self._active_strip.set_visible(False)
        container.append(self._active_strip)

        self._settings_store.subscribe(self._on_settings_changed)
        self._rebuild_format_chips()
        self.refresh()

    def _get_url_text(self) -> str:
        start = self._url_buffer.get_start_iter()
        end = self._url_buffer.get_end_iter()
        return self._url_buffer.get_text(start, end, True)

    def _on_paste_clicked(self, _btn: Gtk.Button) -> None:
        display = Gdk.Display.get_default()
        if display is None:
            return
        clipboard = display.get_clipboard()

        def _on_text(_cb, res) -> None:
            try:
                text = clipboard.read_text_finish(res)
                if text:
                    self._url_buffer.set_text(text.strip())
            except Exception:
                pass

        clipboard.read_text_async(None, _on_text)

    def _on_clear_clicked(self, _btn: Gtk.Button) -> None:
        self._url_buffer.set_text("")
        self._has_manual_override = False
        self._download_manager.clear_detected_collection()
        self._sync_defaults_for_input()
        self.refresh()

    def _on_url_changed(self, _buf: Gtk.TextBuffer) -> None:
        if not self._get_url_text().strip():
            self._has_manual_override = False
        self._sync_defaults_for_input()
        self.refresh()

    def _on_settings_changed(self) -> None:
        if not self._has_manual_override:
            self._sync_defaults_for_input()
        self.refresh()

    def _sync_defaults_for_input(self) -> None:
        if self._has_manual_override:
            return
        analysis = URLInspector.analyze(self._get_url_text())
        s = self._settings_store.settings
        if analysis.primary_source_kind is SourceKind.YOUTUBE_MUSIC:
            self._selected_format = s.default_youtube_music_format
            self._selected_bitrate = s.default_youtube_music_bitrate
            self._selected_resolution = s.default_youtube_resolution
        else:
            self._selected_format = s.default_youtube_format
            self._selected_resolution = s.default_youtube_resolution
            self._selected_bitrate = s.default_youtube_music_bitrate
        self._rebuild_format_chips()

    def _set_single_video_only(self, value: bool) -> None:
        self._single_video_only = value
        self.refresh()

    def _select_media_kind(self, kind: MediaKind) -> None:
        self._has_manual_override = True
        if kind is MediaKind.VIDEO and self._selected_format.kind is not MediaKind.VIDEO:
            self._selected_format = self._settings_store.default_youtube_format
            if self._selected_format.kind is not MediaKind.VIDEO:
                self._selected_format = OutputFormat.MP4
        elif kind is MediaKind.AUDIO and self._selected_format.kind is not MediaKind.AUDIO:
            self._selected_format = self._settings_store.default_youtube_music_format
            if self._selected_format.kind is not MediaKind.AUDIO:
                self._selected_format = OutputFormat.MP3
        self._rebuild_format_chips()
        self.refresh()

    def _select_format(self, fmt: OutputFormat) -> None:
        self._has_manual_override = True
        self._selected_format = fmt
        self._rebuild_format_chips()
        self.refresh()

    def _select_resolution(self, res: VideoResolution) -> None:
        self._has_manual_override = True
        self._selected_resolution = res
        self._rebuild_format_chips()

    def _select_bitrate(self, br: AudioBitrate) -> None:
        self._has_manual_override = True
        self._selected_bitrate = br
        self._rebuild_format_chips()

    def _clear_box(self, box: Gtk.Box) -> None:
        child = box.get_first_child()
        while child is not None:
            nxt = child.get_next_sibling()
            box.remove(child)
            child = nxt

    def _rebuild_format_chips(self) -> None:
        is_video = self._selected_format.kind is MediaKind.VIDEO
        self._btn_kind_video.remove_css_class("neo-btn-yellow")
        self._btn_kind_audio.remove_css_class("neo-btn-magenta")
        if is_video:
            self._btn_kind_video.add_css_class("neo-btn-yellow")
        else:
            self._btn_kind_audio.add_css_class("neo-btn-magenta")

        self._clear_box(self._format_chips_box)
        formats = VIDEO_FORMATS if is_video else AUDIO_FORMATS
        active_cls = "neo-chip-active-yellow" if is_video else "neo-chip-active-magenta"
        for fmt in formats:
            btn = Gtk.Button(label=fmt.display_name)
            btn.add_css_class("neo-chip")
            if fmt is self._selected_format:
                btn.add_css_class(active_cls)
            btn.connect("clicked", lambda _b, f=fmt: self._select_format(f))
            self._format_chips_box.append(btn)

        self._clear_box(self._quality_chips_box)
        if is_video:
            self._quality_label.set_label("RESOLUTION:")
            for res in ALL_RESOLUTIONS:
                btn = Gtk.Button(label=res.short_label)
                btn.add_css_class("neo-chip")
                if res is self._selected_resolution:
                    btn.add_css_class("neo-chip-active-cyan")
                btn.connect("clicked", lambda _b, r=res: self._select_resolution(r))
                self._quality_chips_box.append(btn)
        elif self._selected_format.supports_bitrate:
            self._quality_label.set_label("BITRATE:")
            for br in ALL_BITRATES:
                btn = Gtk.Button(label=br.short_label)
                btn.add_css_class("neo-chip")
                if br is self._selected_bitrate:
                    btn.add_css_class("neo-chip-active-cyan")
                btn.connect("clicked", lambda _b, b=br: self._select_bitrate(b))
                self._quality_chips_box.append(btn)
        else:
            self._quality_label.set_label("QUALITY:")
            self._quality_chips_box.append(make_badge("LOSSLESS", "neo-badge-mint"))

        if self._has_manual_override:
            self._auto_badge.set_label("CUSTOM")
            set_badge_color(self._auto_badge, "neo-badge-lavender")
        else:
            self._auto_badge.set_label("AUTO-DEFAULT")
            set_badge_color(self._auto_badge, "neo-badge-mint")

    def _on_primary_clicked(self, _btn: Gtk.Button) -> None:
        raw = self._get_url_text()
        analysis = URLInspector.analyze(raw)
        if not analysis.has_valid_url:
            return
        if not self._dependency_manager.are_core_dependencies_ready:
            self._on_open_settings()
            return

        if analysis.requires_inspection_for(self._single_video_only):
            self._download_manager.inspect(raw, self._single_video_only)
        else:
            item = analysis.items[0]
            target_url = URLInspector.normalize_for_yt_dlp(item.url_string)
            if item.is_video_in_playlist and self._single_video_only:
                target_url = URLInspector.strip_playlist_parameter(target_url)
            self._download_manager.enqueue_single(
                url=target_url,
                source_kind=item.source_kind,
                fmt=self._selected_format,
                resolution=self._selected_resolution,
                bitrate=self._selected_bitrate,
            )
            self._url_buffer.set_text("")
            self._has_manual_override = False
            self._on_open_queue()

    def _on_filter_changed(self, entry: Gtk.Entry) -> None:
        self._playlist_filter_text = entry.get_text().strip().lower()
        self._rebuild_collection_list()

    def _matching_ids(self) -> set[str] | None:
        col = self._download_manager.detected_collection
        if col is None or not self._playlist_filter_text:
            return None
        q = self._playlist_filter_text
        return {
            i.id for i in col.items if q in i.title.lower() or q in i.uploader.lower()
        }

    def _select_filtered(self, selected: bool) -> None:
        self._download_manager.set_all_selected(selected, self._matching_ids())

    def _invert_filtered(self) -> None:
        self._download_manager.invert_selection(self._matching_ids())

    def _on_download_selected_clicked(self, _btn: Gtk.Button) -> None:
        count = self._download_manager.enqueue_selected_from_collection(
            self._selected_format,
            self._selected_resolution,
            self._selected_bitrate,
        )
        if count > 0:
            self._download_manager.clear_detected_collection()
            self._url_buffer.set_text("")
            self._has_manual_override = False
            self._on_open_queue()

    def _rebuild_collection_list(self) -> None:
        self._clear_box(self._col_list_box)
        col = self._download_manager.detected_collection
        if col is None:
            return

        q = self._playlist_filter_text
        for item in col.items:
            if q and q not in item.title.lower() and q not in item.uploader.lower():
                continue

            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            row.add_css_class("neo-card-muted")

            chk = Gtk.CheckButton()
            chk.set_active(item.is_selected)
            chk.connect("toggled", lambda _c, iid=item.id: self._download_manager.toggle_selection(iid))
            row.append(chk)

            idx_lbl = make_badge(item.index_label, "neo-badge-yellow")
            row.append(idx_lbl)

            text_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
            text_box.set_hexpand(True)
            t_lbl = Gtk.Label(label=item.title)
            t_lbl.set_xalign(0)
            t_lbl.set_ellipsize(3)
            t_lbl.add_css_class("neo-section-title")
            text_box.append(t_lbl)
            u_lbl = Gtk.Label(label=item.uploader)
            u_lbl.set_xalign(0)
            u_lbl.add_css_class("neo-muted")
            text_box.append(u_lbl)
            row.append(text_box)

            dur = make_badge(item.formatted_duration, "neo-badge-muted")
            row.append(dur)
            self._col_list_box.append(row)

    def refresh(self) -> None:
        self._dep_banner.set_visible(self._dependency_manager.should_show_install_prompt)

        analysis = URLInspector.analyze(self._get_url_text())
        if not analysis.has_valid_url:
            self._source_badge.set_label("READY")
            set_badge_color(self._source_badge, "neo-badge-muted")
        else:
            label = analysis.primary_source_kind.badge_label
            if analysis.is_batch:
                label = f"BATCH ({len(analysis.urls)})"
            elif analysis.is_pure_playlist:
                label = f"{label} PLAYLIST"
            self._source_badge.set_label(label)
            if analysis.primary_source_kind is SourceKind.YOUTUBE_MUSIC:
                set_badge_color(self._source_badge, "neo-badge-magenta")
            elif analysis.primary_source_kind is SourceKind.YOUTUBE:
                set_badge_color(self._source_badge, "neo-badge-coral")
            else:
                set_badge_color(self._source_badge, "neo-badge-cyan")

        self._playlist_mode_row.set_visible(analysis.is_video_in_playlist)
        self._btn_single_video.remove_css_class("neo-btn-yellow")
        self._btn_full_playlist.remove_css_class("neo-btn-cyan")
        if self._single_video_only:
            self._btn_single_video.add_css_class("neo-btn-yellow")
        else:
            self._btn_full_playlist.add_css_class("neo-btn-cyan")

        is_inspecting = self._download_manager.is_inspecting
        self._cancel_inspect_btn.set_visible(is_inspecting)
        self._primary_btn.set_sensitive(analysis.has_valid_url and not is_inspecting)
        if is_inspecting:
            self._primary_btn.set_label("INSPECTING...")
        elif analysis.requires_inspection_for(self._single_video_only):
            self._primary_btn.set_label("INSPECT PLAYLIST / BATCH")
        else:
            self._primary_btn.set_label(f"DOWNLOAD {self._selected_format.display_name} NOW")

        err = self._download_manager.inspection_error
        self._error_banner.set_visible(bool(err))
        if err:
            self._error_label.set_label(err)

        col = self._download_manager.detected_collection
        self._collection_card.set_visible(col is not None)
        if col is not None:
            self._col_title.set_label(f"{col.title} ({len(col.items)} items)")
            self._col_count_badge.set_label(f"{col.selected_count} SELECTED")
            self._download_selected_btn.set_label(
                f"DOWNLOAD SELECTED ({col.selected_count}) AS {self._selected_format.display_name}"
            )
            self._download_selected_btn.set_sensitive(col.selected_count > 0)
            self._rebuild_collection_list()

        active = self._download_manager.first_active_or_queued_item
        self._active_strip.set_visible(active is not None)
        if active is not None:
            self._active_title.set_label(f"[{active.status_label}] {active.title}")
            self._active_progress.set_fraction(active.progress)
            parts = [active.progress_percent_text]
            if active.speed_text:
                parts.append(active.speed_text)
            if active.eta_text:
                parts.append(f"ETA {active.eta_text}")
            if active.status is DownloadStatusKind.CONVERTING:
                parts.append("Converting...")
            self._active_meta.set_label("  •  ".join(parts))

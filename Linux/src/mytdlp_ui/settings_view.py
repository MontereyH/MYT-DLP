"""Settings view: dependency installer/updater, download dir, defaults, cookies."""

from __future__ import annotations

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gtk  # noqa: E402

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.models.media_format import (
    ALL_BITRATES,
    ALL_COOKIE_SOURCES,
    ALL_FORMATS,
    ALL_RESOLUTIONS,
    BrowserCookieSource,
)
from mytdlp_core.services.dependency_manager import DependencyManager

from .file_manager import choose_file, choose_folder, open_folder
from .theme import make_badge, make_neo_button, make_neo_card


class SettingsView(Gtk.ScrolledWindow):
    def __init__(
        self,
        window: Gtk.Window,
        settings_store: SettingsStore,
        dependency_manager: DependencyManager,
    ) -> None:
        super().__init__()
        self.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.set_vexpand(True)

        self._window = window
        self._settings_store = settings_store
        self._dependency_manager = dependency_manager
        self._suppress_signals = False

        container = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        container.set_margin_top(16)
        container.set_margin_bottom(24)
        container.set_margin_start(18)
        container.set_margin_end(18)
        self.set_child(container)

        # 1. Self-Managed Dependencies Card
        dep_card = make_neo_card(spacing=10)
        dep_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        dep_title = Gtk.Label(label="MANAGED DEPENDENCIES (LINUX STATIC BINARIES)")
        dep_title.add_css_class("neo-section-title")
        dep_title.set_hexpand(True)
        dep_title.set_xalign(0)
        dep_hdr.append(dep_title)

        self._btn_install_all = make_neo_button(
            "INSTALL / UPDATE ALL",
            "neo-btn-yellow",
            lambda _b: self._dependency_manager.install_or_update_all_async(),
        )
        self._btn_check_updates = make_neo_button(
            "CHECK UPDATES",
            "neo-btn-cyan",
            lambda _b: self._dependency_manager.check_latest_versions_async(),
        )
        dep_hdr.append(self._btn_install_all)
        dep_hdr.append(self._btn_check_updates)
        dep_hdr.append(
            make_neo_button(
                "OPEN BIN DIR",
                "",
                lambda _b: open_folder(self._dependency_manager.bin_directory),
            )
        )
        dep_card.append(dep_hdr)

        bin_lbl = Gtk.Label(label=f"Managed bin directory: {self._dependency_manager.bin_directory}")
        bin_lbl.add_css_class("neo-mono")
        bin_lbl.set_xalign(0)
        bin_lbl.set_ellipsize(3)
        dep_card.append(bin_lbl)

        self._dep_error_banner = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._dep_error_banner.add_css_class("neo-banner-error")
        self._dep_error_lbl = Gtk.Label(label="")
        self._dep_error_lbl.set_xalign(0)
        self._dep_error_lbl.set_wrap(True)
        self._dep_error_banner.append(self._dep_error_lbl)
        self._dep_error_banner.set_visible(False)
        dep_card.append(self._dep_error_banner)

        self._tools_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        dep_card.append(self._tools_box)

        # Install logs
        log_hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        log_lbl = Gtk.Label(label="INSTALLER LOG")
        log_lbl.add_css_class("neo-muted")
        log_lbl.set_hexpand(True)
        log_lbl.set_xalign(0)
        log_hdr.append(log_lbl)
        log_hdr.append(make_neo_button("CLEAR LOG", "", lambda _b: self._dependency_manager.clear_logs()))
        dep_card.append(log_hdr)

        self._log_frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
        self._log_frame.add_css_class("neo-log-frame")
        self._log_tv = Gtk.TextView()
        self._log_tv.add_css_class("neo-log")
        self._log_tv.set_editable(False)
        self._log_tv.set_cursor_visible(False)
        self._log_tv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        log_scroll = Gtk.ScrolledWindow()
        log_scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        log_scroll.set_min_content_height(80)
        log_scroll.set_max_content_height(150)
        log_scroll.set_child(self._log_tv)
        self._log_frame.append(log_scroll)
        dep_card.append(self._log_frame)
        container.append(dep_card)

        # 2. Download Folder Card
        dir_card = make_neo_card(spacing=8)
        dir_title = Gtk.Label(label="DOWNLOAD DIRECTORY")
        dir_title.add_css_class("neo-section-title")
        dir_title.set_xalign(0)
        dir_card.append(dir_title)

        dir_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._dir_lbl = Gtk.Label(label=self._settings_store.settings.resolved_download_directory)
        self._dir_lbl.add_css_class("neo-mono")
        self._dir_lbl.set_hexpand(True)
        self._dir_lbl.set_xalign(0)
        self._dir_lbl.set_ellipsize(3)
        dir_row.append(self._dir_lbl)
        dir_row.append(make_neo_button("CHOOSE...", "neo-btn-cyan", self._on_choose_download_dir))
        dir_row.append(make_neo_button("OPEN", "", lambda _b: open_folder(self._settings_store.settings.resolved_download_directory)))
        dir_row.append(make_neo_button("RESET", "", lambda _b: self._settings_store.reset_download_directory()))
        dir_card.append(dir_row)
        container.append(dir_card)

        # 3. Default Formats & Queue Behavior Card
        def_card = make_neo_card(spacing=10)
        def_title = Gtk.Label(label="DEFAULT FORMATS & BEHAVIOR")
        def_title.add_css_class("neo-section-title")
        def_title.set_xalign(0)
        def_card.append(def_title)

        grid = Gtk.Grid(column_spacing=12, row_spacing=10)

        # Row 0: YouTube Default
        grid.attach(self._field_label("YouTube Default Format:"), 0, 0, 1, 1)
        self._yt_fmt_dd = self._make_dropdown([f.display_name for f in ALL_FORMATS])
        self._yt_fmt_dd.connect("notify::selected", self._on_yt_fmt_changed)
        grid.attach(self._yt_fmt_dd, 1, 0, 1, 1)

        grid.attach(self._field_label("Default Video Resolution:"), 2, 0, 1, 1)
        self._yt_res_dd = self._make_dropdown([r.short_label for r in ALL_RESOLUTIONS])
        self._yt_res_dd.connect("notify::selected", self._on_yt_res_changed)
        grid.attach(self._yt_res_dd, 3, 0, 1, 1)

        # Row 1: YouTube Music Default
        grid.attach(self._field_label("YT Music Default Format:"), 0, 1, 1, 1)
        self._ytm_fmt_dd = self._make_dropdown([f.display_name for f in ALL_FORMATS])
        self._ytm_fmt_dd.connect("notify::selected", self._on_ytm_fmt_changed)
        grid.attach(self._ytm_fmt_dd, 1, 1, 1, 1)

        grid.attach(self._field_label("Default Audio Bitrate:"), 2, 1, 1, 1)
        self._ytm_br_dd = self._make_dropdown([b.short_label for b in ALL_BITRATES])
        self._ytm_br_dd.connect("notify::selected", self._on_ytm_br_changed)
        grid.attach(self._ytm_br_dd, 3, 1, 1, 1)

        # Row 2: Concurrency
        grid.attach(self._field_label("Max Concurrent Downloads:"), 0, 2, 1, 1)
        self._conc_dd = self._make_dropdown(["1", "2", "3", "4"])
        self._conc_dd.connect("notify::selected", self._on_conc_changed)
        grid.attach(self._conc_dd, 1, 2, 1, 1)

        def_card.append(grid)

        toggles_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=18)
        self._chk_meta = Gtk.CheckButton(label="Embed Metadata")
        self._chk_meta.connect("toggled", self._on_toggle_meta)
        self._chk_thumb = Gtk.CheckButton(label="Embed Thumbnail Cover Art")
        self._chk_thumb.connect("toggled", self._on_toggle_thumb)
        self._chk_subfolder = Gtk.CheckButton(label="Create Playlist Subfolder")
        self._chk_subfolder.connect("toggled", self._on_toggle_subfolder)
        toggles_row.append(self._chk_meta)
        toggles_row.append(self._chk_thumb)
        toggles_row.append(self._chk_subfolder)
        def_card.append(toggles_row)
        container.append(def_card)

        # 4. Browser Cookies Card
        cookie_card = make_neo_card(spacing=8)
        cookie_title = Gtk.Label(label="COOKIES & AUTHENTICATION (OPTIONAL)")
        cookie_title.add_css_class("neo-section-title")
        cookie_title.set_xalign(0)
        cookie_card.append(cookie_title)

        cookie_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        cookie_row.append(self._field_label("Cookie Source:"))
        self._cookie_dd = self._make_dropdown([c.display_name for c in ALL_COOKIE_SOURCES])
        self._cookie_dd.connect("notify::selected", self._on_cookie_changed)
        cookie_row.append(self._cookie_dd)
        cookie_card.append(cookie_row)

        self._cookie_file_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self._cookie_file_entry = Gtk.Entry()
        self._cookie_file_entry.add_css_class("neo-input")
        self._cookie_file_entry.set_placeholder_text("Path to Netscape cookies.txt file...")
        self._cookie_file_entry.set_hexpand(True)
        self._cookie_file_entry.connect("changed", self._on_cookie_file_changed)
        self._cookie_file_row.append(self._cookie_file_entry)
        self._cookie_file_row.append(make_neo_button("BROWSE...", "neo-btn-cyan", self._on_browse_cookies_file))
        cookie_card.append(self._cookie_file_row)

        container.append(cookie_card)

        self._settings_store.subscribe(self.refresh)
        self.refresh()

    @staticmethod
    def _field_label(text: str) -> Gtk.Label:
        lbl = Gtk.Label(label=text)
        lbl.set_xalign(0)
        lbl.add_css_class("neo-muted")
        return lbl

    @staticmethod
    def _make_dropdown(items: list[str]) -> Gtk.DropDown:
        dd = Gtk.DropDown(model=Gtk.StringList.new(items))
        dd.add_css_class("neo-dropdown")
        return dd

    def _clear_box(self, box: Gtk.Box) -> None:
        child = box.get_first_child()
        while child is not None:
            nxt = child.get_next_sibling()
            box.remove(child)
            child = nxt

    def _on_choose_download_dir(self, _btn: Gtk.Button) -> None:
        choose_folder(
            self._window,
            "Choose Download Directory",
            self._settings_store.settings.resolved_download_directory,
            lambda p: setattr(self._settings_store, "download_directory_path", p),
        )

    def _on_browse_cookies_file(self, _btn: Gtk.Button) -> None:
        choose_file(
            self._window,
            "Select cookies.txt",
            self._settings_store.cookies_file_path,
            lambda p: setattr(self._settings_store, "cookies_file_path", p),
        )

    def _on_yt_fmt_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.default_youtube_format = ALL_FORMATS[dd.get_selected()]

    def _on_yt_res_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.default_youtube_resolution = ALL_RESOLUTIONS[dd.get_selected()]

    def _on_ytm_fmt_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.default_youtube_music_format = ALL_FORMATS[dd.get_selected()]

    def _on_ytm_br_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.default_youtube_music_bitrate = ALL_BITRATES[dd.get_selected()]

    def _on_conc_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.max_concurrent_downloads = dd.get_selected() + 1

    def _on_toggle_meta(self, chk: Gtk.CheckButton) -> None:
        if not self._suppress_signals:
            self._settings_store.embed_metadata = chk.get_active()

    def _on_toggle_thumb(self, chk: Gtk.CheckButton) -> None:
        if not self._suppress_signals:
            self._settings_store.embed_thumbnail = chk.get_active()

    def _on_toggle_subfolder(self, chk: Gtk.CheckButton) -> None:
        if not self._suppress_signals:
            self._settings_store.create_playlist_subfolder = chk.get_active()

    def _on_cookie_changed(self, dd: Gtk.DropDown, _pspec) -> None:
        if not self._suppress_signals:
            self._settings_store.cookie_browser = ALL_COOKIE_SOURCES[dd.get_selected()]

    def _on_cookie_file_changed(self, entry: Gtk.Entry) -> None:
        if not self._suppress_signals:
            self._settings_store.cookies_file_path = entry.get_text()

    def refresh(self) -> None:
        dm = self._dependency_manager
        self._btn_install_all.set_sensitive(not dm.is_busy)
        self._btn_check_updates.set_sensitive(not dm.is_checking_updates and not dm.is_busy)

        self._dep_error_banner.set_visible(bool(dm.last_error))
        if dm.last_error:
            self._dep_error_lbl.set_label(dm.last_error)

        self._clear_box(self._tools_box)
        for info in dm.tool_list:
            row = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
            row.add_css_class("neo-card-muted")

            top = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            left = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
            left.set_hexpand(True)
            name_lbl = Gtk.Label(label=info.display_name.upper())
            name_lbl.add_css_class("neo-section-title")
            name_lbl.set_xalign(0)
            sub_lbl = Gtk.Label(label=f"{info.subtitle}  •  {info.status_message}")
            sub_lbl.add_css_class("neo-muted")
            sub_lbl.set_xalign(0)
            left.append(name_lbl)
            left.append(sub_lbl)
            top.append(left)

            if info.is_installed:
                top.append(make_badge(info.installed_badge_text, "neo-badge-mint"))
            else:
                top.append(
                    make_badge(
                        info.missing_badge_text,
                        "neo-badge-coral" if info.is_required else "neo-badge-muted",
                    )
                )

            if info.latest_badge_text:
                top.append(
                    make_badge(
                        info.latest_badge_text,
                        "neo-badge-yellow" if info.update_available else "neo-badge-muted",
                    )
                )

            btn_cls = "neo-btn-cyan" if not info.is_installed else ("neo-btn-yellow" if info.update_available else "")
            action_btn = make_neo_button(
                info.action_button_title,
                btn_cls,
                lambda _b, tid=info.id: dm.install_or_update_async(tid),
            )
            action_btn.set_sensitive(not dm.is_busy)
            top.append(action_btn)
            row.append(top)

            if info.is_working:
                pbar = Gtk.ProgressBar()
                pbar.add_css_class("neo-progress")
                pbar.set_fraction(info.progress)
                row.append(pbar)

            self._tools_box.append(row)

        self._log_tv.get_buffer().set_text(dm.install_log_text or "No installer activity yet.")

        # Sync settings widgets
        self._suppress_signals = True
        try:
            s = self._settings_store.settings
            self._dir_lbl.set_label(s.resolved_download_directory)
            self._yt_fmt_dd.set_selected(ALL_FORMATS.index(s.default_youtube_format))
            self._yt_res_dd.set_selected(ALL_RESOLUTIONS.index(s.default_youtube_resolution))
            self._ytm_fmt_dd.set_selected(ALL_FORMATS.index(s.default_youtube_music_format))
            self._ytm_br_dd.set_selected(ALL_BITRATES.index(s.default_youtube_music_bitrate))
            self._conc_dd.set_selected(max(0, min(3, s.max_concurrent_downloads - 1)))
            self._chk_meta.set_active(s.embed_metadata)
            self._chk_thumb.set_active(s.embed_thumbnail)
            self._chk_subfolder.set_active(s.create_playlist_subfolder)
            self._cookie_dd.set_selected(ALL_COOKIE_SOURCES.index(s.cookie_browser))
            self._cookie_file_row.set_visible(s.cookie_browser is BrowserCookieSource.COOKIES_FILE)
            if self._cookie_file_entry.get_text() != s.cookies_file_path:
                self._cookie_file_entry.set_text(s.cookies_file_path)
        finally:
            self._suppress_signals = False

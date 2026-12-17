"""MainWindow: Neo-Brutalist top bar, tabs, status pill, and workspace stack."""

from __future__ import annotations

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gtk  # noqa: E402

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.services.dependency_manager import DependencyManager
from mytdlp_core.services.download_manager import DownloadManager

from .batch_view import BatchWorkspaceView
from .download_view import DownloadWorkspaceView
from .queue_view import QueueView
from .settings_view import SettingsView
from .theme import make_badge, set_badge_color


class MainWindow(Gtk.ApplicationWindow):
    def __init__(
        self,
        app: Gtk.Application,
        settings_store: SettingsStore,
        dependency_manager: DependencyManager,
        download_manager: DownloadManager,
    ) -> None:
        super().__init__(application=app, title="MYT-DLP")
        self.set_default_size(980, 740)
        self.set_size_request(780, 560)
        self.add_css_class("neo-window")

        self._settings_store = settings_store
        self._dependency_manager = dependency_manager
        self._download_manager = download_manager

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        self.set_child(root)

        # Top Bar
        topbar = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        topbar.add_css_class("neo-topbar")

        brand_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=0)
        brand_title = Gtk.Label(label="MYT-DLP")
        brand_title.add_css_class("neo-brand-title")
        brand_title.set_xalign(0)
        brand_sub = Gtk.Label(label="LINUX / FEDORA")
        brand_sub.add_css_class("neo-brand-sub")
        brand_sub.set_xalign(0)
        brand_box.append(brand_title)
        brand_box.append(brand_sub)
        topbar.append(brand_box)

        # Navigation Tabs
        self._tab_buttons: dict[str, Gtk.Button] = {}
        tabs_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        for tab_id, label in (
            ("download", "DOWNLOAD"),
            ("batch", "BATCH"),
            ("queue", "QUEUE"),
            ("settings", "SETTINGS"),
        ):
            btn = Gtk.Button(label=label)
            btn.add_css_class("neo-tab")
            btn.connect("clicked", lambda _b, tid=tab_id: self.switch_tab(tid))
            tabs_box.append(btn)
            self._tab_buttons[tab_id] = btn
        topbar.append(tabs_box)

        spacer = Gtk.Box()
        spacer.set_hexpand(True)
        topbar.append(spacer)

        # Dependency Status Pill
        self._status_pill_btn = Gtk.Button()
        self._status_pill_btn.set_has_frame(False)
        self._status_pill_lbl = make_badge("CHECKING...", "neo-badge-muted")
        self._status_pill_btn.set_child(self._status_pill_lbl)
        self._status_pill_btn.connect("clicked", lambda _b: self.switch_tab("settings"))
        topbar.append(self._status_pill_btn)

        root.append(topbar)

        # Workspace Stack
        self._stack = Gtk.Stack()
        self._stack.set_vexpand(True)
        self._stack.set_hexpand(True)
        self._stack.set_transition_type(Gtk.StackTransitionType.NONE)

        self._download_view = DownloadWorkspaceView(
            settings_store=settings_store,
            dependency_manager=dependency_manager,
            download_manager=download_manager,
            on_open_settings=lambda: self.switch_tab("settings"),
            on_open_queue=lambda: self.switch_tab("queue"),
        )
        self._batch_view = BatchWorkspaceView(
            window=self,
            settings_store=settings_store,
            dependency_manager=dependency_manager,
            download_manager=download_manager,
            on_open_settings=lambda: self.switch_tab("settings"),
            on_open_queue=lambda: self.switch_tab("queue"),
        )
        self._queue_view = QueueView(download_manager=download_manager)
        self._settings_view = SettingsView(
            window=self,
            settings_store=settings_store,
            dependency_manager=dependency_manager,
        )

        self._stack.add_named(self._download_view, "download")
        self._stack.add_named(self._batch_view, "batch")
        self._stack.add_named(self._queue_view, "queue")
        self._stack.add_named(self._settings_view, "settings")
        root.append(self._stack)

        # Keyboard shortcut: Ctrl+, -> Settings
        key_ctrl = Gtk.EventControllerKey()
        key_ctrl.connect("key-pressed", self._on_key_pressed)
        self.add_controller(key_ctrl)

        self._dependency_manager.subscribe(self._on_state_changed)
        self._download_manager.subscribe(self._on_state_changed)

        self.switch_tab("download")
        self._on_state_changed()

    def _on_key_pressed(self, _ctrl, keyval: int, _keycode: int, state: Gdk.ModifierType) -> bool:
        if (state & Gdk.ModifierType.CONTROL_MASK) and keyval == Gdk.KEY_comma:
            self.switch_tab("settings")
            return True
        return False

    def switch_tab(self, tab_id: str) -> None:
        self._stack.set_visible_child_name(tab_id)
        for tid, btn in self._tab_buttons.items():
            if tid == tab_id:
                btn.add_css_class("neo-tab-active")
            else:
                btn.remove_css_class("neo-tab-active")

    def _on_state_changed(self) -> None:
        dm = self._dependency_manager
        if dm.are_core_dependencies_ready:
            self._status_pill_lbl.set_label("READY")
            set_badge_color(self._status_pill_lbl, "neo-badge-mint")
        elif dm.should_show_install_prompt:
            self._status_pill_lbl.set_label("SETUP NEEDED")
            set_badge_color(self._status_pill_lbl, "neo-badge-coral")
        else:
            self._status_pill_lbl.set_label("CHECKING...")
            set_badge_color(self._status_pill_lbl, "neo-badge-muted")

        active_or_queued = self._download_manager.active_count + self._download_manager.queued_count
        queue_label = f"QUEUE ({active_or_queued})" if active_or_queued > 0 else "QUEUE"
        self._tab_buttons["queue"].set_label(queue_label)

        batch_count = len(self._download_manager.batch_entries)
        batch_label = f"BATCH ({batch_count})" if batch_count > 0 else "BATCH"
        self._tab_buttons["batch"].set_label(batch_label)

        self._download_view.refresh()
        self._batch_view.refresh()
        self._queue_view.refresh()
        self._settings_view.refresh()

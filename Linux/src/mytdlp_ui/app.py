"""GTK 4 Gtk.Application entry point for MYT-DLP on Linux."""

from __future__ import annotations

import sys

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("GLib", "2.0")
from gi.repository import Gio, GLib, Gtk  # noqa: E402

from mytdlp_core.models.app_settings import SettingsStore
from mytdlp_core.services.dependency_manager import DependencyManager
from mytdlp_core.services.download_manager import DownloadManager

from .main_window import MainWindow
from .theme import install_theme


def _glib_dispatch(fn) -> None:
    def _runner() -> bool:
        fn()
        return GLib.SOURCE_REMOVE

    GLib.idle_add(_runner)


class MYTDLPApplication(Gtk.Application):
    def __init__(self) -> None:
        super().__init__(
            application_id="com.mytdlp.desktop",
            flags=Gio.ApplicationFlags.DEFAULT_FLAGS,
        )
        self._window: MainWindow | None = None
        self._settings_store: SettingsStore | None = None
        self._dependency_manager: DependencyManager | None = None
        self._download_manager: DownloadManager | None = None

    def do_activate(self) -> None:
        if self._window is None:
            install_theme()
            self._settings_store = SettingsStore()
            self._dependency_manager = DependencyManager(dispatch=_glib_dispatch)
            self._download_manager = DownloadManager(
                settings_store=self._settings_store,
                dependency_manager=self._dependency_manager,
                dispatch=_glib_dispatch,
            )
            self._window = MainWindow(
                app=self,
                settings_store=self._settings_store,
                dependency_manager=self._dependency_manager,
                download_manager=self._download_manager,
            )
            self._dependency_manager.start_startup_checks(grace_seconds=1.5)
        self._window.present()


def main(argv: list[str] | None = None) -> int:
    app = MYTDLPApplication()
    return app.run(argv if argv is not None else sys.argv)


if __name__ == "__main__":
    raise SystemExit(main())

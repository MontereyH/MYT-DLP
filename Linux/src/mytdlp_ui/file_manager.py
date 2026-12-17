"""Linux desktop file manager and GTK 4 native file/folder dialog helpers."""

from __future__ import annotations

import os
import subprocess
from pathlib import Path
from typing import Callable

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gio", "2.0")
from gi.repository import Gio, Gtk  # noqa: E402


def open_folder(path: str) -> None:
    if not path:
        return
    try:
        Path(path).mkdir(parents=True, exist_ok=True)
    except OSError:
        pass
    try:
        subprocess.Popen(
            ["xdg-open", path],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except OSError:
        pass


def reveal_file(file_path: str) -> None:
    if not file_path:
        return
    abs_path = os.path.abspath(file_path)
    if not os.path.exists(abs_path):
        open_folder(os.path.dirname(abs_path))
        return

    uri = Path(abs_path).as_uri()
    try:
        # Use FreeDesktop FileManager1 D-Bus interface (works natively in GNOME Files / Nautilus on Fedora)
        res = subprocess.run(
            [
                "gdbus",
                "call",
                "--session",
                "--dest",
                "org.freedesktop.FileManager1",
                "--object-path",
                "/org/freedesktop/FileManager1",
                "--method",
                "org.freedesktop.FileManager1.ShowItems",
                f"['{uri}']",
                "",
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=3,
            check=False,
        )
        if res.returncode == 0:
            return
    except (OSError, subprocess.SubprocessError):
        pass

    open_folder(os.path.dirname(abs_path))


def choose_folder(
    parent: Gtk.Window,
    title: str,
    initial_path: str | None,
    on_selected: Callable[[str], None],
) -> None:
    dialog = Gtk.FileDialog(title=title)
    if initial_path and os.path.isdir(initial_path):
        dialog.set_initial_folder(Gio.File.new_for_path(initial_path))

    def _on_done(dlg: Gtk.FileDialog, result: Gio.AsyncResult) -> None:
        try:
            folder = dlg.select_folder_finish(result)
            if folder is not None:
                selected = folder.get_path()
                if selected:
                    on_selected(selected)
        except Exception:
            pass

    dialog.select_folder(parent, None, _on_done)


def choose_file(
    parent: Gtk.Window,
    title: str,
    initial_path: str | None,
    on_selected: Callable[[str], None],
) -> None:
    dialog = Gtk.FileDialog(title=title)
    if initial_path:
        p = Path(initial_path)
        folder = p.parent if p.is_file() else p
        if folder.is_dir():
            dialog.set_initial_folder(Gio.File.new_for_path(str(folder)))

    def _on_done(dlg: Gtk.FileDialog, result: Gio.AsyncResult) -> None:
        try:
            file_obj = dlg.open_finish(result)
            if file_obj is not None:
                selected = file_obj.get_path()
                if selected:
                    on_selected(selected)
        except Exception:
            pass

    dialog.open(parent, None, _on_done)

#!/usr/bin/env python3
"""Generate the Neo-Brutalist PNG app icon for Linux desktop integration."""

from __future__ import annotations

import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.realpath(__file__))
SRC_DIR = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "src"))
if SRC_DIR not in sys.path:
    sys.path.insert(0, SRC_DIR)

from mytdlp_ui.theme import render_app_icon_png  # noqa: E402


def main() -> int:
    out_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(SCRIPT_DIR, "..", "assets", "myt-dlp.png")
    render_app_icon_png(out_path, size=256)
    print(f"Generated icon at {os.path.abspath(out_path)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

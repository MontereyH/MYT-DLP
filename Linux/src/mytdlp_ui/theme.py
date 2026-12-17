"""Neo-Brutalist Light GTK 4 stylesheet, widget helpers, and Cairo icon renderer."""

from __future__ import annotations

import math
from pathlib import Path
from typing import Callable

import cairo
import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
from gi.repository import Gdk, Gtk  # noqa: E402

NEO_BRUTAL_CSS = """
window, .neo-window {
    background-color: #FFFDF5;
    color: #000000;
    font-family: "Cantarell", "Inter", "DejaVu Sans", sans-serif;
}

.neo-topbar {
    background-color: #FFFFFF;
    border-bottom: 3px solid #000000;
    padding: 10px 16px;
}

.neo-brand-title {
    font-weight: 900;
    font-size: 17px;
    letter-spacing: 0.8px;
    color: #000000;
}

.neo-brand-sub {
    font-weight: 700;
    font-size: 10px;
    letter-spacing: 0.6px;
    color: #555555;
}

.neo-section-title {
    font-weight: 900;
    font-size: 13px;
    letter-spacing: 0.7px;
    color: #000000;
}

.neo-muted {
    color: #555555;
    font-size: 12px;
}

.neo-mono {
    font-family: "JetBrains Mono", "Adwaita Mono", "DejaVu Sans Mono", monospace;
    font-size: 12px;
}

.neo-card {
    background-color: #FFFFFF;
    border: 2.5px solid #000000;
    border-radius: 4px;
    box-shadow: 4px 4px 0px #000000;
    padding: 14px;
}

.neo-card-muted {
    background-color: #F3EFE4;
    border: 2px solid #000000;
    border-radius: 4px;
    box-shadow: 3px 3px 0px #000000;
    padding: 12px;
}

.neo-banner-warn {
    background-color: #FFE500;
    border: 2.5px solid #000000;
    border-radius: 4px;
    box-shadow: 4px 4px 0px #000000;
    padding: 12px 14px;
}

.neo-banner-error {
    background-color: #FFD6D6;
    border: 2.5px solid #000000;
    border-radius: 4px;
    box-shadow: 3px 3px 0px #000000;
    padding: 10px 14px;
}

.neo-strip-active {
    background-color: #D6F1FF;
    border: 2.5px solid #000000;
    border-radius: 4px;
    box-shadow: 3px 3px 0px #000000;
    padding: 10px 14px;
}

button.neo-btn {
    background-image: none;
    background-color: #FFFFFF;
    color: #000000;
    border: 2px solid #000000;
    border-radius: 3px;
    box-shadow: 3px 3px 0px #000000;
    font-weight: 800;
    font-size: 12px;
    padding: 6px 12px;
    min-height: 28px;
}

button.neo-btn:hover {
    background-color: #F3EFE4;
}

button.neo-btn:active {
    box-shadow: 1px 1px 0px #000000;
}

button.neo-btn:disabled {
    opacity: 0.55;
    box-shadow: 1px 1px 0px #000000;
}

button.neo-btn-yellow {
    background-color: #FFE500;
}
button.neo-btn-yellow:hover {
    background-color: #F2D800;
}

button.neo-btn-cyan {
    background-color: #40C4FF;
}
button.neo-btn-cyan:hover {
    background-color: #28B8F8;
}

button.neo-btn-mint {
    background-color: #69F0AE;
}
button.neo-btn-mint:hover {
    background-color: #4EE59C;
}

button.neo-btn-coral {
    background-color: #FF5252;
    color: #000000;
}
button.neo-btn-coral:hover {
    background-color: #F03E3E;
}

button.neo-btn-magenta {
    background-color: #FF4D8D;
    color: #000000;
}
button.neo-btn-magenta:hover {
    background-color: #EE3B7C;
}

button.neo-btn-lavender {
    background-color: #D8B4FE;
}
button.neo-btn-lavender:hover {
    background-color: #C79BFA;
}

button.neo-btn-orange {
    background-color: #FF9E40;
}

button.neo-tab {
    background-image: none;
    background-color: #F3EFE4;
    color: #000000;
    border: 2px solid #000000;
    border-radius: 3px;
    box-shadow: 2px 2px 0px #000000;
    font-weight: 900;
    font-size: 12px;
    letter-spacing: 0.5px;
    padding: 6px 14px;
}

button.neo-tab:hover {
    background-color: #FFFFFF;
}

button.neo-tab-active {
    background-color: #FFE500;
    box-shadow: 3px 3px 0px #000000;
}

button.neo-chip {
    background-image: none;
    background-color: #FFFFFF;
    color: #000000;
    border: 2px solid #000000;
    border-radius: 3px;
    box-shadow: 2px 2px 0px #000000;
    font-weight: 800;
    font-size: 11px;
    padding: 4px 10px;
    min-height: 24px;
}

button.neo-chip-active-yellow {
    background-color: #FFE500;
}

button.neo-chip-active-magenta {
    background-color: #FF4D8D;
}

button.neo-chip-active-cyan {
    background-color: #40C4FF;
}

.neo-badge {
    border: 2px solid #000000;
    border-radius: 3px;
    font-weight: 900;
    font-size: 10px;
    letter-spacing: 0.4px;
    padding: 2px 7px;
    color: #000000;
    background-color: #F3EFE4;
}

.neo-badge-yellow { background-color: #FFE500; }
.neo-badge-coral { background-color: #FF5252; }
.neo-badge-magenta { background-color: #FF4D8D; }
.neo-badge-mint { background-color: #69F0AE; }
.neo-badge-cyan { background-color: #40C4FF; }
.neo-badge-lavender { background-color: #D8B4FE; }
.neo-badge-orange { background-color: #FF9E40; }
.neo-badge-muted { background-color: #F3EFE4; }

entry.neo-input, .neo-textview-frame {
    background-color: #FFFFFF;
    color: #000000;
    border: 2px solid #000000;
    border-radius: 3px;
    padding: 6px 8px;
}

textview.neo-textview, textview.neo-textview text {
    background-color: #FFFFFF;
    color: #000000;
    font-family: "JetBrains Mono", "Adwaita Mono", "DejaVu Sans Mono", monospace;
    font-size: 12px;
}

.neo-log-frame {
    background-color: #161616;
    border: 2px solid #000000;
    border-radius: 3px;
    padding: 8px;
}

textview.neo-log, textview.neo-log text {
    background-color: #161616;
    color: #69F0AE;
    font-family: "JetBrains Mono", "Adwaita Mono", "DejaVu Sans Mono", monospace;
    font-size: 11px;
}

progressbar.neo-progress trough {
    background-color: #F3EFE4;
    border: 2px solid #000000;
    border-radius: 3px;
    min-height: 14px;
}

progressbar.neo-progress progress {
    background-color: #40C4FF;
    border-radius: 1px;
    min-height: 10px;
}

progressbar.neo-progress-mint progress {
    background-color: #69F0AE;
}

progressbar.neo-progress-orange progress {
    background-color: #FF9E40;
}

progressbar.neo-progress-coral progress {
    background-color: #FF5252;
}

dropdown.neo-dropdown > button {
    background-image: none;
    background-color: #FFFFFF;
    color: #000000;
    border: 2px solid #000000;
    border-radius: 3px;
    box-shadow: 2px 2px 0px #000000;
    font-weight: 800;
    font-size: 12px;
    padding: 4px 10px;
}
"""


def install_theme() -> None:
    provider = Gtk.CssProvider()
    provider.load_from_string(NEO_BRUTAL_CSS)
    display = Gdk.Display.get_default()
    if display is not None:
        Gtk.StyleContext.add_provider_for_display(
            display,
            provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )


def make_badge(text: str, color_class: str = "neo-badge-muted") -> Gtk.Label:
    lbl = Gtk.Label(label=text)
    lbl.add_css_class("neo-badge")
    lbl.add_css_class(color_class)
    lbl.set_valign(Gtk.Align.CENTER)
    return lbl


def set_badge_color(label: Gtk.Label, color_class: str) -> None:
    for cls in (
        "neo-badge-yellow",
        "neo-badge-coral",
        "neo-badge-magenta",
        "neo-badge-mint",
        "neo-badge-cyan",
        "neo-badge-lavender",
        "neo-badge-orange",
        "neo-badge-muted",
    ):
        label.remove_css_class(cls)
    label.add_css_class(color_class)


def make_neo_button(
    label: str,
    color_class: str = "",
    on_click: Callable[[Gtk.Button], None] | None = None,
) -> Gtk.Button:
    btn = Gtk.Button(label=label)
    btn.add_css_class("neo-btn")
    if color_class:
        btn.add_css_class(color_class)
    if on_click is not None:
        btn.connect("clicked", on_click)
    return btn


def make_neo_card(spacing: int = 10, muted: bool = False) -> Gtk.Box:
    box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=spacing)
    box.add_css_class("neo-card-muted" if muted else "neo-card")
    return box


def render_app_icon_png(output_path: str | Path, size: int = 256) -> None:
    """Render a crisp Neo-Brutalist MYT-DLP icon using Cairo."""
    surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    ctx = cairo.Context(surface)

    s = float(size)
    margin = s * 0.08
    shadow = s * 0.06
    card_w = s - margin * 2 - shadow
    card_h = s - margin * 2 - shadow
    radius = s * 0.12

    def rounded_rect(x: float, y: float, w: float, h: float, r: float) -> None:
        ctx.new_sub_path()
        ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
        ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
        ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
        ctx.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
        ctx.close_path()

    # Hard offset shadow
    rounded_rect(margin + shadow, margin + shadow, card_w, card_h, radius)
    ctx.set_source_rgb(0.0, 0.0, 0.0)
    ctx.fill()

    # Main Neo-Brutalist yellow square
    rounded_rect(margin, margin, card_w, card_h, radius)
    ctx.set_source_rgb(1.0, 0.898, 0.0)  # #FFE500
    ctx.fill_preserve()
    ctx.set_line_width(s * 0.04)
    ctx.set_source_rgb(0.0, 0.0, 0.0)
    ctx.stroke()

    # Accent coral stripe on top-left
    cx = margin + card_w * 0.5
    cy = margin + card_h * 0.46

    # Bold downward download arrow
    stem_w = card_w * 0.22
    stem_h = card_h * 0.28
    head_w = card_w * 0.52
    head_h = card_h * 0.24

    # Arrow shadow
    ctx.save()
    ctx.translate(s * 0.025, s * 0.025)
    ctx.move_to(cx - stem_w / 2, cy - stem_h)
    ctx.line_to(cx + stem_w / 2, cy - stem_h)
    ctx.line_to(cx + stem_w / 2, cy)
    ctx.line_to(cx + head_w / 2, cy)
    ctx.line_to(cx, cy + head_h)
    ctx.line_to(cx - head_w / 2, cy)
    ctx.line_to(cx - stem_w / 2, cy)
    ctx.close_path()
    ctx.set_source_rgb(0.0, 0.0, 0.0)
    ctx.fill()
    ctx.restore()

    # Arrow fill (coral) + black stroke
    ctx.move_to(cx - stem_w / 2, cy - stem_h)
    ctx.line_to(cx + stem_w / 2, cy - stem_h)
    ctx.line_to(cx + stem_w / 2, cy)
    ctx.line_to(cx + head_w / 2, cy)
    ctx.line_to(cx, cy + head_h)
    ctx.line_to(cx - head_w / 2, cy)
    ctx.line_to(cx - stem_w / 2, cy)
    ctx.close_path()
    ctx.set_source_rgb(1.0, 0.322, 0.322)  # #FF5252
    ctx.fill_preserve()
    ctx.set_line_width(s * 0.03)
    ctx.set_source_rgb(0.0, 0.0, 0.0)
    ctx.stroke()

    # Bottom cyan tray bar
    bar_w = card_w * 0.62
    bar_h = card_h * 0.11
    bar_x = cx - bar_w / 2
    bar_y = margin + card_h * 0.76
    ctx.rectangle(bar_x, bar_y, bar_w, bar_h)
    ctx.set_source_rgb(0.251, 0.769, 1.0)  # #40C4FF
    ctx.fill_preserve()
    ctx.set_line_width(s * 0.028)
    ctx.set_source_rgb(0.0, 0.0, 0.0)
    ctx.stroke()

    Path(output_path).parent.mkdir(parents=True, exist_ok=True)
    surface.write_to_png(str(output_path))

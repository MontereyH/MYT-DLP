"""Queue view: stats bar, download cards, progress bars, file manager reveal, logs."""

from __future__ import annotations

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gtk  # noqa: E402

from mytdlp_core.models.download_task import DownloadItem, DownloadStatusKind
from mytdlp_core.models.url_classification import SourceKind
from mytdlp_core.services.download_manager import DownloadManager

from .file_manager import open_folder, reveal_file
from .theme import make_badge, make_neo_button, make_neo_card


def _status_badge_class(status: DownloadStatusKind) -> str:
    return {
        DownloadStatusKind.QUEUED: "neo-badge-muted",
        DownloadStatusKind.FETCHING_INFO: "neo-badge-lavender",
        DownloadStatusKind.DOWNLOADING: "neo-badge-cyan",
        DownloadStatusKind.CONVERTING: "neo-badge-orange",
        DownloadStatusKind.COMPLETED: "neo-badge-mint",
        DownloadStatusKind.FAILED: "neo-badge-coral",
        DownloadStatusKind.CANCELLED: "neo-badge-muted",
    }[status]


def _progress_bar_class(status: DownloadStatusKind) -> str:
    if status is DownloadStatusKind.COMPLETED:
        return "neo-progress-mint"
    if status is DownloadStatusKind.CONVERTING:
        return "neo-progress-orange"
    if status is DownloadStatusKind.FAILED:
        return "neo-progress-coral"
    return ""


class QueueView(Gtk.ScrolledWindow):
    def __init__(self, download_manager: DownloadManager) -> None:
        super().__init__()
        self.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.set_vexpand(True)

        self._download_manager = download_manager

        container = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=14)
        container.set_margin_top(16)
        container.set_margin_bottom(20)
        container.set_margin_start(18)
        container.set_margin_end(18)
        self.set_child(container)

        # Stats & Bulk Actions Card
        stats_card = make_neo_card(spacing=8)
        stats_row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)

        self._badge_active = make_badge("ACTIVE: 0", "neo-badge-cyan")
        self._badge_queued = make_badge("QUEUED: 0", "neo-badge-muted")
        self._badge_done = make_badge("DONE: 0", "neo-badge-mint")
        self._badge_failed = make_badge("FAILED: 0", "neo-badge-coral")

        stats_row.append(self._badge_active)
        stats_row.append(self._badge_queued)
        stats_row.append(self._badge_done)
        stats_row.append(self._badge_failed)

        spacer = Gtk.Box()
        spacer.set_hexpand(True)
        stats_row.append(spacer)

        self._btn_clear_done = make_neo_button(
            "CLEAR DONE", "", lambda _b: self._download_manager.clear_completed()
        )
        self._btn_cancel_all = make_neo_button(
            "CANCEL ALL", "neo-btn-coral", lambda _b: self._download_manager.cancel_all()
        )
        stats_row.append(self._btn_clear_done)
        stats_row.append(self._btn_cancel_all)
        stats_card.append(stats_row)
        container.append(stats_card)

        # Items container
        self._items_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        container.append(self._items_box)

        self.refresh()

    def _clear_box(self, box: Gtk.Box) -> None:
        child = box.get_first_child()
        while child is not None:
            nxt = child.get_next_sibling()
            box.remove(child)
            child = nxt

    def _toggle_log(self, item: DownloadItem) -> None:
        item.is_log_expanded = not item.is_log_expanded
        self.refresh()

    def _build_item_card(self, item: DownloadItem) -> Gtk.Box:
        card = make_neo_card(spacing=8)

        # Header row: Title + Status badge
        hdr = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        title_lbl = Gtk.Label(label=item.title)
        title_lbl.add_css_class("neo-section-title")
        title_lbl.set_hexpand(True)
        title_lbl.set_xalign(0)
        title_lbl.set_ellipsize(3)
        hdr.append(title_lbl)
        hdr.append(make_badge(item.status_label, _status_badge_class(item.status)))
        card.append(hdr)

        # Badges row
        badges = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        src_cls = (
            "neo-badge-magenta"
            if item.source_kind is SourceKind.YOUTUBE_MUSIC
            else ("neo-badge-coral" if item.source_kind is SourceKind.YOUTUBE else "neo-badge-cyan")
        )
        badges.append(make_badge(item.source_kind.badge_label, src_cls))
        badges.append(make_badge(item.format_badge, "neo-badge-yellow"))
        if item.quality_badge:
            badges.append(make_badge(item.quality_badge, "neo-badge-lavender"))
        if item.batch_folder_name:
            batch_btn = make_neo_button(
                f"FOLDER: {item.batch_folder_name}",
                "neo-btn-lavender",
                lambda _b, d=item.destination_folder: open_folder(d),
            )
            badges.append(batch_btn)
        card.append(badges)

        # Progress bar + metrics
        pbar = Gtk.ProgressBar()
        pbar.add_css_class("neo-progress")
        extra_cls = _progress_bar_class(item.status)
        if extra_cls:
            pbar.add_css_class(extra_cls)
        pbar.set_fraction(item.progress)
        card.append(pbar)

        meta_parts = [item.progress_percent_text]
        if item.speed_text:
            meta_parts.append(item.speed_text)
        if item.eta_text:
            meta_parts.append(f"ETA {item.eta_text}")
        if item.total_size_text:
            meta_parts.append(item.total_size_text)
        meta_lbl = Gtk.Label(label="  •  ".join(meta_parts))
        meta_lbl.add_css_class("neo-muted")
        meta_lbl.set_xalign(0)
        card.append(meta_lbl)

        # Failure reason if failed
        if item.failure_reason:
            err_lbl = Gtk.Label(label=f"Error: {item.failure_reason}")
            err_lbl.set_xalign(0)
            err_lbl.set_wrap(True)
            err_lbl.add_css_class("neo-banner-error")
            card.append(err_lbl)

        # Action buttons row
        actions = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        if item.is_completed:
            if item.output_file_path:
                actions.append(
                    make_neo_button(
                        "SHOW IN FILES",
                        "neo-btn-mint",
                        lambda _b, p=item.output_file_path: reveal_file(p),
                    )
                )
            actions.append(
                make_neo_button(
                    "OPEN FOLDER",
                    "neo-btn-cyan",
                    lambda _b, d=item.destination_folder: open_folder(d),
                )
            )
        if item.is_retryable:
            actions.append(
                make_neo_button(
                    "RETRY",
                    "neo-btn-yellow",
                    lambda _b, iid=item.id: self._download_manager.retry(iid),
                )
            )
        if not item.is_terminal:
            actions.append(
                make_neo_button(
                    "CANCEL",
                    "neo-btn-coral",
                    lambda _b, iid=item.id: self._download_manager.cancel(iid),
                )
            )

        actions.append(
            make_neo_button(
                "HIDE LOG" if item.is_log_expanded else "LOG",
                "",
                lambda _b, it=item: self._toggle_log(it),
            )
        )

        spacer = Gtk.Box()
        spacer.set_hexpand(True)
        actions.append(spacer)

        actions.append(
            make_neo_button(
                "REMOVE",
                "",
                lambda _b, iid=item.id: self._download_manager.remove(iid),
            )
        )
        card.append(actions)

        # Expandable Log View
        if item.is_log_expanded:
            log_frame = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            log_frame.add_css_class("neo-log-frame")
            tv = Gtk.TextView()
            tv.add_css_class("neo-log")
            tv.set_editable(False)
            tv.set_cursor_visible(False)
            tv.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
            tv.get_buffer().set_text(item.log_text)
            scroll = Gtk.ScrolledWindow()
            scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
            scroll.set_min_content_height(100)
            scroll.set_max_content_height(200)
            scroll.set_child(tv)
            log_frame.append(scroll)
            card.append(log_frame)

        return card

    def refresh(self) -> None:
        dm = self._download_manager
        self._badge_active.set_label(f"ACTIVE: {dm.active_count}")
        self._badge_queued.set_label(f"QUEUED: {dm.queued_count}")
        self._badge_done.set_label(f"DONE: {dm.completed_count}")
        self._badge_failed.set_label(f"FAILED: {dm.failed_count}")

        self._btn_clear_done.set_sensitive(dm.has_finished_items)
        self._btn_cancel_all.set_sensitive(dm.active_count > 0 or dm.queued_count > 0)

        self._clear_box(self._items_box)
        if not dm.items:
            empty_card = make_neo_card(spacing=6, muted=True)
            t = Gtk.Label(label="QUEUE IS EMPTY")
            t.add_css_class("neo-section-title")
            t.set_xalign(0)
            sub = Gtk.Label(label="Paste a YouTube or YouTube Music link in DOWNLOAD or BATCH to get started.")
            sub.add_css_class("neo-muted")
            sub.set_xalign(0)
            empty_card.append(t)
            empty_card.append(sub)
            self._items_box.append(empty_card)
            return

        for item in dm.items:
            self._items_box.append(self._build_item_card(item))

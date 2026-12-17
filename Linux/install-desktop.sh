#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAUNCHER="$SCRIPT_DIR/myt-dlp"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
BIN_DIR="$HOME/.local/bin"

chmod +x "$LAUNCHER" "$SCRIPT_DIR/scripts/generate_icon.py"

mkdir -p "$ICON_DIR" "$APP_DIR" "$BIN_DIR"

python3 "$SCRIPT_DIR/scripts/generate_icon.py" "$ICON_DIR/myt-dlp.png"
python3 "$SCRIPT_DIR/scripts/generate_icon.py" "$SCRIPT_DIR/assets/myt-dlp.png"

ln -sf "$LAUNCHER" "$BIN_DIR/myt-dlp"

cat > "$APP_DIR/myt-dlp.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=MYT-DLP
GenericName=YouTube & YT Music Downloader
Comment=Neo-Brutalist desktop GUI wrapper for yt-dlp, ffmpeg, and deno
Exec=$LAUNCHER %u
Icon=myt-dlp
Terminal=false
Categories=AudioVideo;Network;Utility;
StartupWMClass=com.mytdlp.desktop
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
fi

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor" >/dev/null 2>&1 || true
fi

echo "Installed MYT-DLP desktop entry: $APP_DIR/myt-dlp.desktop"
echo "Installed MYT-DLP icon: $ICON_DIR/myt-dlp.png"
echo "Linked CLI launcher: $BIN_DIR/myt-dlp"

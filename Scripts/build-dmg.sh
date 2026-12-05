#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="MYT-DLP"
APP_VERSION="1.0"
VOL_NAME="${APP_NAME} v${APP_VERSION}"
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"
FINAL_DMG="$ROOT_DIR/dist/${APP_NAME}-v${APP_VERSION}.dmg"

if [[ ! -d "$APP_BUNDLE" || "${1:-}" == "--rebuild" ]]; then
  "$ROOT_DIR/Scripts/build-app.sh"
fi

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "Error: app bundle not found at $APP_BUNDLE" >&2
  exit 1
fi

WORK_BASE="${TMPDIR:-/tmp}"
WORK_DIR="$(mktemp -d "${WORK_BASE%/}/mytdlp-dmg.XXXXXX")"
STAGING_DIR="$WORK_DIR/staging"
RW_DMG="$WORK_DIR/${APP_NAME}-rw.dmg"
MOUNT_DIR=""
DEVICE=""

cleanup() {
  set +e
  if [[ -n "$DEVICE" ]]; then
    hdiutil detach "$DEVICE" -quiet 2>/dev/null || hdiutil detach -force "$DEVICE" -quiet 2>/dev/null
  fi
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

mkdir -p "$STAGING_DIR/.background" "$ROOT_DIR/dist"

echo "Staging ${APP_NAME}.app and Applications shortcut..."
ditto "$APP_BUNDLE" "$STAGING_DIR/${APP_NAME}.app"
ln -s /Applications "$STAGING_DIR/Applications"

if [[ -f "$APP_BUNDLE/Contents/Resources/AppIcon.icns" ]]; then
  cp "$APP_BUNDLE/Contents/Resources/AppIcon.icns" "$STAGING_DIR/.VolumeIcon.icns"
fi

echo "Generating Neo-Brutalist Retina DMG background..."
swift "$ROOT_DIR/Scripts/generate-dmg-bg.swift" "$STAGING_DIR/.background/dmg-bg.tiff"

echo "Creating temporary read-write DMG..."
rm -f "$FINAL_DMG"
hdiutil create \
  -volname "$VOL_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDRW \
  -fs HFS+ \
  -size 80m \
  "$RW_DMG" >/dev/null

echo "Mounting DMG to configure Finder window layout..."
ATTACH_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG")"
DEVICE="$(printf '%s\n' "$ATTACH_OUT" | awk '/^\/dev\// {print $1; exit}')"
MOUNT_DIR="$(printf '%s\n' "$ATTACH_OUT" | awk -F'\t' '/\/Volumes\// {print $NF; exit}')"

if [[ -z "$DEVICE" || -z "$MOUNT_DIR" ]]; then
  echo "Error: failed to determine attached DMG device/mount path:" >&2
  printf '%s\n' "$ATTACH_OUT" >&2
  exit 1
fi

if [[ -f "$MOUNT_DIR/.VolumeIcon.icns" ]] && command -v SetFile >/dev/null 2>&1; then
  SetFile -a C "$MOUNT_DIR" || true
fi

echo "Applying Neo-Brutalist Finder view options..."
osascript <<EOF
tell application "Finder"
  tell disk "$VOL_NAME"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set the bounds of container window to {160, 120, 820, 588}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background picture of viewOptions to file ".background:dmg-bg.tiff"
    set position of item "${APP_NAME}.app" of container window to {170, 235}
    set position of item "Applications" of container window to {490, 235}
    close
    open
    update without registering applications
    delay 2
    close
  end tell
end tell
EOF

sync
hdiutil detach "$DEVICE" -quiet
DEVICE=""

echo "Compressing final DMG at $FINAL_DMG..."
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$FINAL_DMG" >/dev/null

echo "Verifying DMG..."
hdiutil verify "$FINAL_DMG"

echo "Done! Installer DMG created at: $FINAL_DMG"

#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/SkyTTS.app"
ICNS="$APP/Contents/Resources/AppIcon.icns"
PLIST="$APP/Contents/Info.plist"
SOURCE="$ROOT/Resources/AppIcon/SkyTTS-1024.png"

fail() {
  echo "Icon verification failed: $1" >&2
  exit 1
}

[[ -f "$ROOT/Scripts/render-icon.swift" ]] || fail "missing icon source renderer"
[[ -f "$SOURCE" ]] || fail "missing 1024px source PNG"
[[ -f "$ROOT/Resources/AppIcon.icns" ]] || fail "missing Resources/AppIcon.icns"
[[ -d "$APP" ]] || fail "missing dist/SkyTTS.app"
[[ -f "$ICNS" ]] || fail "app bundle is missing AppIcon.icns"
[[ -f "$PLIST" ]] || fail "app bundle is missing Info.plist"

ICON_FILE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$PLIST")"
[[ "$ICON_FILE" == "AppIcon" ]] || fail "CFBundleIconFile is '$ICON_FILE', expected AppIcon"

WIDTH="$(sips -g pixelWidth "$SOURCE" | awk '/pixelWidth/ {print $2}')"
HEIGHT="$(sips -g pixelHeight "$SOURCE" | awk '/pixelHeight/ {print $2}')"
[[ "$WIDTH" == "1024" && "$HEIGHT" == "1024" ]] || fail "source PNG is ${WIDTH}x${HEIGHT}, expected 1024x1024"

TMP_ICONSET="$(mktemp -d "$ROOT/.tmp-icon-verify.XXXXXX")"
cleanup() { rm -rf "$TMP_ICONSET"; }
trap cleanup EXIT

iconutil -c iconset "$ICNS" -o "$TMP_ICONSET/AppIcon.iconset"
[[ -f "$TMP_ICONSET/AppIcon.iconset/icon_512x512@2x.png" ]] || fail "bundled icns is missing 1024px representation"

# Temporary Skydive reference art must not ship inside the app bundle.
if find "$APP" -iname '*skydive*' | grep -q .; then
  fail "app bundle contains Skydive reference files"
fi

echo "Icon integration verified:"
echo "  source: $SOURCE"
echo "  bundle icon: $ICNS"
echo "  CFBundleIconFile: $ICON_FILE"

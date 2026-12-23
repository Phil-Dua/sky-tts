#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CONFIG="${1:-debug}"
swift build -c "$CONFIG"

# Reuse the existing icon assets. Do not regenerate or delete the local
# iconset or preview files during an app build.
if [[ ! -f "$ROOT/Resources/AppIcon.icns" ]]; then
  echo "Missing $ROOT/Resources/AppIcon.icns. Run ./Scripts/build-icon.sh first." >&2
  exit 1
fi

BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
APP="$ROOT/dist/SkyTTS.app"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/SkyTTS" "$APP/Contents/MacOS/SkyTTS"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

# Ad-hoc sign with the bundle identifier so TCC has a stable client name.
# The designated requirement is still the binary cdhash, so a rebuild can
# require the user to re-enable the current SkyTTS.app. This does not grant
# permission or change system settings.
if command -v codesign >/dev/null 2>&1; then
  codesign --force --sign - --identifier local.skytts.app "$APP" >/dev/null
fi

echo "Built $APP"

#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/SkyTTS.app"

if [[ ! -d "$APP" ]]; then
  echo "Missing $APP. Run ./Scripts/build-app.sh first." >&2
  exit 1
fi

echo "Bundle path: $APP"
echo "Bundle identifier: $(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP/Contents/Info.plist")"
echo
echo "=== codesign ==="
codesign -dv --verbose=4 "$APP" 2>&1
echo
echo "=== designated requirement ==="
codesign -d -r- "$APP" 2>&1
echo
echo "=== verify ==="
codesign --verify --verbose=2 "$APP" 2>&1
echo
echo "This script does not check, grant, or reset Screen Recording permission."
echo "Ad-hoc signatures use a cdhash designated requirement, so TCC can treat each rebuild as a new client."

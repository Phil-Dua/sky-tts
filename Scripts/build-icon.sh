#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC_PNG="$ROOT/Resources/AppIcon/SkyTTS-1024.png"
ICONSET="$ROOT/Resources/AppIcon/SkyTTS.iconset"
ICNS="$ROOT/Resources/AppIcon.icns"

mkdir -p "$ROOT/Resources/AppIcon"
swift "$ROOT/Scripts/render-icon.swift" "$SRC_PNG"

# Keep the existing iconset directory and overwrite sizes in place.
mkdir -p "$ICONSET"

make_size() {
  local pixels="$1"
  local name="$2"
  sips -z "$pixels" "$pixels" "$SRC_PNG" --out "$ICONSET/$name" >/dev/null
}

make_size 16 icon_16x16.png
make_size 32 icon_16x16@2x.png
make_size 32 icon_32x32.png
make_size 64 icon_32x32@2x.png
make_size 128 icon_128x128.png
make_size 256 icon_128x128@2x.png
make_size 256 icon_256x256.png
make_size 512 icon_256x256@2x.png
make_size 512 icon_512x512.png
make_size 1024 icon_512x512@2x.png

iconutil -c icns "$ICONSET" -o "$ICNS"
echo "Built $ICNS"

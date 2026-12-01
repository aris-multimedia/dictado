#!/usr/bin/env bash
# Renders the portfolio/README images from the app's real SwiftUI views
# (demo data only) and regenerates the app icon.
#
#   scripts/render-assets.sh            # needs build/Dictado.app (scripts/build-app.sh)
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="docs/portfolio/img"
BIN="build/Dictado.app/Contents/MacOS/Dictado"
[[ -x "$BIN" ]] || { echo "Build the app first: scripts/build-app.sh" >&2; exit 1; }

"$BIN" --render-assets "$OUT"
iconutil -c icns "$OUT/AppIcon.iconset" -o Resources/AppIcon.icns
rm -rf "$OUT/AppIcon.iconset"
echo "Icon: Resources/AppIcon.icns"

#!/usr/bin/env bash
# Builds Dictado.app from the Swift package and signs it.
#
# Signing identity, in order of preference:
#   1. $CODESIGN_IDENTITY if set
#   2. an "Apple Development" certificate (free Apple ID added in Xcode)
#   3. "Dictado Local Signing", the self-signed one from scripts/setup-signing.sh
#   4. ad-hoc ("-"): works, but macOS forgets the Accessibility permission after each rebuild
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"
APP="build/Dictado.app"

swift build -c "$CONFIG" --product Dictado
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Dictado" "$APP/Contents/MacOS/Dictado"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Title font (SIL OFL) and the author logo for the About section.
mkdir -p "$APP/Contents/Resources/Fonts"
cp Resources/Fonts/*.ttf Resources/Fonts/*-OFL.txt "$APP/Contents/Resources/Fonts/"
cp Resources/ArisLogo.svg "$APP/Contents/Resources/ArisLogo.svg"
if [[ -f Resources/AppIcon.icns ]]; then
  cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
# Resource bundles of the dependencies. MLX needs its Metal shaders
# (mlx-swift_Cmlx.bundle/…/default.metallib) and looks for them in Resources.
# Building them requires Xcode's Metal Toolchain:
#   xcodebuild -downloadComponent MetalToolchain
for bundle in "$BIN_DIR"/*.bundle; do
  [[ -e "$bundle" ]] && cp -R "$bundle" "$APP/Contents/Resources/"
done
if ! find "$APP/Contents/Resources" -name default.metallib | grep -q .; then
  echo "error: MLX Metal shaders missing (install the Metal Toolchain, see above)" >&2
  exit 1
fi

IDENTITY="${CODESIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development|Developer ID Application/ {print $2; exit}')}"

# Local self-signed certificate created by scripts/setup-signing.sh.
LOCAL_KEYCHAIN="$HOME/Library/Keychains/dictado-dev.keychain-db"
if [[ -z "$IDENTITY" && -f "$LOCAL_KEYCHAIN" ]]; then
  if PASS="$(security find-generic-password -s dictado-dev-keychain -w 2>/dev/null)"; then
    security unlock-keychain -p "$PASS" "$LOCAL_KEYCHAIN"
    IDENTITY="Dictado Local Signing"
  fi
fi
IDENTITY="${IDENTITY:--}"
echo "Signing with: $IDENTITY"
codesign --force --options runtime --timestamp=none \
  --entitlements Resources/Dictado.entitlements \
  --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Built $APP"

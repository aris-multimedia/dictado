#!/usr/bin/env bash
# Packages build/Dictado.app into a drag-to-install DMG in dist/.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT

cp -R build/Dictado.app "$STAGING/"
ln -s /Applications "$STAGING/Applications"
mkdir -p dist
hdiutil create -volname "Dictado" -srcfolder "$STAGING" -ov -format UDZO "dist/Dictado-$VERSION.dmg"
(cd dist && shasum -a 256 "Dictado-$VERSION.dmg" | tee "Dictado-$VERSION.dmg.sha256")

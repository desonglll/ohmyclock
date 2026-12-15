#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-v1.0.0}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ohmyclock"
APP_BUNDLE="$ROOT_DIR/build/${APP_NAME}.app"
RELEASE_DIR="$ROOT_DIR/build/release"
STAGING_DIR="$ROOT_DIR/build/dmg_staging"

ZIP_NAME="${APP_NAME}-${VERSION}-macos-arm64.zip"
DMG_NAME="${APP_NAME}-${VERSION}-macos-arm64.dmg"

"$ROOT_DIR/scripts/build_app.sh"

rm -rf "$RELEASE_DIR" "$STAGING_DIR"
mkdir -p "$RELEASE_DIR" "$STAGING_DIR"

echo "Creating ${ZIP_NAME}..."
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$RELEASE_DIR/$ZIP_NAME"

echo "Creating ${DMG_NAME}..."
cp -R "$APP_BUNDLE" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$RELEASE_DIR/$DMG_NAME" >/dev/null

rm -rf "$STAGING_DIR"

echo "Generating SHA256SUMS.txt..."
(
  cd "$RELEASE_DIR"
  shasum -a 256 "$DMG_NAME" "$ZIP_NAME" > SHA256SUMS.txt
)

echo "Release artifacts ready in: $RELEASE_DIR"
ls -lh "$RELEASE_DIR"
cat "$RELEASE_DIR/SHA256SUMS.txt"

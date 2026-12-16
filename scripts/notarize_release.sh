#!/usr/bin/env bash
set -euo pipefail

# Standardized Apple Notarization + Stapling script using `xcrun notarytool` keychain profiles.
# One-time setup:
#   xcrun notarytool store-credentials "ohmyclock-notary" \
#     --apple-id "YOUR_APPLE_ID" \
#     --team-id "YOUR_TEAM_ID" \
#     --password "APP_SPECIFIC_PASSWORD"
#
# Usage:
#   SIGNING_IDENTITY="Developer ID Application: Your Name (YOUR_TEAM_ID)" \
#   NOTARY_PROFILE="ohmyclock-notary" \
#   ./scripts/notarize_release.sh v1.2.0

VERSION="${1:-v1.2.0}"
NOTARY_PROFILE="${NOTARY_PROFILE:-ohmyclock-notary}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RELEASE_DIR="$ROOT_DIR/build/release"
DMG_PATH="$RELEASE_DIR/ohmyclock-${VERSION}-macos-arm64.dmg"
ZIP_PATH="$RELEASE_DIR/ohmyclock-${VERSION}-macos-arm64.zip"
APP_BUNDLE="$ROOT_DIR/build/ohmyclock.app"

if [[ -z "${SIGNING_IDENTITY:-}" || "${SIGNING_IDENTITY}" == "-" ]]; then
  echo "Error: SIGNING_IDENTITY must be set to a Developer ID Application certificate." >&2
  exit 1
fi

"$ROOT_DIR/scripts/build_release.sh" "$VERSION"

echo "Submitting DMG to Apple Notary Service (profile: ${NOTARY_PROFILE})..."
xcrun notarytool submit "$DMG_PATH" \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait

echo "Stapling notarization ticket to DMG and App..."
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"

# Re-notarize & staple standalone .app and repackage ZIP so ZIP users also get stapled ticket
xcrun notarytool submit "$ZIP_PATH" \
  --keychain-profile "$NOTARY_PROFILE" \
  --wait
xcrun stapler staple "$APP_BUNDLE"
xcrun stapler validate "$APP_BUNDLE"

rm -f "$ZIP_PATH"
ditto -c -k --sequesterRsrc --keepParent "$APP_BUNDLE" "$ZIP_PATH"

(
  cd "$RELEASE_DIR"
  shasum -a 256 "$(basename "$DMG_PATH")" "$(basename "$ZIP_PATH")" > SHA256SUMS.txt
)

echo "Notarization and stapling complete!"
spctl --assess --type open --context context:primary-signature -v "$DMG_PATH" || true
cat "$RELEASE_DIR/SHA256SUMS.txt"

#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ohmyclock"
BUNDLE_DIR="$ROOT_DIR/build/${APP_NAME}.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICON_PATH="$ROOT_DIR/Assets/AppIcon.icns"

if [[ ! -f "$ICON_PATH" && -f "$ROOT_DIR/scripts/generate_icon.swift" ]]; then
  echo "Generating AppIcon.icns..."
  swift "$ROOT_DIR/scripts/generate_icon.swift" "$ROOT_DIR/Assets"
fi

echo "Building ${APP_NAME} & ohmyclock-cli (release)..."
cd "$ROOT_DIR"
swift build -c release --product "$APP_NAME"
swift build -c release --product "ohmyclock-cli"

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="${BIN_DIR}/${APP_NAME}"
CLI_BIN_PATH="${BIN_DIR}/ohmyclock-cli"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "Error: compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

rm -rf "$BUNDLE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"

if [[ -f "$CLI_BIN_PATH" ]]; then
  cp "$CLI_BIN_PATH" "$MACOS_DIR/ohmyclock-cli"
  chmod +x "$MACOS_DIR/ohmyclock-cli"
fi

# Bundle SwiftPM resource bundles (e.g. localized .lproj strings) into Contents/Resources
for bundle in "$BIN_DIR"/*.bundle; do
  if [[ -d "$bundle" ]]; then
    cp -R "$bundle" "$RESOURCES_DIR/"
  fi
done

if [[ -f "$ICON_PATH" ]]; then
  cp "$ICON_PATH" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh-Hans</string>
    <key>CFBundleDisplayName</key>
    <string>ohmyclock</string>
    <key>CFBundleExecutable</key>
    <string>ohmyclock</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.ohmyclock.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>ohmyclock</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.3.3</string>
    <key>CFBundleVersion</key>
    <string>10</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.ohmyclock.app.url</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>ohmyclock</string>
            </array>
        </dict>
    </array>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSAudioCaptureUsageDescription</key>
    <string>ohmyclock reads local system audio levels in real time to drive ambient StandBy light effects. No audio is ever recorded, stored, or transmitted.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
</dict>
</plist>
PLIST

SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
if command -v codesign >/dev/null 2>&1; then
  if [[ "$SIGNING_IDENTITY" == "-" ]]; then
    codesign --force --deep --sign - "$BUNDLE_DIR" >/dev/null 2>&1 || true
  else
    echo "Signing app & CLI helper with identity: ${SIGNING_IDENTITY}"
    if [[ -f "$MACOS_DIR/ohmyclock-cli" ]]; then
      codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$MACOS_DIR/ohmyclock-cli"
    fi
    codesign --force --deep --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$BUNDLE_DIR"
  fi
fi

touch "$BUNDLE_DIR"
echo "Successfully built: $BUNDLE_DIR"

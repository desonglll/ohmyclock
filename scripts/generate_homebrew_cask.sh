#!/usr/bin/env bash
set -euo pipefail

# Generates a standard Homebrew Cask definition (`Casks/ohmyclock.rb`) for publishing to a tap repo
# such as `desonglll/homebrew-tap` (`brew install --cask desonglll/tap/ohmyclock`).

VERSION="${1:-1.2.0}"
VERSION_NO_V="${VERSION#v}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DMG_PATH="$ROOT_DIR/build/release/ohmyclock-v${VERSION_NO_V}-macos-arm64.dmg"
OUT_FILE="$ROOT_DIR/Casks/ohmyclock.rb"

SHA256="REPLACE_WITH_RELEASE_DMG_SHA256"
if [[ -f "$DMG_PATH" ]]; then
  SHA256="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"
fi

mkdir -p "$(dirname "$OUT_FILE")"

cat > "$OUT_FILE" << RUBY
cask "ohmyclock" do
  version "${VERSION_NO_V}"
  sha256 "${SHA256}"

  url "https://github.com/desonglll/ohmyclock/releases/download/v#{version}/ohmyclock-v#{version}-macos-arm64.dmg"
  name "ohmyclock"
  desc "StandBy-inspired floating clock with KeyCastr and typing analytics"
  homepage "https://github.com/desonglll/ohmyclock"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "ohmyclock.app"
  binary "#{appdir}/ohmyclock.app/Contents/MacOS/ohmyclock-cli", target: "ohmyclock"

  zap trash: [
    "~/Library/Application Support/ohmyclock",
    "~/Library/Preferences/com.ohmyclock.app.plist",
  ]
end
RUBY

echo "Generated Homebrew Cask: $OUT_FILE (sha256: $SHA256)"

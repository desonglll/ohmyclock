cask "ohmyclock" do
  version "1.2.0"
  sha256 "015a9613e0f0916e2c8285a68d378b650e1967767043909144eb391bcb493d64"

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

  zap trash: [
    "~/Library/Application Support/ohmyclock",
    "~/Library/Preferences/com.ohmyclock.app.plist",
  ]
end

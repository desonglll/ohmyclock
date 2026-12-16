cask "ohmyclock" do
  version "1.2.3"
  sha256 "15d01aabc84a57197e190d85ebbd191f0ac70e0946345538de6e6cd4221bdf75"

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

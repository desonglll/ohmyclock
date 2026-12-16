cask "ohmyclock" do
  version "1.3.3"
  sha256 "fb027bae6592bbd370a2b7439141b480d538cbab6786debad004f719aea30bb6"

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

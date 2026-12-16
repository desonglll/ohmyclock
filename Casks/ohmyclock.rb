cask "ohmyclock" do
  version "1.2.2"
  sha256 "3ae99ea4999e206ad265cba9c3ba4100db6ce7006b11d37adcb4cdf241e8768b"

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

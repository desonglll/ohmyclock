cask "ohmyclock" do
  version "1.3.1"
  sha256 "34e852c41179501b69055639b3a9eb8aeb0df3cb87bacaec25a8da588cdadf7c"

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

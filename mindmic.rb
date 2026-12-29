cask "mindmic" do
  version "2.1.0"
  sha256 "b9be6d835078c1c60c85f3de21a0408d027fb3f24492eaacbc2f69dd266855bf"

  url "https://github.com/rohitctrl/mindmic.app/releases/download/v#{version}/MindMic-#{version}.dmg"
  name "Mindmic"
  desc "Voice dictation that types in any app"
  homepage "https://github.com/rohitctrl/mindmic.app"

  depends_on arch: :arm64
  depends_on macos: ">= :sonoma"

  app "MindMic.app"

  zap trash: [
    "~/Library/Application Support/com.rohitk.mindmic",
    "~/Library/Caches/com.rohitk.Mindmic",
    "~/Library/Preferences/com.rohitk.Mindmic.plist",
    "~/Library/WebKit/com.rohitk.mindmic",
  ]

  caveats <<~EOS
    Mindmic is not checked by Apple, so macOS stops it the first time:
    1. Open Mindmic. macOS says it could not verify it. Click Done, not Move to Trash.
    2. Open System Settings > Privacy & Security and click Open Anyway.

    Coming from version 2.0.5 or older? Grant Mindmic its permissions once more.
  EOS
end

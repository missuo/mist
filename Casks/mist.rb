cask "mist" do
  version "1.1.2"
  sha256 "063418ea6705d6b3ca39caa46eec2156703497c4973b69200f2e2a368d602324" # auto-updated by the release workflow

  url "https://github.com/missuo/mist/releases/download/v#{version}/Mist-#{version}.zip"
  name "Mist"
  desc "Native menu bar uploader for S3-compatible storage and S.EE"
  homepage "https://mist.ws/"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :sonoma

  app "Mist.app"
  binary "#{appdir}/Mist.app/Contents/MacOS/Mist", target: "mist"

  postflight do
    # Remove the legacy Automator service replaced by the Finder extension.
    require "fileutils"
    FileUtils.rm_rf(File.expand_path("~/Library/Services/Upload to Mist.workflow"))
  end

  uninstall quit: "nz.owo.Mist"

  zap trash: [
    "~/Library/Group Containers/group.nz.owo.Mist",
    "~/Library/Preferences/nz.owo.Mist.plist",
    "/tmp/mist-service.log",
  ]
end

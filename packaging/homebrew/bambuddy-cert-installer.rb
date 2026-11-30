cask "bambuddy-cert-installer" do
  version "0.1.0"
  sha256 "REPLACED_BY_THE_FIRST_RELEASE"

  url "https://github.com/fermium/bambuddy-cert-installer/releases/download/v#{version}/BambuddyCertInstaller-#{version}.zip"
  name "Bambuddy Cert Installer"
  desc "Menu bar app that adds Bambuddy's certificate to OrcaSlicer and Bambu Studio"
  homepage "https://github.com/fermium/bambuddy-cert-installer"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sequoia

  app "Bambuddy Cert Installer.app"

  uninstall quit: "com.fermium.bambuddy-cert-installer"

  # The backups hold the slicers' original files: removing them means Undo can't put a slicer back.
  zap trash: [
    "~/Library/Application Support/Bambuddy Cert Installer",
    "~/Library/Preferences/com.fermium.bambuddy-cert-installer.plist",
  ]
end

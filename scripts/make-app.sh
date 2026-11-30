#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
VERSION="${VERSION:-0.1.0}"
arch=()
[[ "${UNIVERSAL:-0}" == 1 ]] && arch=(--arch arm64 --arch x86_64)
swift build -c release --product BambuddyCertInstaller "${arch[@]}"
bin="$(swift build -c release "${arch[@]}" --show-bin-path)"
app="build/Bambuddy Cert Installer.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp LICENSE "$app/Contents/Resources/LICENSE"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp .build/checkouts/Sparkle/LICENSE "$app/Contents/Resources/LICENSE-Sparkle"
cp "$bin/BambuddyCertInstaller" "$app/Contents/MacOS/BambuddyCertInstaller"
install_name_tool -add_rpath @executable_path/../Frameworks "$app/Contents/MacOS/BambuddyCertInstaller"
ditto "$bin/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.fermium.bambuddy-cert-installer</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleName</key><string>Bambuddy Cert Installer</string>
  <key>CFBundleExecutable</key><string>BambuddyCertInstaller</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER:-1}</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 Fermium Ltd. MIT licence. Updates by Sparkle (MIT).</string>
  <key>SUFeedURL</key><string>https://fermium.ltd.uk/apps/bambuddy-cert-installer/appcast.xml</string>
  <key>SUPublicEDKey</key><string>c8UEwuKENoTpKpZyKHQodgQMl8og6BC6rhjMBaY8GkI=</string>
  <key>SUEnableAutomaticChecks</key><true/>
  <key>NSLocalNetworkUsageDescription</key><string>Bambuddy Cert Installer looks for Bambuddy on your network to read its certificate.</string>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
"${KIT_SCRIPTS:-.build/checkouts/fermium-kit/scripts}/sign-app.sh" "$app"
echo "built $app"

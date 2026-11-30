# Releasing Bambuddy Cert Installer

Push a tag `vX.Y.Z` on `main`. The release follows the kit's guide: https://github.com/Fermium/fermium-kit/blob/v0.4.2/docs/RELEASING.md

What is special here:

- The release is a zip of the app, with no DMG (`ARTIFACT=zip` in `packaging/release.conf`), built universal.
- `scripts/make-app.sh` writes its own Info.plist from `VERSION` and `BUILD_NUMBER`, so the workflow sets `stamp-plist: false`.
- The cask in `packaging/homebrew/bambuddy-cert-installer.rb` is bumped after the GitHub Release exists, and the release fails when `TAP_GITHUB_TOKEN` is missing.
- The release notes sent to fermium.ltd.uk are the link to the GitHub Release.
- The tests make throwaway certificates and a tiny signed app, and talk to fakes on loopback. The live tests stay off, since they need a real Bambuddy and real slicers.

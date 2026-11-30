# Releasing Bambuddy Cert Installer

Push a tag `vX.Y.Z` on `main`. `.github/workflows/release.yml` then builds on an Apple silicon runner, signs with the
Developer ID, notarises, publishes to fermium.ltd.uk and bumps the cask in Fermium/homebrew-tap.

## Signing and notarisation

Every release, and every CI build on this repo, is signed with **Developer ID Application: Fermium LTD (26GT67Z7CV)**
with the hardened runtime and a secure timestamp, then notarised by Apple and stapled. macOS opens it without a
warning and keeps its permissions across updates, because the signature stays the same.

The release ships a zip of the app, not a DMG:

1. `scripts/make-app.sh` builds the app; `scripts/sign-app.sh` signs it inside out (Sparkle's helpers, the
   framework, then the app).
2. `scripts/notarize.sh` sends the app to Apple's notary service and staples the ticket to it.
3. `scripts/verify-signature.sh` checks it the way Gatekeeper does (`codesign --verify`, `spctl -a -vv`,
   `stapler validate`), and the stapled app is zipped.

No entitlements are needed under the hardened runtime. The app runs `codesign` and `xattr` on the slicers as
separate tools, and macOS asks the user for App Management, which is a permission, not an entitlement.

### Secrets

Org secrets on Fermium, shared with the six Mac app repos (this repo is public, so it gets them):

| Secret | What |
| --- | --- |
| `DEVELOPER_ID_P12` | the Developer ID Application identity (certificate and key), a base64 .p12 |
| `DEVELOPER_ID_P12_PASSWORD` | its password |
| `NOTARY_KEY_P8` | App Store Connect API key for notarytool, base64 .p8 (key LK47Z2W726) |
| `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID` | that key's id and issuer |

Repo secret: `SPARKLE_ED_KEY`, this app's own EdDSA private key. It signs the update for Sparkle, which installs it
only when the signature matches `SUPublicEDKey` in Info.plist. The key also lives in Davide's login keychain
(Sparkle's `generate_keys --account bambuddy-cert-installer`).

`scripts/ci-keychain.sh` puts the identity into a throwaway keychain on the runner and removes it at the end. A
release without the secrets fails rather than ship an unsigned build; CI on a fork builds ad hoc instead.

### Locally

The identity and a notarytool profile called `fermium-notary` are in Davide's login keychain:

    SIGN_IDENTITY="Developer ID Application: Fermium LTD (26GT67Z7CV)" scripts/make-app.sh
    scripts/notarize.sh "build/Bambuddy Cert Installer.app"

Without `SIGN_IDENTITY`, builds are ad hoc signed, as before.

Launch a build from an agent or script with a clean environment, so it outlives the session that started it:

    env -i HOME=$HOME USER=$USER LOGNAME=$LOGNAME PATH=/usr/bin:/bin:/usr/sbin:/sbin TMPDIR=$TMPDIR /usr/bin/open -a "/Applications/Bambuddy Cert Installer.app"

### Renewing

The Developer ID certificate expires on 30 Dec 2027. Make a new one in the Apple Developer account (Fermium LTD),
export it from Keychain Access as a .p12 with a new password, and set `DEVELOPER_ID_P12` (base64) and
`DEVELOPER_ID_P12_PASSWORD` again with `gh secret set --org Fermium --visibility selected --repos ...`.

### Homebrew

The cask is `packaging/homebrew/bambuddy-cert-installer.rb`; the release copies it to the tap with the version and hash filled in.
Builds are notarised, so the cask no longer strips the quarantine flag.

#!/bin/bash
# Builds, signs and notarizes the DMG people download.
#
#   packaging/release.sh --dry-run        # unsigned, to check the layout on this Mac
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
#   NOTARY_PROFILE=your-profile packaging/release.sh
#
# Once per Mac, save the notary login in your keychain. It asks for an app-specific password from
# https://account.apple.com.
#
#   xcrun notarytool store-credentials your-profile --apple-id you@example.com --team-id TEAMID
#
# Nothing is uploaded except to Apple's notary service.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=/dev/null
source packaging/app.env

app="dist/$APP_NAME.app"
dmg="dist/$APP_NAME.dmg"
signed=true
if [[ "${1:-}" == "--dry-run" ]]; then
  signed=false
  unset SIGN_IDENTITY
else
  : "${SIGN_IDENTITY:?set SIGN_IDENTITY, or use --dry-run}" "${NOTARY_PROFILE:?set NOTARY_PROFILE, or use --dry-run}"
  [[ -z "$(git status --porcelain)" ]] || { echo "Commit your changes first: a release has to match a commit." >&2; exit 1; }
fi

mkdir -p dist
work="$(mktemp -d dist/release.XXXXXX)"
trap 'rm -rf "$work"' EXIT

# notarytool can end with status 0 for a rejected upload, so read what it says.
notarize() {
  packaging/again.sh xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait | tee "$work/notary.txt"
  grep -q 'status: Accepted' "$work/notary.txt" && return
  xcrun notarytool log "$(awk '/^ *id:/ {print $2; exit}' "$work/notary.txt")" --keychain-profile "$NOTARY_PROFILE" >&2
  exit 1
}

packaging/build_app.sh

# The app gets its own ticket, so a copy dragged out of the DMG opens on a Mac that is offline.
if $signed; then
  ditto -c -k --keepParent "$app" "$work/app.zip"
  notarize "$work/app.zip"
  packaging/again.sh xcrun stapler staple "$app"
fi

mkdir "$work/dmg"
ditto "$app" "$work/dmg/$APP_NAME.app"
ln -s /Applications "$work/dmg/Applications"
rm -f "$dmg"
packaging/again.sh hdiutil create -ov -volname "$APP_NAME" -srcfolder "$work/dmg" -fs APFS -format ULMO "$dmg"

if $signed; then
  packaging/again.sh codesign --sign "$SIGN_IDENTITY" --timestamp "$dmg"
  notarize "$dmg"
  packaging/again.sh xcrun stapler staple "$dmg"
  packaging/verify.sh "$dmg"
fi
echo
echo "$dmg  $(du -h "$dmg" | cut -f1)  $(shasum -a 256 "$dmg" | cut -d' ' -f1)"

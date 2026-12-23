#!/bin/bash
# Checks a DMG the way someone else's Mac does after a download.
#
#   packaging/verify.sh dist/App.dmg
set -euo pipefail
dmg="${1:?usage: packaging/verify.sh path/to/App.dmg}"

again="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/again.sh"

work="$(mktemp -d)"
mount="$work/mount"
mkdir "$mount"
# rmdir fails while the image is still mounted, and then nothing is deleted.
trap 'hdiutil detach "$mount" -force -quiet 2>/dev/null || true
  ! rmdir "$mount" 2>/dev/null || rm -rf "$work"' EXIT

cp "$dmg" "$work/download.dmg"
xattr -w com.apple.quarantine "0081;$(printf '%x' "$(date +%s)");Safari;$(uuidgen)" "$work/download.dmg"

notarized() { # what, then the spctl arguments
  local said
  said="$(spctl --assess --verbose=4 "${@:2}" 2>&1)" || { echo "$1 rejected: $said" >&2; exit 1; }
  grep -q 'source=Notarized Developer ID' <<<"$said" || { echo "$1 is not notarized: $said" >&2; exit 1; }
  echo "ok  $1: $(grep -E '^(source|origin)=' <<<"$said" | paste -sd' ' -)"
}

ticket() { "$again" xcrun stapler validate -q "$2" || { echo "$1 has no notarization ticket stapled to it" >&2; exit 1; }; }

ticket "disk image" "$work/download.dmg"
notarized "disk image" --type open --context context:primary-signature "$work/download.dmg"

"$again" hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$work/download.dmg" >/dev/null
app="$(find "$mount" -maxdepth 1 -name '*.app')"
[[ -d "$app" ]] || { echo "expected one app in the disk image" >&2; exit 1; }
[[ "$(readlink "$mount/Applications")" == "/Applications" ]] || { echo "no Applications shortcut" >&2; exit 1; }
codesign --verify --deep --strict "$app"
ticket "$(basename "$app")" "$app"
notarized "$(basename "$app")" --type execute "$app"
info() { /usr/libexec/PlistBuddy -c "Print :$1" "$app/Contents/Info.plist"; }
echo "ok  $(info CFBundleIdentifier) $(info CFBundleShortVersionString), macOS $(info LSMinimumSystemVersion) or later, $(lipo -archs "$app/Contents/MacOS/$(info CFBundleExecutable)")"

#!/bin/bash
# Opens the app from a DMG for ten seconds and fails if it quit or crashed. Closes only the copy it
# opened. Anything after the DMG goes to the app: with --demo it leaves your own data alone.
#
#   packaging/smoke.sh dist/App.dmg [--demo]
set -euo pipefail
dmg="${1:?usage: packaging/smoke.sh path/to/App.dmg [--demo]}"
shift
seconds=10

again="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/again.sh"

work="$(mktemp -d)"
mount="$work/mount"
mkdir "$mount"
pid=""
# rmdir fails while the image is still mounted, and then nothing is deleted.
trap '[[ -z "$pid" ]] || kill "$pid" 2>/dev/null || true
  hdiutil detach "$mount" -force -quiet 2>/dev/null || true
  ! rmdir "$mount" 2>/dev/null || rm -rf "$work"' EXIT

"$again" hdiutil attach -nobrowse -readonly -mountpoint "$mount" "$dmg" >/dev/null
source_app="$(find "$mount" -maxdepth 1 -name '*.app')"
name="$(basename "$source_app" .app)"
app="$work/$name.app"
ditto "$source_app" "$app"
"$again" hdiutil detach "$mount" >/dev/null

touch "$work/started"
open -n -g "$app" --args "$@"
for _ in {1..60}; do # a busy Mac can take a while
  pid="$(pgrep -f "$app/Contents/MacOS/" | head -1 || true)"
  [[ -z "$pid" ]] || break
  sleep 0.5
done
[[ -n "$pid" ]] || { echo "$name did not start" >&2; exit 1; }
sleep "$seconds"
kill -0 "$pid" 2>/dev/null || { pid=""; echo "$name quit within $seconds seconds" >&2; exit 1; }
crash="$(find "$HOME/Library/Logs/DiagnosticReports" -name "$name*" -newer "$work/started" 2>/dev/null | head -1 || true)"
[[ -z "$crash" ]] || { echo "$name crashed: $crash" >&2; exit 1; }
echo "ok  $name ran for $seconds seconds using $(ps -o rss= -p "$pid" | awk '{printf "%.0f MB", $1/1024}')"

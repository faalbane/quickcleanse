#!/bin/bash
# Builds dist/<App>.app for Apple silicon and Intel, or only for the ARCHS in app.env.
#
#   packaging/build_app.sh                                                  # for this Mac only
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" packaging/build_app.sh
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=/dev/null
source packaging/app.env

identity="${SIGN_IDENTITY:--}"
app="dist/$APP_NAME.app"
binary="$app/Contents/MacOS/$APP_NAME"
build=(swift build -c release --product "$APP_NAME")
for arch in ${ARCHS:-arm64 x86_64}; do build+=(--arch "$arch"); done

"${build[@]}"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$("${build[@]}" --show-bin-path)/$APP_NAME" "$binary"
strip -S -x "$binary" # debug symbols hold the full path of the build folder
cp -R Resources/. "$app/Contents/Resources/"
sed -e "s/@VERSION@/$VERSION/g" -e "s/@BUNDLE_ID@/$BUNDLE_ID/g" packaging/Info.plist > "$app/Contents/Info.plist"
plutil -lint -s "$app/Contents/Info.plist"
if [[ -d packaging/Assets.xcassets ]]; then
  xcrun actool packaging/Assets.xcassets --compile "$app/Contents/Resources" --platform macosx --accent-color AccentColor \
    --minimum-deployment-target "$(plutil -extract LSMinimumSystemVersion raw "$app/Contents/Info.plist")" \
    --output-partial-info-plist /dev/null --output-format human-readable-text
  [[ -f "$app/Contents/Resources/Assets.car" ]] || { echo "Assets.xcassets was not compiled" >&2; exit 1; }
fi
xattr -cr "$app"

if grep -rqaF "$HOME" "$app"; then
  echo "The app contains your home folder's path:" >&2
  grep -rlaF "$HOME" "$app" >&2
  exit 1
fi

sign=(codesign --force --sign "$identity")
[[ "$identity" == "-" ]] || sign+=(--timestamp --options runtime)
[[ ! -f packaging/app.entitlements ]] || sign+=(--entitlements packaging/app.entitlements)
packaging/again.sh "${sign[@]}" "$app"
codesign --verify --deep --strict "$app"
echo "Built $app $VERSION ($(lipo -archs "$binary"))"

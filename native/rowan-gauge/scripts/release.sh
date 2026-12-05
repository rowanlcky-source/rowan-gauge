#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${SIGN_ID:?Set the Developer ID Application signing identity}"
: "${NOTARY_PROFILE:?Set the keychain profile for Apple notarization}"
release="${DIST_DIR:-$PWD/../../dist}"
mkdir -p "$release"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
BUILD_DIR="$stage/build" ./build.sh
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
name="Rowan-Gauge-${version}-macOS.dmg"
app="$stage/build/Rowan Gauge.app"
notarize() {
  xcrun notarytool submit "$1" --keychain-profile "$NOTARY_PROFILE" --wait --timeout 15m --output-format plist > "$stage/submission.plist"
  [[ "$(plutil -extract status raw "$stage/submission.plist")" == Accepted ]] || { plutil -p "$stage/submission.plist" >&2; return 1; }
}
ditto -c -k --keepParent "$app" "$stage/application.zip"
notarize "$stage/application.zip"
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl -a -t exec "$app"
DIST_DIR="$release" ./scripts/package-skill.sh "$app"
mkdir "$stage/image"
ditto "$app" "$stage/image/Rowan Gauge.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -volname 'Rowan Gauge' -srcfolder "$stage/image" -format UDZO -fs HFS+ "$stage/$name"
codesign --force --sign "$SIGN_ID" --timestamp "$stage/$name"
notarize "$stage/$name"
xcrun stapler staple "$stage/$name"
xcrun stapler validate "$stage/$name"
spctl -a -t open --context context:primary-signature "$stage/$name"
hdiutil verify -quiet "$stage/$name"
cp "$stage/$name" "$release/$name"
(cd "$release" && shasum -a 256 "$name" > "$name.sha256")

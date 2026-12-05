#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
output="${BUILD_DIR:-$PWD/build}"
app="$output/Rowan Gauge.app"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
contents="$temp/Rowan Gauge.app/Contents"
mkdir -p "$output" "$contents"/{MacOS,Resources}
cp Resources/footer.{js,css} "$contents/Resources/"
cp -R Resources/*.lproj "$contents/Resources/"
cp Info.plist "$contents/Info.plist"
xcrun swift scripts/icon.swift "$temp/EmeraldUsage.iconset"
iconutil -c icns -o "$contents/Resources/EmeraldUsage.icns" "$temp/EmeraldUsage.iconset"
for arch in arm64 x86_64; do
  xcrun swiftc -target "$arch-apple-macos13.0" -O Sources/*.swift -o "$temp/bin-$arch"
done
xcrun lipo -create "$temp/bin-arm64" "$temp/bin-x86_64" -output "$contents/MacOS/EmeraldUsage"
identity="${SIGN_ID:--}"
args=(--force --options runtime --sign "$identity")
if [[ "$identity" != - ]]; then args+=(--timestamp); fi
codesign "${args[@]}" "$temp/Rowan Gauge.app"
codesign --verify --strict --all-architectures "$temp/Rowan Gauge.app"
# Replace only this script's known app bundle; do not merge obsolete signed resources.
if [[ -e "$app" ]]; then mv "$app" "$temp/old.app"; fi
if ! ditto "$temp/Rowan Gauge.app" "$app"; then
  if [[ -d "$temp/old.app" ]]; then ditto "$temp/old.app" "$app"; fi
  exit 1
fi

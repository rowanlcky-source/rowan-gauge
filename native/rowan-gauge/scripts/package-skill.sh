#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
source ../../skills/rowan-gauge/scripts/enable.sh
app=${1:?Pass the absolute path to the signed and stapled Rowan Gauge.app}
verify_app "$app"
xcrun stapler validate "$app"
work=$(mktemp -d)
trap '/bin/rm -rf "$work"' EXIT
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$app" "$work/emerald-runtime.zip"
/usr/bin/shasum -a 256 "$work/emerald-runtime.zip" | /usr/bin/awk '{print $1}' > "$work/runtime.sha256"
cp "$work/emerald-runtime.zip" "$work/runtime.sha256" "$skill_dir/assets/"
release=${DIST_DIR:-$PWD/../../dist}
mkdir -p "$release"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
(cd "$skill_dir/.." && /usr/bin/zip -q -X -r "$work/skill.zip" rowan-gauge -x '*/.DS_Store')
cp "$work/skill.zip" "$release/rowan-gauge-skill-$version.zip"

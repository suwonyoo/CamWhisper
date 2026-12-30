#!/bin/bash
# Local builds only. Never upload, notarize or install as a side effect.
set -euo pipefail
trap 'status=$?; printf "Packaging failed at line %s (exit %s): %s\n" "$LINENO" "$status" "$BASH_COMMAND" >&2' ERR
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mode="${1:-dmg}"
case "$mode" in
  run) archs="$(uname -m)" ;;
  dmg) archs="arm64 x86_64" ;;
  *) echo "Usage: $0 [run|dmg]" >&2; exit 2 ;;
esac
if [[ ! -x "$DEVELOPER_DIR/usr/bin/xcodebuild" ]]; then
  echo 'Install full Xcode or set DEVELOPER_DIR to its Contents/Developer directory.' >&2
  exit 1
fi
derived=build/Package
xcodebuild -quiet -project Textream/Textream.xcodeproj -scheme Textream \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" "ARCHS=$archs" ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO build
app="$derived/Build/Products/Release/CamWhisper.app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
resources="$app/Contents/Resources"
python3 scripts/check-privacy.py "$resources/PrivacyInfo.xcprivacy"
cmp Textream/Textream/Fonts/Plex-OFL.txt "$resources/Plex-OFL.txt"
cmp Textream/Textream/Resources/Carbon-Apache.txt "$resources/Carbon-Apache.txt"
for face in Regular SemiBold; do
  cmp "Textream/Textream/Fonts/IBMPlexSansKR-$face.otf" "$resources/IBMPlexSansKR-$face.otf"
done
for asset in Textream/Textream/Resources/cw-*.svg; do
  cmp "$asset" "$resources/$(basename "$asset")"
done
cmp LICENSE "$resources/CamWhisper-MIT.txt"
cmp Textream/Textream/Fonts/OpenDyslexic-OFL.txt "$resources/OpenDyslexic-OFL.txt"
cmp Textream/Textream/Resources/TranscribeCpp-Licenses.txt "$resources/TranscribeCpp-Licenses.txt"
framework="$app/Contents/Frameworks/CTranscribe.framework"
for binary in "$app/Contents/MacOS/CamWhisper" "$framework/CTranscribe"; do
  for arch in $archs; do xcrun lipo "$binary" -verify_arch "$arch"; done
done
# xcodebuild build (unlike archive) can leave absolute .o paths in the release binary.
# Remove debug and local symbols before applying any final signature.
xcrun strip -S -x "$app/Contents/MacOS/CamWhisper"
codesign --force --sign - "$framework"
codesign --force --sign - --entitlements Textream/Textream/Textream.entitlements "$app"
codesign --verify --deep --strict "$app"
if [[ "$mode" == run ]]; then
  open "$app"
  exit
fi
work="$(mktemp -d "$PWD/build/dmg.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir "$work/volume"
ditto "$app" "$work/volume/CamWhisper.app"
ln -s /Applications "$work/volume/Applications"
name="CamWhisper-$version-local-universal.dmg"
for attempt in 1 2 3; do
  # Keep partial images isolated if macOS briefly holds a disk image open.
  image="$work/attempt-$attempt.dmg"
  if log=$(LC_ALL=C hdiutil create -volname CamWhisper -srcfolder "$work/volume" -format UDZO "$image" 2>&1); then
    printf '%s\n' "$log"
    break
  else
    status=$?
    printf 'hdiutil create failed (attempt %s/3, exit %s): %s\n' "$attempt" "$status" "$log" >&2
    if [[ "$attempt" -eq 3 ]] || ! grep -Fqi 'resource busy' <<< "$log"; then
      exit "$status"
    fi
    sleep "$((attempt * 2))"
  fi
done
hdiutil verify "$image"
mv "$image" "build/$name"
(cd build && shasum -a 256 "$name" > "$name.sha256")
echo "Built build/$name (local ad hoc signature, no notarization)"

#!/bin/bash
# Explicit maintainer-only operation. Submits the signed DMG to Apple, never to GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
: "${SIGNING_IDENTITY:?Provide a Developer ID Application identity from the login keychain}"
: "${NOTARY_PROFILE:?Provide a notarytool keychain profile name}"
[[ "$SIGNING_IDENTITY" == "Developer ID Application: "* ]] || exit 1
security find-identity -v -p codesigning | grep -F -- "$SIGNING_IDENTITY" >/dev/null
[[ -z "$(git status --porcelain)" ]] || { echo "Use a clean checkout."; exit 1; }
make preflight
work="$(mktemp -d "$PWD/build/distribution.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir "$work/volume"
app="$work/volume/CamWhisper.app"
ditto build/Package/Build/Products/Release/CamWhisper.app "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")
name="CamWhisper-$version-universal.dmg"
sign=(codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY")
while IFS= read -r -d '' item; do
  "${sign[@]}" "$item"
done < <(find "$app/Contents/Frameworks" -depth \( -name '*.framework' -o -name '*.dylib' \) -print0)
"${sign[@]}" --entitlements Textream/Textream/Textream.entitlements "$app"
codesign --verify --deep --strict "$app"
ln -s /Applications "$work/volume/Applications"
hdiutil create -quiet -volname CamWhisper -srcfolder "$work/volume" -format UDZO "$work/$name"
"${sign[@]}" --identifier io.github.suwonyoo.CamWhisper.dmg "$work/$name"
xcrun notarytool submit "$work/$name" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$work/$name"
xcrun stapler validate "$work/$name"
hdiutil verify -quiet "$work/$name"
spctl --assess --type open --context context:primary-signature --verbose "$work/$name"
mv "$work/$name" build/
(cd build && shasum -a 256 "$name" > "$name.sha256")
echo "Ready for a separate clean-Mac test: build/$name"

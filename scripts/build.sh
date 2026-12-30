#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
xcodebuild -quiet -project Textream/Textream.xcodeproj -scheme Textream \
  -configuration Debug -destination "platform=macOS,arch=$(uname -m)" \
  -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
resources=build/DerivedData/Build/Products/Debug/CamWhisper.app/Contents/Resources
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
echo "CamWhisper debug build and bundled license checks passed"

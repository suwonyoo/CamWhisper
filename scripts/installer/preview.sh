#!/bin/bash
# Local packaging only. No credentials, network publication or changes to Gatekeeper.
set -euo pipefail
cd "$(dirname "$0")/../.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
tool="${DMGBUILD:-build/image-tools/bin/dmgbuild}"
if [[ ! -x "$tool" ]]; then
  echo 'Install the packaging tools as described in docs/release.md.' >&2
  exit 1
fi
app="$PWD/build/Package/Build/Products/Release/CamWhisper.app"
codesign --verify --deep --strict "$app"
out="$PWD/build/preview"
mkdir -p "$out"
work="$(mktemp -d "$out/work.XXXXXX")"
trap 'rm -rf "$work"' EXIT
xcrun swift scripts/installer/background.swift "$work"
"$tool" -s scripts/installer/layout.py -D "app=$app" -D "background=$work/Install.png" \
  "CamWhisper" "$work/CamWhisper.dmg"
python3 scripts/installer/verify.py "$work/CamWhisper.dmg" --launch
(cd "$work" && shasum -a 256 CamWhisper.dmg > CamWhisper.dmg.sha256)
mv "$work/CamWhisper.dmg" "$work/CamWhisper.dmg.sha256" "$out/"
echo "Preview: build/preview/CamWhisper.dmg (ad hoc signature, no Apple notarization)"

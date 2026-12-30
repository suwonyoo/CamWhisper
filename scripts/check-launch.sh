#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
scripts/build.sh
temp=$(mktemp -d "$PWD/build/launch.XXXXXX")
trap 'rm -rf "$temp"' EXIT
app="$temp/CamWhisper.app"
ditto build/DerivedData/Build/Products/Debug/CamWhisper.app "$app"
for component in "$app"/Contents/Frameworks/*.framework "$app"/Contents/MacOS/*.dylib; do
    if [[ -e "$component" ]]; then codesign --force --sign - "$component"; fi
done
codesign --force --sign - --entitlements Textream/Textream/Textream.entitlements "$app"
python3 - "$app" <<'PY'
import subprocess, sys
subprocess.run([sys.argv[1] + "/Contents/MacOS/CamWhisper", "--check-launch"], check=True, timeout=30)
PY

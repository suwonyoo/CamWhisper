#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build
xcrun swiftc Textream/Textream/CueEngine.swift Tests/Cues/main.swift -o build/cue-tests
build/cue-tests
bash Tests/run.sh
bash Tests/run-audio-cleanup.sh

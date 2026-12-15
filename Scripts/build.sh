#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
bin="$(swift build -c release --show-bin-path)"
bundle="$PWD/build/选词翻译.app"
mkdir -p "$bundle/Contents/MacOS"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
plutil -lint "$bundle/Contents/Info.plist"
cp "$bin/SelectionTranslate" "$bundle/Contents/MacOS/选词翻译"
codesign --force --sign "${SIGN_IDENTITY:--}" "$bundle"
codesign --verify --strict "$bundle"
echo "$bundle"

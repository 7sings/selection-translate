#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$HOME/Applications/选词翻译.app"
if [[ -e "$dest" ]]; then
    id="$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")"
    if [[ "$id" != "local.zh.SelectionTranslate" ]]; then
        echo "目标路径已有其他应用，请先移开。" >&2
        exit 1
    fi
    if pgrep -f -x "$dest/Contents/MacOS/选词翻译" >/dev/null; then
        echo "请先退出选词翻译，再重新安装。" >&2
        exit 1
    fi
fi
Scripts/build.sh
mkdir -p "$HOME/Applications"
ditto build/选词翻译.app "$dest"
codesign --verify --strict "$dest"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$dest"
/System/Library/CoreServices/pbs -update
echo "已安装 $dest"

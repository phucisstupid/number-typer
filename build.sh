#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd -P)"
app="$dest/Number Typer.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$dest/modules"
export CLANG_MODULE_CACHE_PATH="$dest/modules"
tmp="$(mktemp -d "$dest/build.XXXXXX")"
swiftc -swift-version 5 -module-cache-path "$dest/modules" Icon.swift MakeIcon.swift -o "$tmp/icon"
(cd "$tmp"; ./icon)
cp "$tmp/NumberTyper.icns" "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
swiftc -target "$(uname -m)-apple-macos13.0" -swift-version 5 -module-cache-path "$dest/modules" -O Icon.swift Sequence.swift Typing.swift Mirror.swift App.swift -o "$app/Contents/MacOS/NumberTyper"
# File Provider can reapply directory metadata during code signing.
for attempt in 1 2 3; do
    xattr -d com.apple.FinderInfo "$app" 2>/dev/null || true
    if codesign -f -s - --identifier local.numbertyper.mac "$app" && codesign --verify --strict "$app"; then
        exit 0
    fi
done
exit 1

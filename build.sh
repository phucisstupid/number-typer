#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd -P)"
# Sign outside synced project folders. File Provider can add Finder metadata
# to an app bundle between compilation and signing.
tmp="$(mktemp -d "${TMPDIR:-/tmp}/NumberTyper.XXXXXXXX")"
trap 'rm -rf "$tmp"' EXIT
app="$tmp/Number Typer.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$dest/modules"
export CLANG_MODULE_CACHE_PATH="$dest/modules"
swiftc -swift-version 5 -module-cache-path "$dest/modules" Icon.swift MakeIcon.swift -o "$tmp/icon"
(cd "$tmp"; ./icon)
cp "$tmp/NumberTyper.icns" "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
swiftc -target "$(uname -m)-apple-macos13.0" -swift-version 5 -module-cache-path "$dest/modules" -O Icon.swift Sequence.swift Typing.swift Mirror.swift App.swift -o "$app/Contents/MacOS/NumberTyper"
codesign -f -s - --identifier local.numbertyper.mac "$app"
codesign --verify --strict "$app"
ditto --norsrc --noextattr "$app" "$dest/Number Typer.app"
codesign --verify "$dest/Number Typer.app"

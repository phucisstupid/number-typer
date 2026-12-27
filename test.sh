#!/bin/bash
set -eu
cd "$(dirname "$0")"
dest="${1:-$PWD/build}"
mkdir -p "$dest"
dest="$(cd "$dest" && pwd -P)"
swiftc -module-cache-path "$dest/modules" -target "$(uname -m)-apple-macos13.0" -swift-version 5 Sequence.swift Tests.swift -o "$dest/check"
"$dest/check"
swiftc -module-cache-path "$dest/modules" -target "$(uname -m)-apple-macos13.0" -swift-version 5 Sequence.swift Typing.swift Mirror.swift MirrorTests.swift -o "$dest/mirror-check"
"$dest/mirror-check"

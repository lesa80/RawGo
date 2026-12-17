#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dir=$(mktemp -d "$PWD/work/preview.XXXXXXXX")
mkdir -p "$dir/sample" "$dir/Check.app/Contents/MacOS"
cp "$1" "$dir/sample/test.dng"
cp Info.plist "$dir/Check.app/Contents"
clang -fobjc-arc tests/RawPreviewTests.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o "$dir/Check.app/Contents/MacOS/RawGo"
RG_TEST_CACHE="$dir/cache" RG_WORKER="$PWD/RawGo.app/Contents/MacOS/RawGo" "$dir/Check.app/Contents/MacOS/RawGo" "$dir/sample/test.dng"

#!/bin/sh
cd "$(dirname "$0")/.."
set -e
dir=$(mktemp -d "$PWD/work/compact.XXXXXXXX")
mkdir -p "$dir/sample" "$dir/Check.app/Contents/MacOS"
cp "$1" "$dir/sample/first.dng"
cp "$1" "$dir/sample/second.dng"
cp Info.plist "$dir/Check.app/Contents"
cp -R RawGo.app/Contents/Resources "$dir/Check.app/Contents/"
plutil -replace CFBundleIdentifier -string local.rawgo.CompactTest "$dir/Check.app/Contents/Info.plist"
. ./packaging/sdk.sh
clang++ -std=c++17 -DVERIFY_SDK -I"$sdk/photoshop" -I"$sdk/pica_sp" -Wno-deprecated-declarations -framework Cocoa -framework Security -framework UniformTypeIdentifiers -framework ImageIO -framework QuartzCore tests/CompactTests.mm work/Gallery.o -o "$dir/Check.app/Contents/MacOS/RawGo"
"$dir/Check.app/Contents/MacOS/RawGo" "$dir/sample" -RawGoLanguage ru

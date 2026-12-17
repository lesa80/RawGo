#!/bin/sh
set -eu
cd "$(dirname "$0")"
./build.sh
mkdir -p work dist
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
image="dist/RawGo-$version.dmg"
clang -framework Cocoa packaging/Background.m -o work/background
work/background
uv run --no-project --python 3.12 --with dmgbuild==2.0.0 dmgbuild -s packaging/settings.py "RawGo $version" "$image"
hdiutil verify "$image"
sh packaging/verify.sh

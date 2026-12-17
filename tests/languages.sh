#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dir="$PWD/work/languages"
app="$dir/Check.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
cp Info.plist "$app/"
plutil -replace CFBundleIdentifier -string local.rawgo.LanguageTestApp "$app/Info.plist"
cp -R RawGo.app/Contents/Resources/*.lproj "$app/Resources/"
clang -fobjc-arc tests/LanguageTests.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o "$app/MacOS/RawGo"
cd "$dir"
"$app/MacOS/RawGo"

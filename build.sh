#!/bin/sh
set -eu
cd "$(dirname "$0")"
. ./packaging/sdk.sh
if [ -z "${SDK_DIR:-}" ] && [ ! -f "$sdk/photoshop/PIFormat.h" ]; then
 mkdir -p work
 git init -q "$checkout"
 git -C "$checkout" fetch --depth 1 https://github.com/AdobeDocs/photoshop-cpp-sdk.git "$revision"
 git -C "$checkout" checkout -q --detach "$revision"
fi
if [ ! -f "$sdk/photoshop/PIFormat.h" ]; then
 echo "Не найден Photoshop SDK в $sdk" >&2
 exit 1
fi
app=RawGo.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
cp Info.plist "$app/"
cp assets/RawGo.icns "$app/Resources/"
cp -R Localization/*.lproj "$app/Resources/"
mkdir -p work
clang -arch arm64 -mmacosx-version-min=13.0 -O2 -fobjc-arc -c Gallery.m -o work/Gallery.o
clang++ -std=c++17 -arch arm64 -mmacosx-version-min=13.0 -O2 -DVERIFY_SDK -I"$sdk/photoshop" -I"$sdk/pica_sp" -Wno-deprecated-declarations -framework Cocoa -framework UniformTypeIdentifiers -framework Security -framework QuartzCore -framework ImageIO RawGo.mm work/Gallery.o -o "$app/MacOS/RawGo"
codesign --force -s - RawGo.app
codesign --verify --deep RawGo.app

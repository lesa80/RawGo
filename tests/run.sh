#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
./build.sh
sh tests/languages.sh
. ./packaging/sdk.sh
for file in VersionTests.mm tests/UpdateTests.mm tests/FinderTests.mm tests/SessionTests.mm; do
 bin=work/$(basename "$file" .mm)
 clang++ -std=c++17 -DVERIFY_SDK -I"$sdk/photoshop" -I"$sdk/pica_sp" -Wno-deprecated-declarations -framework Cocoa -framework Security -framework UniformTypeIdentifiers -framework ImageIO -framework QuartzCore "$file" work/Gallery.o -o "$bin"
 if [ "$file" != tests/SessionTests.mm ] || [ -d "/Library/Application Support/Adobe/Plug-Ins/CC/File Formats/Camera Raw.plugin" ]; then "$bin"; fi
done
if [ -n "${1:-}" ]; then
 dir=$(mktemp -d "$PWD/work/test.XXXXXXXX")
 mkdir -p "$dir/Alps/sub"
 cp "$1" "$dir/Alps/0.dng"
 cp "$1" "$dir/Alps/sub/0.dng"
 for n in 0 1 2 3 4 5 6 7 8 9 10 11; do
  sips -s format jpeg -Z 512 assets/RawGo.png --out "$dir/Alps/$n.jpg" >/dev/null
 done
 clang -fobjc-arc tests/GalleryTests.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o work/gallerytest
 (cd "$dir"; ../gallerytest "$dir/Alps")
 clang -fobjc-arc tests/ExifTests.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o work/exiftest
 (cd "$dir"; ../exiftest)
fi
queueDir=$(mktemp -d "$PWD/work/queue.XXXXXXXX")
clang -fobjc-arc tests/PreviewQueueTests.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o "$queueDir/check"
RG_TEST_CACHE="$queueDir/cache" "$queueDir/check"

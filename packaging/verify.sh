#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
img="$PWD/dist/RawGo-$version.dmg"
mount="$PWD/work/volume"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$img"
trap 'diskutil eject "$mount"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
test -s "$mount/.background.tiff"
codesign --verify --strict --deep "$mount/RawGo.app"
diff -qr RawGo.app "$mount/RawGo.app"
plutil -extract CFBundleShortVersionString raw "$mount/RawGo.app/Contents/Info.plist"
uv run --no-project --python 3.12 --with dmgbuild==2.0.0 python - <<'PY'
from ds_store import DSStore
with DSStore.open("work/volume/.DS_Store",'r') as ds:
    coords={r.filename:r.value for r in ds if r.code==b'Iloc'}
    print(coords)
    assert set(coords) >= {'RawGo.app','Applications'}
PY

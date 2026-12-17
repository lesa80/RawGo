#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
dir=$(mktemp -d "$PWD/work/cold.XXXXXXXX")
cp "$1" "$dir/000.dng"
python3 - "$dir" <<'PY'
import os,sys
os.chdir(sys.argv[1])
for i in range(1,600):os.link("000.dng",f"{i:03}.dng")
PY
clang -O2 -fobjc-arc tests/ColdBench.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o work/coldbench
work/coldbench "$dir"

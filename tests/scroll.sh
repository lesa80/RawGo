#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
clang -O2 -fobjc-arc tests/ScrollBench.m -framework Cocoa -framework QuartzCore -framework UniformTypeIdentifiers -framework ImageIO -o work/scrollbench
work/scrollbench "${1:-assets/RawGo.png}"

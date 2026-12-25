#!/bin/bash
# 웹 빌드: build/web 에 만든다. 사용: GODOT=<실행 파일> tools/web/build.sh
set -e
cd "$(dirname "$0")/../.."
rm -rf build/web && mkdir -p build/web
"${GODOT:-godot}" --headless --path . --export-release Web build/web/index.html
cd build/web
split -n 2 --numeric-suffixes=1 -a 1 --additional-suffix=.wasm index.wasm engine-
rm -f index.wasm index.png index.icon.png index.apple-touch-icon.png

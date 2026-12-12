#!/usr/bin/env bash
# Produce a static, single-threaded build that can be served below a URL prefix.
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
mkdir -p build
stage=$(mktemp -d "$PWD/build/web-export-XXXXXX")
trap 'rm -rf "$stage"' EXIT
check() {
    "$@" 2>&1 | tee "$stage/log"
    if grep -E 'SCRIPT ERROR:|^ERROR:' "$stage/log"; then
        exit 1
    fi
}
check "$godot" --headless --import
for test in run trials touch; do
    check timeout 45 "$godot" --headless -s "tests/$test.gd"
    grep -q 'passed' "$stage/log"
done
mkdir "$stage/site"
check "$godot" --headless --export-release Web "$stage/site/index.html"
for ext in html wasm pck js icon.png apple-touch-icon.png audio.worklet.js audio.position.worklet.js; do
    test -s "$stage/site/index.$ext"
done
grep -q 'const config = {' "$stage/site/index.html"
cp web/game.webmanifest scripts/Godot-*.txt assets/*-OFL.txt "$stage/site/"
touch "$stage/site/.nojekyll"
if [ -e build/web ]; then mv build/web "$stage/previous"; fi
mv "$stage/site" build/web
echo "Web build ready in build/web"

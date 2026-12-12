#!/usr/bin/env bash
# Build portable desktop packages with the stock Godot 4.5.2 editor on Linux.
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
mkdir -p build/releases
dest="$PWD/build/releases"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Godot may exit successfully after a script assertion. Check the log as well.
check() {
    "$@" 2>&1 | tee "$stage/log"
    if grep -E 'SCRIPT ERROR:|^ERROR:' "$stage/log"; then
        exit 1
    fi
}

check "$godot" --headless --import
for test in run trials multiplayer rally live touch; do
    check timeout 45 "$godot" --headless -s "tests/$test.gd"
    grep -q 'passed' "$stage/log"
done
check "$godot" --headless --export-release "Windows Desktop" "$stage/BranchRush.exe"
check "$godot" --headless --export-release Linux "$stage/BranchRush.x86_64"
check "$godot" --headless --export-release macOS "$stage/mac.zip"
unzip -q "$stage/mac.zip" -d "$stage"
test -x "$stage/Branch Rush.app/Contents/MacOS/Branch Rush"
test -s "$stage/Branch Rush.app/Contents/Resources/Branch Rush.pck"
cp scripts/Godot-*.txt assets/*-OFL.txt "$stage/"
cp README.md "$stage/README.txt"
cd "$stage"
check timeout 30 ./BranchRush.x86_64 --headless --quit-after 15
zip -q BranchRush-Windows.zip BranchRush.exe *.txt
zip -q BranchRush-Linux.zip BranchRush.x86_64 *.txt
zip -qry BranchRush-macOS.zip 'Branch Rush.app' *.txt
for archive in BranchRush-*.zip; do
    unzip -tq "$archive"
done
mv BranchRush-*.zip "$dest/"
echo "Packages ready in $dest"

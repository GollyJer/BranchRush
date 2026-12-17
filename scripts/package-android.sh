#!/usr/bin/env bash
# Build a direct-install APK. Keep release credentials outside the checkout.
set -euo pipefail
cd "$(dirname "$0")/.."
godot=${GODOT:-godot}
keydir=${BRANCH_RUSH_KEY_DIR:-"$HOME/.local/share/branch-rush/android"}
test -r "$keydir/release.p12" && test -r "$keydir/pass" || {
    echo "Missing release.p12 or pass in $keydir" >&2
    exit 1
}
mkdir -p build/android build/releases
stage=$(mktemp -d "$PWD/build/android/export-XXXXXX")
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
check "$godot" --headless --export-release Android "$stage/unsigned.apk"
apk=BranchRush-Android.apk
apksigner sign --ks "$keydir/release.p12" --ks-key-alias branchrush \
    --ks-pass "file:$keydir/pass" --out "$stage/$apk" "$stage/unsigned.apk"
apksigner verify --verbose "$stage/$apk"
zipalign -c -P 16 4 "$stage/$apk"
mv "$stage/$apk" build/releases/
cd build/releases
sha256sum "$apk" > "$apk.sha256"
echo "Signed APK ready in $PWD"

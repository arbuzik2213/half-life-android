#!/bin/bash

unset ANDROID_SDK_ROOT
export JAVA_HOME=$GITHUB_WORKSPACE/java
export ANDROID_HOME=$GITHUB_WORKSPACE/sdk
export PATH=$PATH:$JAVA_HOME/bin:$ANDROID_HOME/tools:$ANDROID_HOME/tools/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/tools/bin

# Stage the Half-Life: Uplink demo data into the APK, so that a fresh install
# is playable right away without downloading anything. Uplink is the free demo
# Valve distributed publicly; the Windows game DLLs and the intro videos in the
# archive are useless on Android and are left out.
UPLINK_URL="https://archive.org/download/hl_shareware_data/valve%2Fuplink.zip"
ASSETS_DIR="android/app/src/main/assets/valve"

rm -rf "$ASSETS_DIR"
mkdir -p "$ASSETS_DIR"

curl -sSL --retry 3 --retry-delay 5 --connect-timeout 30 \
	-o uplink.zip "$UPLINK_URL" || exit 1
unzip -q -o uplink.zip -d "$ASSETS_DIR" -x 'dlls/*' 'cl_dlls/*' 'media/*' || exit 1
rm -f uplink.zip

# The demo archive has no delta.lst and the engine refuses to start without
# it. Take it from Valve's freely distributed 1.1.0.9 patch, and only that
# file: the rest of the patch targets the retail game and would clash with
# the demo's own scripting.
PATCH_URL="https://archive.org/download/hl_shareware_data/valve%2F11081109.zip"

curl -sSL --retry 3 --retry-delay 5 --connect-timeout 30 \
	-o hlpatch.zip "$PATCH_URL" || exit 1
unzip -q -o hlpatch.zip delta.lst -d "$ASSETS_DIR" || exit 1
rm -f hlpatch.zip

# Without startmap the engine falls back to c0a0, the first map of the full
# game, which the demo does not have: "New game" would silently do nothing.
# Point it at the demo's own first map and at its hazard course.
printf '\r\nstartmap "hldemo1"\r\ntrainmap "t0a0"\r\n' >> "$ASSETS_DIR/liblist.gam"

# Files the demo lacks but the menu wants (strings for GameUI_* keys).
cp -R android/bundled/valve/. "$ASSETS_DIR/" || exit 1

# Fail loudly instead of shipping an APK with no game in it.
test -s "$ASSETS_DIR/pak0.pak" || { echo "pak0.pak is missing"; exit 1; }
test -s "$ASSETS_DIR/liblist.gam" || { echo "liblist.gam is missing"; exit 1; }
test -s "$ASSETS_DIR/delta.lst" || { echo "delta.lst is missing"; exit 1; }
grep -q 'startmap "hldemo1"' "$ASSETS_DIR/liblist.gam" || { echo "startmap is missing"; exit 1; }
test -s "$ASSETS_DIR/resource/gameui_english.txt" || { echo "menu strings are missing"; exit 1; }
test -s "$ASSETS_DIR/touch.cfg" || { echo "touch layout is missing"; exit 1; }
echo "Bundled game data: $(du -sh "$ASSETS_DIR" | cut -f1)"

pushd android || exit 1

./gradlew assembleContinuous --no-daemon || exit 1

popd || exit 1

mkdir -p artifacts/

mv android/app/build/outputs/apk/continuous/app-continuous.apk artifacts/xash3d-fwgs-android.apk
tar -cJvf artifacts/xash3d-fwgs-android-mappings.tar.zst -C android/app/build/outputs/mapping/continuous '.'


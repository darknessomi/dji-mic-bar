#!/bin/sh
# Run from the repository root with the path to a freshly built DMG.
set -eu
test "$#" -eq 1
WORK=$(mktemp -d)
MOUNT="$WORK/volume"
APP="$WORK/DJI Mic Bar.app"
BIN="$APP/Contents/MacOS/DJIMicBar"

diskutil image attach --readOnly --nobrowse --mountPoint "$MOUNT" "$1"
trap 'diskutil eject "$MOUNT" && rm -rf "$WORK"' EXIT
test -s "$MOUNT/.DS_Store"
test -s "$MOUNT/.background.tiff"
set -- "$MOUNT"/*
test "$#" -eq 2
test "$(readlink "$MOUNT/Applications")" = /Applications
ditto "$MOUNT/DJI Mic Bar.app" "$APP"
cmp Info.plist "$APP/Contents/Info.plist"
codesign --verify --strict --all-architectures "$APP"
test "$(lipo -archs "$BIN")" = arm64
test "$(vtool -show-build "$BIN" | awk '/minos/ {print $2}')" = "$(plutil -extract LSMinimumSystemVersion raw Info.plist)"
otool -arch all -L "$BIN" > "$WORK/libraries"
if grep -E '^[[:space:]]' "$WORK/libraries" | grep -Ev '^[[:space:]]+(/usr/lib/|/System/Library/)'; then
  echo "Unexpected runtime dependency" >&2
  exit 1
fi

swift Tests/LocalizationTests.swift "$APP"
codesign --force --sign - "$APP"
codesign --verify --strict --all-architectures "$APP"
# Exercise the signed copy without Homebrew or a physical receiver.
PATH=/usr/bin:/bin:/usr/sbin:/sbin "$BIN" --dump > "$WORK/state.json"
plutil -extract link raw "$WORK/state.json"

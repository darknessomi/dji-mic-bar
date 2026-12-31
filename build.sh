#!/bin/sh
# Build a self-contained Apple silicon app with the Xcode command line tools.
set -eu
case "${1:-}" in
  ""|--install|--dmg) ;;
  *) echo "usage: $0 [--install|--dmg]" >&2; exit 2 ;;
esac
cd "$(dirname "$0")"
if [ "${1:-}" = --dmg ] && ! python3 -c 'import pip, sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
  echo "Creating a DMG requires Python 3.11 or later with pip." >&2
  exit 1
fi
MIN_OS=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
VERSION=$(plutil -extract CFBundleShortVersionString raw Info.plist)
BUILD=$(plutil -extract CFBundleVersion raw Info.plist)
export MACOSX_DEPLOYMENT_TARGET="$MIN_OS"
mkdir -p build/deps
WORK=$(mktemp -d build/package.XXXXXX)
trap 'rm -rf "$WORK"' EXIT

# Build libusb for the same deployment target instead of linking a host-specific bottle.
. ./Dependencies/libusb.conf
ARCHIVE="build/deps/${LIBUSB_URL##*/}"
if [ ! -f "$ARCHIVE" ]; then
  curl -fLsS --retry 3 -o "$WORK/download" "$LIBUSB_URL"
  echo "$LIBUSB_SHA256  $WORK/download" | shasum -a 256 -c -
  mv "$WORK/download" "$ARCHIVE"
else
  echo "$LIBUSB_SHA256  $ARCHIVE" | shasum -a 256 -c -
fi
tar -xjf "$ARCHIVE" -C "$WORK"
USB="$WORK/libusb-${LIBUSB_TAG#v}"
(
  cd "$USB"
  # Use libusb's macOS configuration and Darwin backend.
  clang -O2 -std=gnu11 -arch arm64 -I Xcode -I libusb -c \
    libusb/*.c libusb/os/*_posix.c libusb/os/darwin_usb.c
)

APP=build/DJIMicBar.app
swiftc -O -whole-module-optimization -swift-version 5 -parse-as-library \
  -target "arm64-apple-macos$MIN_OS" -import-objc-header Sources/Bridge.h -I "$USB/libusb" \
  Sources/*.swift "$USB"/*.o -framework IOKit -framework CoreFoundation -framework Security \
  -o "$WORK/DJIMicBar"
CONTENTS="$APP/Contents"
LICENSES="$CONTENTS/Resources/Licenses"
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$LICENSES"
mv "$WORK/DJIMicBar" "$CONTENTS/MacOS/"
cp Info.plist "$CONTENTS/"
cp -R Resources/AppIcon.icns Resources/*.lproj "$CONTENTS/Resources/"
cp LICENSE THIRD_PARTY_LICENSE-dji-mic-mo.md "$LICENSES/"
cp "$USB/COPYING" "$LICENSES/libusb-LGPL-2.1.txt"
# Include the exact sources needed to rebuild and relink the static library.
COPYFILE_DISABLE=1 tar -czf "$LICENSES/Source.tar.gz" build.sh Info.plist LICENSE \
  THIRD_PARTY_LICENSE-dji-mic-mo.md Sources/*.swift Sources/Bridge.h Resources/AppIcon.icns \
  Resources/*.lproj/Localizable.strings Dependencies/libusb.conf "$ARCHIVE" \
  Dependencies/dmgbuild.txt tools/make-dmg-background.swift tools/dmg-settings.py
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "built $APP ($VERSION, build $BUILD)"

if [ "${1:-}" = --dmg ]; then
  DMG="build/DJIMicBar-$VERSION-build$BUILD.dmg"
  swift tools/make-dmg-background.swift "$WORK"
  # Write Finder metadata without opening Finder or changing user preferences.
  python3 -m pip install --quiet --disable-pip-version-check --no-compile \
    --target "$WORK/dmg-tools" --only-binary=:all: --require-hashes -r Dependencies/dmgbuild.txt
  PYTHONPATH="$WORK/dmg-tools" python3 -m dmgbuild -s tools/dmg-settings.py \
    -D "app=$APP" -D "background=$WORK/background.png" "DJI Mic Bar" "$WORK/package.dmg"
  hdiutil verify "$WORK/package.dmg"
  mv "$WORK/package.dmg" "$DMG"
  shasum -a 256 "$DMG"
fi

if [ "${1:-}" = --install ]; then
  DEST="/Applications/DJI Mic Bar.app"
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Versions/A/Frameworks/LaunchServices.framework/Versions/A/Support/lsregister
  # Let the running copy release the receiver before replacing it.
  pkill -x -U "$(id -u)" DJIMicBar || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x -U "$(id -u)" DJIMicBar >/dev/null || break
    sleep 0.3
  done
  rm -rf "$DEST"
  ditto "$APP" "$DEST"
  # Same bundle id as the build copy, so register only the installed one.
  "$LSREGISTER" -u "$PWD/$APP" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$DEST"
  open "$DEST"
  echo "installed and started $DEST"
fi

#!/bin/bash
# Builds Copito.app (universal: Apple Silicon + Intel) and signs it locally.
# Requires the Xcode command line tools (xcode-select --install).
set -euo pipefail
cd "$(dirname "$0")"

APP="Copito.app"
rm -rf build "$APP"
mkdir -p build

# Versión: VERSION manda. Build = número de commits; si no hay git, la fecha.
VERSION="$(tr -d '[:space:]' < VERSION 2>/dev/null || echo 0.0.0)"
if git rev-parse --git-dir >/dev/null 2>&1; then
  BUILD="$(git rev-list --count HEAD)"
  COMMIT="$(git rev-parse --short HEAD)"
  git diff --quiet HEAD -- Sources Resources Info.plist VERSION 2>/dev/null || COMMIT="$COMMIT-dirty"
else
  BUILD="$(date +%Y%m%d%H%M)"
  COMMIT=""
fi
echo "Copito $VERSION (build $BUILD${COMMIT:+, $COMMIT})"

for arch in arm64 x86_64; do
  echo "Building $arch..."
  xcrun swiftc -O -target "$arch-apple-macos13.0" Sources/*.swift -o "build/Copito-$arch"
done
lipo -create build/Copito-arm64 build/Copito-x86_64 -output build/Copito

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp build/Copito "$APP/Contents/MacOS/Copito"
cp Info.plist "$APP/Contents/Info.plist"
PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CopitoCommit $COMMIT" "$PLIST" 2>/dev/null \
  || /usr/libexec/PlistBuddy -c "Add :CopitoCommit string $COMMIT" "$PLIST"
cp Resources/*.png Resources/*.m4a Resources/Copito.icns "$APP/Contents/Resources/"
[ -d Resources/Wallpapers ] && cp -R Resources/Wallpapers "$APP/Contents/Resources/" || true
codesign --force --deep --sign - "$APP"
rm -rf build

ditto -c -k --keepParent "$APP" Copito.zip
mkdir -p dist
cp Copito.zip "dist/Copito-$VERSION.zip"
echo "Done: $(pwd)/$APP  (plus Copito.zip and dist/Copito-$VERSION.zip to copy to another Mac)"

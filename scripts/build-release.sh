#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${VERSION:?VERSION is required (for example 1.0.0)}"
BUILD_NUMBER="${BUILD_NUMBER:?BUILD_NUMBER is required}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION must be semantic x.y.z" >&2; exit 1; }
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || { echo "BUILD_NUMBER must be numeric" >&2; exit 1; }
APP_NAME="DeepSeek Bar"
PACKAGE_ROOT="$ROOT/.build/release-package"
APP="$PACKAGE_ROOT/$APP_NAME.app"
ARTIFACTS="$ROOT/release-artifacts/$VERSION"
ARCHIVE_NAME="DeepSeek-Bar-${VERSION}.zip"

cd "$ROOT"
swift package resolve
swift build -c release --product DeepSeekBar

mkdir -p "$PACKAGE_ROOT" "$ROOT/release-artifacts"
rm -rf "$APP" "$ARTIFACTS"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$ARTIFACTS"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string DeepSeekBar" "$APP/Contents/Info.plist" 2>/dev/null || true

cp "$ROOT/.build/release/DeepSeekBar" "$APP/Contents/MacOS/DeepSeekBar"
cp "$ROOT/assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

ZIP="$ARTIFACTS/$ARCHIVE_NAME"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
(cd "$ARTIFACTS" && shasum -a 256 "$ARCHIVE_NAME" > "$ARCHIVE_NAME.sha256")

echo "Built unsigned $ZIP"

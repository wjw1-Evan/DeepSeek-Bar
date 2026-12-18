#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="${VERSION:?VERSION is required (for example 1.0.0)}"
BUILD_NUMBER="${BUILD_NUMBER:?BUILD_NUMBER is required}"
APP_NAME="DeepSeek Bar"
APP="$ROOT/$APP_NAME.app"
ARTIFACTS="$ROOT/release-artifacts"
ARCHIVE_NAME="DeepSeek-Bar-${VERSION}.zip"

cd "$ROOT"
swift package resolve
swift build -c release --product DeepSeekBar

rm -rf "$APP" "$ARTIFACTS"
mkdir -p "$APP/Contents/MacOS" "$ARTIFACTS"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleExecutable string DeepSeekBar" "$APP/Contents/Info.plist" 2>/dev/null || true

cp "$ROOT/.build/release/DeepSeekBar" "$APP/Contents/MacOS/DeepSeekBar"

: "${APPLE_SIGNING_IDENTITY:?Set APPLE_SIGNING_IDENTITY to a Developer ID Application identity}"
codesign --force --deep --options runtime --timestamp --sign "$APPLE_SIGNING_IDENTITY" "$APP"
codesign --verify --deep --strict --verbose=2 "$APP"

ZIP="$ARTIFACTS/$ARCHIVE_NAME"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "${NOTARY_PROFILE:?Set NOTARY_PROFILE for notarization}" --wait
xcrun stapler staple "$APP"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "Built $ZIP"

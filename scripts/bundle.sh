#!/bin/bash
# Builds a universal release binary and wraps it into "build/Attic Shelf.app".
# With --zip, also writes "build/Attic-Shelf-<version>.zip" for a GitHub release.
set -euo pipefail
cd "$(dirname "$0")/.."

# Universal binary (Apple Silicon + Intel).
ARCHS=(--arch arm64 --arch x86_64)
swift build -c release "${ARCHS[@]}"
BIN="$(swift build -c release "${ARCHS[@]}" --show-bin-path)/AtticShelf"
APP="build/Attic Shelf.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/AtticShelf"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Sign with a stable certificate when one is available, so macOS keeps
# Accessibility permission across builds. Falls back to an ad-hoc signature.
IDENTITY="${SIGNING_IDENTITY:-Attic Shelf Local Signing}"
if security find-identity -v -p codesigning | grep -q "\"$IDENTITY\""; then
  codesign --force --sign "$IDENTITY" "$APP"
else
  echo "Signing identity \"$IDENTITY\" not found; using an ad-hoc signature."
  codesign --force --sign - "$APP"
fi
echo "Built $APP"

if [[ "${1:-}" == "--zip" ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
  ZIP="build/Attic-Shelf-$VERSION.zip"
  rm -f "$ZIP"
  ditto -c -k --keepParent "$APP" "$ZIP"
  echo "Zipped $ZIP"
fi

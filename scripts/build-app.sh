#!/bin/bash
# Builds build/Critter.app.
#   --universal   for Apple silicon and Intel, instead of only this Mac
#   --install     also puts it in ~/Applications and opens it
set -euo pipefail
cd "$(dirname "$0")/.."

ARCHS=()
INSTALL=false
for option in "$@"; do
  case "$option" in
    --universal) ARCHS=(--arch arm64 --arch x86_64) ;;
    --install) INSTALL=true ;;
    *) echo "Unknown option: $option" >&2; exit 2 ;;
  esac
done

VERSION=$(cat VERSION)
swift build -c release --product Critter ${ARCHS[@]+"${ARCHS[@]}"}
BIN=$(swift build -c release ${ARCHS[@]+"${ARCHS[@]}"} --show-bin-path)
APP=build/Critter.app
rm -rf "$APP" build/Critter.iconset
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/Critter" "$APP/Contents/MacOS/Critter"
"$BIN/Critter" --icon build/Critter.iconset
iconutil -c icns build/Critter.iconset -o "$APP/Contents/Resources/Critter.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Critter</string>
  <key>CFBundleDisplayName</key><string>Critter</string>
  <key>CFBundleIdentifier</key><string>io.github.kaistokes.critter</string>
  <key>CFBundleExecutable</key><string>Critter</string>
  <key>CFBundleIconFile</key><string>Critter</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP $VERSION"

if $INSTALL; then CRITTER_APP="$PWD/$APP" ./install.sh; fi

#!/bin/zsh
# Build TNDP x FCXPVN x Multiplysound.app (release) into ./dist
set -e
cd "$(dirname "$0")/.."
ROOT=$(pwd)
APP="$ROOT/dist/TNDP x FCXPVN x Multiplysound.app"

# Read version & build from update_config.json (if present)
VER="1.2.0"
BUILD="12"
if [ -f "$ROOT/update_config.json" ]; then
  VER=$(python3 -c 'import json; d=json.load(open("update_config.json")); print(d.get("version","1.2.0"))' 2>/dev/null || echo "1.2.0")
  BUILD=$(python3 -c 'import json; d=json.load(open("update_config.json")); print(d.get("build",12))' 2>/dev/null || echo "12")
fi
VER="${SS_VERSION:-$VER}"
BUILD="${SS_BUILD:-$BUILD}"

# Universal binary: runs on Intel (x86_64) and Apple Silicon (arm64), macOS 13 Ventura+
# Compiles directly with swiftc (no SwiftPM), so Command Line Tools alone are enough.
SDK=$(xcrun --sdk macosx --show-sdk-path)
echo "SDK: $SDK"
swiftc --version
OUT="$ROOT/.build-universal"
rm -rf "$OUT"; mkdir -p "$OUT"
for A in x86_64 arm64; do
  echo "== Compiling for $A =="
  swiftc -O -parse-as-library -module-name ScoreStudio \
    -target "$A-apple-macos13.0" -sdk "$SDK" \
    -framework AVFoundation -framework Accelerate -framework AppKit \
    Sources/ScoreStudio/*.swift -o "$OUT/ScoreStudio-$A"
done
BIN="$OUT/ScoreStudio"
lipo -create -output "$BIN" "$OUT/ScoreStudio-x86_64" "$OUT/ScoreStudio-arm64"
lipo -info "$BIN"

if [ ! -f "$ROOT/build/AppIcon.icns" ]; then
  mkdir -p build
  swiftc -O scripts/make_icon.swift -o build/make_icon
  ./build/make_icon build/AppIcon.iconset
  python3 scripts/pack_icns.py build/AppIcon.iconset build/AppIcon.icns
fi

rm -rf "$ROOT/dist/Score Studio.app" "$ROOT/dist/FCXP x Multiplysound.app" "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ScoreStudio"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
[ -f "$ROOT/update_config.json" ] && cp "$ROOT/update_config.json" "$APP/Contents/Resources/update_config.json"
[ -f "$ROOT/remote_config.json" ] && cp "$ROOT/remote_config.json" "$APP/Contents/Resources/remote_config.json"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>TNDP x FCXPVN x Multiplysound</string>
  <key>CFBundleDisplayName</key><string>TNDP x FCXPVN x Multiplysound</string>
  <key>CFBundleIdentifier</key><string>com.tainguyen.scorestudio</string>
  <key>CFBundleExecutable</key><string>ScoreStudio</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VER}</string>
  <key>CFBundleVersion</key><string>${BUILD}</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.music</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSRemovableVolumesUsageDescription</key><string>TNDP x FCXPVN x Multiplysound cần đọc thư viện âm thanh trên ổ ngoài.</string>
  <key>NSDocumentsFolderUsageDescription</key><string>Để lưu file xuất ra.</string>
  <key>NSDesktopFolderUsageDescription</key><string>Để lưu file xuất ra.</string>
  <key>NSDownloadsFolderUsageDescription</key><string>Để mở bài nhạc tham chiếu.</string>
</dict>
</plist>
PLIST

codesign --force --deep --sign - -r='designated => identifier "com.tainguyen.scorestudio"' "$APP" || codesign --force --deep --sign - "$APP"
echo "Built: $APP (v${VER} · Build ${BUILD})"

#!/bin/zsh

set -euo pipefail

ROOT=${0:A:h:h}
SCRATCH="$ROOT/.build"
MODULE_CACHE="$SCRATCH/ModuleCache"
UNIVERSAL_BUILD="$SCRATCH/universal"
APP="$ROOT/dist/SnapPin.app"

# この環境ではCommand Line Toolsの既定SDKとSwiftの更新時期がずれる場合があるため、
# 同梱されている安定版SDKを優先します。通常のXcode環境ではxcrunのSDKを使います。
if [[ -d /Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk ]]; then
  SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk
  SDK_NAME=macosx15.4
else
  SDK=$(xcrun --sdk macosx --show-sdk-path)
  SDK_NAME=macosx
fi

mkdir -p "$MODULE_CACHE" "$UNIVERSAL_BUILD" "$ROOT/dist"

for ARCH in arm64 x86_64; do
  ARCH_BUILD="$UNIVERSAL_BUILD/$ARCH"
  TARGET="${ARCH}-apple-macosx14.0"
  mkdir -p "$ARCH_BUILD"
  SWIFTC=(
    xcrun --sdk "$SDK_NAME" swiftc
    -swift-version 5
    -O
    -target "$TARGET"
    -sdk "$SDK"
    -module-cache-path "$MODULE_CACHE"
  )

  "${SWIFTC[@]}" \
    -parse-as-library \
    -emit-module \
    -emit-object \
    -module-name SnapPinCore \
    "$ROOT/Sources/SnapPinCore/CropGeometry.swift" \
    -emit-module-path "$ARCH_BUILD/SnapPinCore.swiftmodule" \
    -o "$ARCH_BUILD/CropGeometry.o"

  "${SWIFTC[@]}" \
    -I "$ARCH_BUILD" \
    "$ROOT/Sources/SnapPin/AppDelegate.swift" \
    "$ROOT/Sources/SnapPin/CaptureCoordinator.swift" \
    "$ROOT/Sources/SnapPin/GlobalHotKey.swift" \
    "$ROOT/Sources/SnapPin/HistoryStore.swift" \
    "$ROOT/Sources/SnapPin/HistoryWindowController.swift" \
    "$ROOT/Sources/SnapPin/PinWindowController.swift" \
    "$ROOT/Sources/SnapPin/main.swift" \
    "$ARCH_BUILD/CropGeometry.o" \
    -framework AppKit \
    -framework Carbon \
    -framework ServiceManagement \
    -framework ScreenCaptureKit \
    -framework Vision \
    -o "$ARCH_BUILD/SnapPin"
done

lipo -create \
  "$UNIVERSAL_BUILD/arm64/SnapPin" \
  "$UNIVERSAL_BUILD/x86_64/SnapPin" \
  -output "$UNIVERSAL_BUILD/SnapPin"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$UNIVERSAL_BUILD/SnapPin" "$APP/Contents/MacOS/SnapPin"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/SnapPin.icns" "$APP/Contents/Resources/SnapPin.icns"
codesign --force --deep --options runtime --timestamp=none --sign - "$APP"

echo "作成完了: $APP"

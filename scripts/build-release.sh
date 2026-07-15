#!/bin/zsh

set -euo pipefail

ROOT=${0:A:h:h}
VERSION=0.1.0
PACKAGE_NAME="SnapPin-${VERSION}-macOS-universal"
PACKAGE_DIR="$ROOT/release/$PACKAGE_NAME"
PACKAGE_ZIP="$ROOT/release/$PACKAGE_NAME.zip"

for REQUIRED in "$ROOT/output/pdf/SnapPin_やさしい説明書.pdf"; do
  if [[ ! -f "$REQUIRED" ]]; then
    echo "必要なファイルがありません: $REQUIRED"
    exit 1
  fi
done

"$ROOT/scripts/build-app.sh"

rm -rf "$PACKAGE_DIR" "$PACKAGE_ZIP"
mkdir -p "$PACKAGE_DIR"

ditto "$ROOT/dist/SnapPin.app" "$PACKAGE_DIR/SnapPin.app"
cp "$ROOT/output/pdf/SnapPin_やさしい説明書.pdf" "$PACKAGE_DIR/SnapPin-Guide-JA.pdf"
cp "$ROOT/distribution/はじめにお読みください.txt" "$PACKAGE_DIR/READ-ME-JA.txt"

# 生成環境だけで使う拡張属性を外し、ZIP内に不要な「._」ファイルを作らないようにします。
xattr -cr "$PACKAGE_DIR"

cd "$ROOT/release"
zip -r -X -q "$PACKAGE_ZIP" "$PACKAGE_NAME"

codesign --verify --deep --strict "$PACKAGE_DIR/SnapPin.app"
lipo -archs "$PACKAGE_DIR/SnapPin.app/Contents/MacOS/SnapPin"
shasum -a 256 "$PACKAGE_NAME.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt

echo "配布ZIP: $PACKAGE_ZIP"

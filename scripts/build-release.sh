#!/bin/zsh

set -euo pipefail

ROOT=${0:A:h:h}
VERSION=0.1.0
PACKAGE_NAME="SnapPin-${VERSION}-macOS-universal"
SOCIAL_NAME="SnapPin-${VERSION}-X-post-assets"
PACKAGE_DIR="$ROOT/release/$PACKAGE_NAME"
SOCIAL_DIR="$ROOT/release/$SOCIAL_NAME"
PACKAGE_ZIP="$ROOT/release/$PACKAGE_NAME.zip"
SOCIAL_ZIP="$ROOT/release/$SOCIAL_NAME.zip"

for REQUIRED in \
  "$ROOT/output/pdf/SnapPin_やさしい説明書.pdf" \
  "$ROOT/output/imagegen/snappin-x-post.png" \
  "$ROOT/marketing/X投稿文.txt"; do
  if [[ ! -f "$REQUIRED" ]]; then
    echo "必要なファイルがありません: $REQUIRED"
    exit 1
  fi
done

"$ROOT/scripts/build-app.sh"

rm -rf "$PACKAGE_DIR" "$SOCIAL_DIR" "$PACKAGE_ZIP" "$SOCIAL_ZIP"
mkdir -p "$PACKAGE_DIR" "$SOCIAL_DIR"

ditto "$ROOT/dist/SnapPin.app" "$PACKAGE_DIR/SnapPin.app"
cp "$ROOT/output/pdf/SnapPin_やさしい説明書.pdf" "$PACKAGE_DIR/SnapPin-Guide-JA.pdf"
cp "$ROOT/distribution/はじめにお読みください.txt" "$PACKAGE_DIR/READ-ME-JA.txt"

cp "$ROOT/output/imagegen/snappin-x-post.png" "$SOCIAL_DIR/snappin-x-post.png"
cp "$ROOT/marketing/X投稿文.txt" "$SOCIAL_DIR/X-POST-JA.txt"

# 生成環境だけで使う拡張属性を外し、ZIP内に不要な「._」ファイルを作らないようにします。
xattr -cr "$PACKAGE_DIR" "$SOCIAL_DIR"

cd "$ROOT/release"
zip -r -X -q "$PACKAGE_ZIP" "$PACKAGE_NAME"
zip -r -X -q "$SOCIAL_ZIP" "$SOCIAL_NAME"

codesign --verify --deep --strict "$PACKAGE_DIR/SnapPin.app"
lipo -archs "$PACKAGE_DIR/SnapPin.app/Contents/MacOS/SnapPin"
shasum -a 256 "$PACKAGE_NAME.zip" "$SOCIAL_NAME.zip" > SHA256SUMS.txt
shasum -a 256 -c SHA256SUMS.txt

echo "配布ZIP: $PACKAGE_ZIP"
echo "X投稿素材ZIP: $SOCIAL_ZIP"

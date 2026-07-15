#!/bin/zsh

set -euo pipefail

ROOT=${0:A:h:h}
VERSION=0.1.0
PACKAGE_NAME="SnapPin-${VERSION}-Windows-x64"
PACKAGE_DIR="$ROOT/release/$PACKAGE_NAME"
PACKAGE_ZIP="$ROOT/release/$PACKAGE_NAME.zip"
PUBLISH_DIR="$ROOT/dist/windows-x64"
MANUAL="$ROOT/output/pdf/SnapPin_Windows_やさしい説明書.pdf"
README="$ROOT/distribution/README-Windows-JA.txt"
PYTHON=/Users/yuma/.cache/codex-runtimes/codex-primary-runtime/dependencies/python/bin/python3

"$PYTHON" "$ROOT/scripts/create-windows-manual.py"
"$ROOT/scripts/build-windows.sh"

for REQUIRED in "$PUBLISH_DIR/SnapPin.exe" "$MANUAL" "$README"; do
  if [[ ! -f "$REQUIRED" ]]; then
    echo "必要なファイルがありません: $REQUIRED"
    exit 1
  fi
done

rm -rf "$PACKAGE_DIR" "$PACKAGE_ZIP"
mkdir -p "$PACKAGE_DIR"
cp "$PUBLISH_DIR/SnapPin.exe" "$PACKAGE_DIR/SnapPin.exe"
cp "$MANUAL" "$PACKAGE_DIR/SnapPin-Windows-Guide-JA.pdf"
cp "$README" "$PACKAGE_DIR/READ-ME-JA.txt"
xattr -cr "$PACKAGE_DIR"

cd "$ROOT/release"
zip -r -X -q "$PACKAGE_ZIP" "$PACKAGE_NAME"
file "$PACKAGE_DIR/SnapPin.exe" | grep -q "PE32+ executable"
unzip -t "$PACKAGE_ZIP"
shasum -a 256 "$PACKAGE_NAME.zip" > SHA256SUMS-Windows.txt
shasum -a 256 -c SHA256SUMS-Windows.txt

echo "Windows配布ZIP: $PACKAGE_ZIP"

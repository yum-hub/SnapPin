#!/bin/zsh

set -euo pipefail

ROOT=${0:A:h:h}
PROJECT="$ROOT/windows/SnapPin.Windows/SnapPin.Windows.csproj"
OUTPUT="$ROOT/dist/windows-x64"

if [[ -n ${DOTNET:-} ]]; then
  DOTNET_BIN=$DOTNET
elif [[ -x /private/tmp/dotnet/dotnet ]]; then
  DOTNET_BIN=/private/tmp/dotnet/dotnet
elif command -v dotnet >/dev/null 2>&1; then
  DOTNET_BIN=$(command -v dotnet)
else
  echo "Microsoft .NET 10 SDKが見つかりません。" >&2
  exit 1
fi

export DOTNET_CLI_HOME=/private/tmp/snappin-dotnet-home
export DOTNET_NOLOGO=1
export DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
export NUGET_PACKAGES=/private/tmp/snappin-nuget-packages

if [[ ! -x "$DOTNET_BIN" ]]; then
  echo "dotnetが見つかりません: $DOTNET_BIN" >&2
  exit 1
fi

DOTNET_VERSION=$($DOTNET_BIN --version)
if [[ "$DOTNET_VERSION" != 10.* ]]; then
  echo "Microsoft .NET 10 SDKが必要です。現在: $DOTNET_VERSION" >&2
  exit 1
fi

if [[ ! -f "$ROOT/windows/SnapPin.Windows/Assets/SnapPin.ico" ]]; then
  echo "アプリアイコンが見つかりません: windows/SnapPin.Windows/Assets/SnapPin.ico" >&2
  exit 1
fi

mkdir -p "$OUTPUT"

"$DOTNET_BIN" restore "$PROJECT" --runtime win-x64
"$DOTNET_BIN" publish "$PROJECT" \
  --configuration Release \
  --runtime win-x64 \
  --self-contained true \
  --no-restore \
  --output "$OUTPUT" \
  -p:PublishSingleFile=true

echo "作成完了: $OUTPUT/SnapPin.exe"

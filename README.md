# SnapPin

画面の一部を切り抜き、付箋のように最前面へ置いておけるmacOS・Windowsアプリです。
[Snapper 3の紹介記事](https://tools4hack.santalab.me/jbapp-com-jontelang-snapper3.html)を参考に、パソコン向けの使い方へ置き換えています。

## できること

- 画面上の好きな範囲をドラッグしてピン留め
- 複数の画像を同時に常に手前へ表示
- ピンをドラッグして移動、端・角のドラッグまたはスクロールで拡大・縮小
- ピンをクリックして選択し、`Delete`または`Backspace`で閉じる
- 右クリックから画像のコピー、PNG保存、共有、ピン解除
- 日本語・英語の文字を読み取り、クリップボードへコピー
- 過去50件を履歴に保存し、あとから再表示
- 履歴から複数の画像を選び、指定したフォルダへPNGで一括保存
- メニューからMacログイン時の自動起動をON/OFF
- 複数ディスプレイ、複数のデスクトップ、フルスクリーン上での表示

画像はMac内だけで処理します。外部サーバーへ送信しません。

Windows初版は、共有と日本語OCRにはまだ対応していません。撮影画像と履歴はWindowsパソコン内だけで処理します。

## 起動方法

macOS 14 Sonoma以降が必要です。

```bash
./scripts/build-app.sh
open dist/SnapPin.app
```

初回の撮影時に、macOSから「画面収録」の許可を求められます。許可後に反映されない場合は、SnapPinを一度終了して起動し直してください。

## 使い方

1. メニューバーの四角が重なったアイコンをクリックします。
2. 「範囲を撮影してピン留め」を選び、残したい場所をドラッグします。
3. ピンはドラッグで移動できます。端や角で矢印が出たらドラッグして大きさを変えられます。ピン上でスクロールしても大きさが変わります。
4. ピンをクリックすると青い枠で選択され、`Delete`または`Backspace`で閉じられます。
5. ピンを右クリックすると、コピー・保存・共有・文字読み取り・閉じる操作ができます。
6. 履歴では`command`または`Shift`を押しながら複数選択し、「選んだ画像を保存」で指定フォルダへ一括保存できます。

ショートカット:

- `option + command + 2`: 範囲を撮影
- `option + command + H`: 履歴を表示
- 範囲選択中の `Esc`: キャンセル

メニューバーの「Macログイン時に自動起動」をオンにすると、次回以降のMacログイン時にSnapPinが自動で開きます。macOSの許可が必要な場合は、表示される案内に従って「ログイン項目と機能拡張」でSnapPinを許可してください。

## Windows版

64bit版Windows 11向けです。Windows 10 22H2でも動作する設計ですが、Windows 11をおすすめします。

- `Ctrl + Alt + 2`: 範囲を撮影
- `Ctrl + Alt + H`: 履歴を表示
- 通知領域のメニュー: 撮影、履歴、自動起動、終了

Windows版を作るには、Microsoft .NET 10 SDKが必要です。このMacでは一時フォルダのSDKを使います。

```bash
./scripts/build-windows.sh
./scripts/build-windows-release.sh
```

`release/SnapPin-0.1.0-Windows-x64.zip`へ、自己完結型の単体EXE、Windows用PDF説明書、最初に読むテキストが作られます。

## 設計について

純正のSwift/AppKitとScreenCaptureKitを使った、1つだけで動く小さなアプリです。常に手前の画像窓やmacOSの権限を素直に扱え、Webブラウザー一式を同梱する方式より軽くできるため、この構成を選びました。外部ライブラリは使っていません。

現時点では、選択範囲のあとからの微調整、QRコード読み取り、画像への線や文字の書き込みには対応していません。

## 配布パッケージを作る

```bash
./scripts/build-release.sh
```

次の2つが`release/`へ作られます。

- `SnapPin-0.1.0-macOS-universal.zip`: Appleシリコン・Intel Mac対応アプリ、PDF説明書、最初に読むテキスト
- `SnapPin-0.1.0-X-post-assets.zip`: X投稿文と1600×900の投稿画像
- `SnapPin-0.1.0-Windows-x64.zip`: 64bit Windows対応EXE、PDF説明書、最初に読むテキスト

現在の配布物は試用版で、AppleのDeveloper ID署名と公証は未実施です。警告なしで一般配布するには、Developer ID証明書を用意してAppleの公証を通す必要があります。

Windows版も正式なコード署名は未実施です。一般配布ではMicrosoft Storeまたは信頼された証明書による署名が必要です。

投稿画像の生成記録は`marketing/IMAGE_PROMPTS.md`にあります。

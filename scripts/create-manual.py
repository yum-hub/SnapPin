#!/usr/bin/env python3

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (
    BaseDocTemplate,
    Frame,
    Image,
    KeepTogether,
    PageBreak,
    PageTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle,
)


ROOT = Path(__file__).resolve().parent.parent
OUTPUT = ROOT / "output/pdf/SnapPin_やさしい説明書.pdf"
ICON = ROOT / "output/imagegen/SnapPin-AppIcon-1024.png"

INDIGO = colors.HexColor("#3347D7")
NAVY = colors.HexColor("#111A3D")
PALE_BLUE = colors.HexColor("#EEF2FF")
CYAN = colors.HexColor("#29B6D6")
YELLOW = colors.HexColor("#F6C944")
INK = colors.HexColor("#17203A")
MUTED = colors.HexColor("#5F6880")
PALE_YELLOW = colors.HexColor("#FFF8DC")
PALE_RED = colors.HexColor("#FFF0EC")


def register_fonts() -> None:
    regular = Path("/System/Library/Fonts/STHeiti Light.ttc")
    bold = Path("/System/Library/Fonts/STHeiti Medium.ttc")
    if not regular.exists() or not bold.exists():
        raise RuntimeError("説明書に必要な日本語フォントが見つかりません。")
    pdfmetrics.registerFont(TTFont("Hiragino", str(regular), subfontIndex=0))
    pdfmetrics.registerFont(TTFont("HiraginoMedium", str(bold), subfontIndex=0))
    pdfmetrics.registerFont(TTFont("HiraginoBold", str(bold), subfontIndex=0))


def styles() -> dict[str, ParagraphStyle]:
    base = getSampleStyleSheet()
    return {
        "cover_title": ParagraphStyle(
            "cover_title", parent=base["Title"], fontName="HiraginoBold",
            fontSize=30, leading=40, textColor=colors.white, alignment=TA_CENTER,
            wordWrap="CJK", spaceAfter=6 * mm,
        ),
        "cover_sub": ParagraphStyle(
            "cover_sub", parent=base["BodyText"], fontName="HiraginoMedium",
            fontSize=14, leading=23, textColor=colors.HexColor("#DCE4FF"),
            alignment=TA_CENTER, wordWrap="CJK",
        ),
        "h1": ParagraphStyle(
            "h1", parent=base["Heading1"], fontName="HiraginoBold",
            fontSize=21, leading=29, textColor=NAVY, wordWrap="CJK",
            spaceBefore=2 * mm, spaceAfter=4 * mm,
        ),
        "h2": ParagraphStyle(
            "h2", parent=base["Heading2"], fontName="HiraginoBold",
            fontSize=14, leading=21, textColor=INDIGO, wordWrap="CJK",
            spaceBefore=4 * mm, spaceAfter=2 * mm,
        ),
        "body": ParagraphStyle(
            "body", parent=base["BodyText"], fontName="Hiragino",
            fontSize=10.5, leading=18, textColor=INK, wordWrap="CJK",
            spaceAfter=2.5 * mm,
        ),
        "small": ParagraphStyle(
            "small", parent=base["BodyText"], fontName="Hiragino",
            fontSize=8.5, leading=14, textColor=MUTED, wordWrap="CJK",
        ),
        "step_num": ParagraphStyle(
            "step_num", parent=base["BodyText"], fontName="HiraginoBold",
            fontSize=14, leading=18, textColor=colors.white, alignment=TA_CENTER,
        ),
        "step": ParagraphStyle(
            "step", parent=base["BodyText"], fontName="Hiragino",
            fontSize=10.5, leading=17, textColor=INK, wordWrap="CJK",
        ),
        "card_title": ParagraphStyle(
            "card_title", parent=base["BodyText"], fontName="HiraginoBold",
            fontSize=11.5, leading=17, textColor=NAVY, wordWrap="CJK",
        ),
        "card_body": ParagraphStyle(
            "card_body", parent=base["BodyText"], fontName="Hiragino",
            fontSize=9.5, leading=16, textColor=INK, wordWrap="CJK",
        ),
    }


S = {}


def P(text: str, style: str = "body") -> Paragraph:
    return Paragraph(text, S[style])


def callout(title: str, body: str, color: colors.Color = PALE_BLUE) -> Table:
    content = [P(title, "card_title"), Spacer(1, 1.5 * mm), P(body, "card_body")]
    table = Table([[content]], colWidths=[166 * mm], hAlign="LEFT")
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), color),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.HexColor("#D2D9F8")),
        ("LEFTPADDING", (0, 0), (-1, -1), 6 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 6 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 4 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4 * mm),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
    ]))
    return table


def step(number: int, text: str) -> Table:
    circle = Table([[P(str(number), "step_num")]], colWidths=[10 * mm], rowHeights=[10 * mm])
    circle.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), INDIGO),
        ("BOX", (0, 0), (-1, -1), 0, INDIGO),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (-1, -1), 0),
        ("TOPPADDING", (0, 0), (-1, -1), 0),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 0),
    ]))
    row = Table([[circle, P(text, "step")]], colWidths=[14 * mm, 150 * mm], hAlign="LEFT")
    row.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (0, 0), 4 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 2 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 2 * mm),
    ]))
    return row


def keycap(keys: str, explanation: str) -> Table:
    key = P(keys, "card_title")
    table = Table([[key, P(explanation, "card_body")]], colWidths=[50 * mm, 112 * mm])
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (0, 0), colors.HexColor("#F3F5FA")),
        ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 3 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3 * mm),
    ]))
    return table


def page_decor(canvas, doc) -> None:
    canvas.saveState()
    width, height = A4
    if doc.page == 1:
        canvas.setFillColor(NAVY)
        canvas.rect(0, 0, width, height, fill=1, stroke=0)
        canvas.setFillColor(INDIGO)
        canvas.circle(width * 0.13, height * 0.88, 35 * mm, fill=1, stroke=0)
        canvas.setFillColor(colors.HexColor("#24347D"))
        canvas.circle(width * 0.90, height * 0.15, 55 * mm, fill=1, stroke=0)
    else:
        canvas.setStrokeColor(colors.HexColor("#DCE2F6"))
        canvas.setLineWidth(0.6)
        canvas.line(22 * mm, 18 * mm, width - 22 * mm, 18 * mm)
        canvas.setFont("Hiragino", 8)
        canvas.setFillColor(MUTED)
        canvas.drawString(22 * mm, 10.5 * mm, "SnapPin 0.1.0  やさしい説明書")
        canvas.drawRightString(width - 22 * mm, 10.5 * mm, f"{doc.page} / 5")
    canvas.restoreState()


def build_story() -> list:
    story = []

    story.append(Spacer(1, 28 * mm))
    icon = Image(str(ICON), width=46 * mm, height=46 * mm)
    icon.hAlign = "CENTER"
    story.append(icon)
    story.append(Spacer(1, 11 * mm))
    story.append(P("SnapPin 0.1.0", "cover_title"))
    story.append(P("画面の一部を、付せんみたいに残せるMacアプリ", "cover_sub"))
    story.append(Spacer(1, 17 * mm))
    cover_box = Table([[
        P("この説明書は、パソコンにくわしくない人でも使えるように、むずかしい言葉をできるだけ使わずに書いています。", "card_body")
    ]], colWidths=[142 * mm])
    cover_box.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), colors.Color(1, 1, 1, alpha=0.95)),
        ("BOX", (0, 0), (-1, -1), 0, colors.white),
        ("LEFTPADDING", (0, 0), (-1, -1), 8 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 8 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 6 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 6 * mm),
    ]))
    story.append(cover_box)
    story.append(Spacer(1, 11 * mm))
    story.append(P("対応：macOS 14 Sonoma 以降　Appleシリコン・Intel Mac", "cover_sub"))
    story.append(PageBreak())

    story.append(P("1. まずは使えるようにしよう", "h1"))
    story.append(P("ZIP（ジップ）は、ファイルを小さくまとめた箱のようなものです。ダブルクリックすると、中身を使える状態に戻せます。"))
    story.append(step(1, "ダウンロードしたZIPファイルをダブルクリックします。"))
    story.append(step(2, "出てきたフォルダを開き、<b>SnapPin.app</b>を「アプリケーション」フォルダへ移動します。"))
    story.append(step(3, "「アプリケーション」フォルダにあるSnapPinをダブルクリックします。"))
    story.append(Spacer(1, 4 * mm))
    story.append(callout(
        "最初に警告が出たら",
        "この試用版はAppleの公証を受けていません。公証とは、Appleがアプリを自動チェックする仕組みです。<b>配布元を信頼できるときだけ</b>、いったん警告を閉じ、<b>システム設定 → プライバシーとセキュリティ</b>を開き、SnapPinの「このまま開く」を押してください。配布元が分からないときは開かないでください。",
        PALE_RED,
    ))
    story.append(P("画面収録を許可する", "h2"))
    story.append(P("SnapPinが画面を切り取るには、「画面収録」の許可が必要です。これは、知らないアプリが勝手に画面を見るのを防ぐMacの仕組みです。"))
    story.append(step(1, "SnapPinで初めて撮影を始めます。"))
    story.append(step(2, "システム設定の「プライバシーとセキュリティ」から「画面収録」を開き、SnapPinをオンにします。"))
    story.append(step(3, "再起動を求められたら、SnapPinを一度終了して開き直します。"))
    story.append(PageBreak())

    story.append(P("2. 画面を切り取ってピン留めしよう", "h1"))
    story.append(callout(
        "SnapPinはどこにいる？",
        "起動すると、画面上部のメニューバーに四角が重なったアイコンが出ます。Dockに表示されなくても正常です。<br/><br/>メニューバーのSnapPinアイコンから「Macログイン時に自動起動」をオンにすると、MacにログインしたときSnapPinが自動で開きます。やめたいときは、同じ項目をオフにします。オンにできないときは、システム設定の「一般」→「ログイン項目と機能拡張」からSnapPinを追加します。",
    ))
    story.append(P("いちばん簡単な撮影方法", "h2"))
    story.append(step(1, "キーボードの<b>option + command + 2</b>を同時に押します。"))
    story.append(step(2, "残したい場所の端から端まで、マウスを押したまま動かします。これを「ドラッグ」といいます。"))
    story.append(step(3, "マウスのボタンを離すと、選んだ部分が小さな画像として画面の手前に残ります。"))
    story.append(Spacer(1, 3 * mm))
    story.append(keycap("option + command + 2", "範囲を選んで撮影する"))
    story.append(Spacer(1, 2 * mm))
    story.append(keycap("Esc", "範囲選択をやめる"))
    story.append(P("ピン留めした画像の操作", "h2"))
    operations = [
        [P("クリック", "card_title"), P("画像を選びます。選ばれた画像には青い枠が出ます。", "card_body")],
        [P("ドラッグ", "card_title"), P("画像を好きな場所へ移動します。", "card_body")],
        [P("端・角をドラッグ", "card_title"), P("矢印が出たらドラッグして、画像の大きさを変えます。", "card_body")],
        [P("スクロール", "card_title"), P("画像を大きくしたり小さくしたりします。", "card_body")],
        [P("Delete / Backspace", "card_title"), P("青い枠が出ている画像を閉じます。", "card_body")],
        [P("右クリック", "card_title"), P("コピー、PNG保存、共有、文字読み取り、閉じる操作が出ます。", "card_body")],
    ]
    op_table = Table(operations, colWidths=[38 * mm, 124 * mm])
    op_table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (0, -1), PALE_BLUE),
        ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 2 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 2 * mm),
    ]))
    story.append(op_table)
    story.append(PageBreak())

    story.append(P("3. 履歴と文字読み取りを使おう", "h1"))
    story.append(P("履歴（りれき）は、前に切り取った画像の記録です。最大50件までMacの中に残ります。"))
    story.append(keycap("option + command + H", "撮影履歴を開く"))
    story.append(Spacer(1, 3 * mm))
    history_cards = Table([
        [P("復元", "card_title"), P("前の画像を、もう一度画面へピン留めします。", "card_body")],
        [P("複数選択", "card_title"), P("command（⌘）キーを押しながらクリックすると、離れた画像を複数選べます。Shiftキーを使うと、並んだ画像をまとめて選べます。", "card_body")],
        [P("選んだ画像を保存", "card_title"), P("選んだ画像を、指定したフォルダへPNG形式でまとめて保存します。", "card_body")],
        [P("全削除", "card_title"), P("保存された履歴を全部消します。元に戻せないので注意してください。", "card_body")],
    ], colWidths=[38 * mm, 124 * mm])
    history_cards.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (0, -1), PALE_BLUE),
        ("BOX", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("INNERGRID", (0, 0), (-1, -1), 0.5, colors.HexColor("#D8DDEA")),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 3 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3 * mm),
    ]))
    story.append(history_cards)
    story.append(P("まとめて保存する手順", "h2"))
    story.append(P("履歴で画像をクリックして選びます。複数選ぶときは<b>command（⌘）</b>または<b>Shift</b>キーを使います。次に「選んだ画像を保存」を押し、保存したいフォルダを選びます。画像はPNG形式で一気に保存されます。"))
    story.append(P("画像の中の文字をコピーする", "h2"))
    story.append(P("画像を右クリックし、「文字を読み取ってコピー」を選びます。OCR（オーシーアール）という仕組みが、日本語や英語を普通の文字に変えてコピーします。メモなどで<b>command + V</b>を押すと貼り付けられます。"))
    story.append(callout("うまく読めないとき", "文字が小さい、ぼやけている、手書き、飾り文字、縦書きなどは間違えることがあります。文字が大きく、はっきり見える範囲を撮り直してみてください。", PALE_YELLOW))
    story.append(P("プライバシーについて", "h2"))
    story.append(P("撮影画像と文字認識はMacの中で処理され、自動でインターネットへ送信されません。「共有」を自分で選んだときだけ、選んだ相手やサービスへ画像が渡ります。"))
    story.append(P("履歴の保存場所：<font name='HiraginoMedium'>~/Library/Application Support/SnapPin/history</font>", "small"))
    story.append(PageBreak())

    story.append(P("4. 困ったとき・削除するとき", "h1"))
    problems = [
        ("撮影できない", "画面収録の許可がオンか確認し、SnapPinを終了して開き直してください。"),
        ("アイコンが見つからない", "Dockではなく画面上部のメニューバーを見ます。見つからなければ、アプリケーションフォルダからSnapPinを開き直します。"),
        ("ショートカットが反応しない", "別のアプリが同じキーを使っている場合があります。メニューバーのSnapPinアイコンから操作できます。"),
        ("アプリを開けない", "macOS 14以降か確認します。警告が出る場合は、配布元を信頼できるときだけ「プライバシーとセキュリティ」の「このまま開く」を使います。"),
    ]
    for title, body in problems:
        story.append(KeepTogether([P(title, "h2"), P(body)]))
    story.append(P("SnapPinを削除する", "h2"))
    story.append(step(1, "メニューバーのSnapPinアイコンから「SnapPinを終了」を選びます。"))
    story.append(step(2, "アプリケーションフォルダのSnapPin.appをゴミ箱へ入れます。"))
    story.append(step(3, "履歴も消す場合は、Finderの「移動 → フォルダへ移動」で <b>~/Library/Application Support/SnapPin</b> を開き、そのフォルダをゴミ箱へ入れます。"))
    story.append(Spacer(1, 4 * mm))
    story.append(callout(
        "この試用版について",
        "選択範囲のあとからの微調整、QRコード読み取り、画像への線や文字の書き込みには、まだ対応していません。正式なDeveloper ID署名とApple公証も未実施です。",
        PALE_YELLOW,
    ))
    story.append(Spacer(1, 6 * mm))
    story.append(P("最後まで読んでくれて、ありがとうございます。", "h2"))
    story.append(P("分からないことがあったら、配布元へ「どの画面で、何が起きたか」を伝えると、解決しやすくなります。"))

    return story


def main() -> None:
    global S
    register_fonts()
    S = styles()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    doc = BaseDocTemplate(
        str(OUTPUT),
        pagesize=A4,
        leftMargin=22 * mm,
        rightMargin=22 * mm,
        topMargin=20 * mm,
        bottomMargin=23 * mm,
        title="SnapPin 0.1.0 やさしい説明書",
        author="SnapPin",
        subject="macOSアプリ SnapPin の使い方",
    )
    frame = Frame(doc.leftMargin, doc.bottomMargin, doc.width, doc.height, id="main")
    doc.addPageTemplates([PageTemplate(id="all", frames=[frame], onPage=page_decor)])
    doc.build(build_story())
    print(f"作成完了: {OUTPUT}")


if __name__ == "__main__":
    main()

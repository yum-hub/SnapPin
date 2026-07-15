#!/usr/bin/env python3

from __future__ import annotations

from pathlib import Path

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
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
OUTPUT = ROOT / "output/pdf/SnapPin_Windows_やさしい説明書.pdf"
ICON = ROOT / "output/imagegen/SnapPin-AppIcon-1024.png"

INDIGO = colors.HexColor("#3347D7")
NAVY = colors.HexColor("#111A3D")
PALE_BLUE = colors.HexColor("#EEF2FF")
PALE_YELLOW = colors.HexColor("#FFF8DC")
PALE_RED = colors.HexColor("#FFF0EC")
INK = colors.HexColor("#17203A")
MUTED = colors.HexColor("#5F6880")


def register_fonts() -> None:
    regular = Path("/System/Library/Fonts/STHeiti Light.ttc")
    bold = Path("/System/Library/Fonts/STHeiti Medium.ttc")
    if not regular.exists() or not bold.exists():
        raise RuntimeError("説明書に必要な日本語フォントが見つかりません。")
    pdfmetrics.registerFont(TTFont("JP", str(regular), subfontIndex=0))
    pdfmetrics.registerFont(TTFont("JPBold", str(bold), subfontIndex=0))


def make_styles() -> dict[str, ParagraphStyle]:
    base = getSampleStyleSheet()
    return {
        "cover_title": ParagraphStyle(
            "cover_title", parent=base["Title"], fontName="JPBold",
            fontSize=29, leading=38, textColor=colors.white,
            alignment=TA_CENTER, wordWrap="CJK", spaceAfter=5 * mm,
        ),
        "cover_sub": ParagraphStyle(
            "cover_sub", parent=base["BodyText"], fontName="JPBold",
            fontSize=14, leading=22, textColor=colors.HexColor("#DCE4FF"),
            alignment=TA_CENTER, wordWrap="CJK",
        ),
        "h1": ParagraphStyle(
            "h1", parent=base["Heading1"], fontName="JPBold",
            fontSize=21, leading=29, textColor=NAVY, wordWrap="CJK",
            spaceAfter=4 * mm,
        ),
        "h2": ParagraphStyle(
            "h2", parent=base["Heading2"], fontName="JPBold",
            fontSize=14, leading=20, textColor=INDIGO, wordWrap="CJK",
            spaceBefore=4 * mm, spaceAfter=2 * mm,
        ),
        "body": ParagraphStyle(
            "body", parent=base["BodyText"], fontName="JP",
            fontSize=10.5, leading=18, textColor=INK, wordWrap="CJK",
            spaceAfter=2.5 * mm,
        ),
        "small": ParagraphStyle(
            "small", parent=base["BodyText"], fontName="JP",
            fontSize=8.5, leading=14, textColor=MUTED, wordWrap="CJK",
        ),
        "step_num": ParagraphStyle(
            "step_num", parent=base["BodyText"], fontName="JPBold",
            fontSize=14, leading=18, textColor=colors.white, alignment=TA_CENTER,
        ),
        "step": ParagraphStyle(
            "step", parent=base["BodyText"], fontName="JP",
            fontSize=10.5, leading=17, textColor=INK, wordWrap="CJK",
        ),
        "card_title": ParagraphStyle(
            "card_title", parent=base["BodyText"], fontName="JPBold",
            fontSize=11.5, leading=17, textColor=NAVY, wordWrap="CJK",
        ),
        "card_body": ParagraphStyle(
            "card_body", parent=base["BodyText"], fontName="JP",
            fontSize=9.5, leading=16, textColor=INK, wordWrap="CJK",
        ),
    }


STYLES: dict[str, ParagraphStyle] = {}


def p(text: str, style: str = "body") -> Paragraph:
    return Paragraph(text, STYLES[style])


def callout(title: str, body: str, background=PALE_BLUE) -> Table:
    content = [p(title, "card_title"), Spacer(1, 1.5 * mm), p(body, "card_body")]
    table = Table([[content]], colWidths=[166 * mm])
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), background),
        ("BOX", (0, 0), (-1, -1), 0.8, colors.HexColor("#D2D9F8")),
        ("LEFTPADDING", (0, 0), (-1, -1), 6 * mm),
        ("RIGHTPADDING", (0, 0), (-1, -1), 6 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 4 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4 * mm),
    ]))
    return table


def step(number: int, text: str) -> Table:
    badge = Table([[p(str(number), "step_num")]], colWidths=[10 * mm], rowHeights=[10 * mm])
    badge.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), INDIGO),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (-1, -1), 0),
        ("TOPPADDING", (0, 0), (-1, -1), 0),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 0),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
    ]))
    row = Table([[badge, p(text, "step")]], colWidths=[14 * mm, 150 * mm])
    row.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (0, 0), 4 * mm),
        ("TOPPADDING", (0, 0), (-1, -1), 2 * mm),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 2 * mm),
    ]))
    return row


def keycap(keys: str, explanation: str) -> Table:
    table = Table(
        [[p(keys, "card_title"), p(explanation, "card_body")]],
        colWidths=[52 * mm, 110 * mm],
    )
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


def decorate_page(canvas, doc) -> None:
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
        canvas.line(22 * mm, 18 * mm, width - 22 * mm, 18 * mm)
        canvas.setFont("JP", 8)
        canvas.setFillColor(MUTED)
        canvas.drawString(22 * mm, 10.5 * mm, "SnapPin 0.1.0  Windows版 やさしい説明書")
        canvas.drawRightString(width - 22 * mm, 10.5 * mm, f"{doc.page} / 4")
    canvas.restoreState()


def build_story() -> list:
    story = [Spacer(1, 28 * mm)]
    icon = Image(str(ICON), width=46 * mm, height=46 * mm)
    icon.hAlign = "CENTER"
    story += [
        icon,
        Spacer(1, 11 * mm),
        p("SnapPin 0.1.0 Windows版", "cover_title"),
        p("画面の一部を、付せんみたいに残せるアプリ", "cover_sub"),
        Spacer(1, 17 * mm),
        callout(
            "中学生でも使える説明書",
            "むずかしい言葉をできるだけ使わず、インストールから撮影までを順番に説明します。",
            colors.Color(1, 1, 1, alpha=0.95),
        ),
        Spacer(1, 11 * mm),
        p("対応：64bit版 Windows 11　Windows 10 22H2は試験対応", "cover_sub"),
        PageBreak(),
    ]

    story += [
        p("1. まずは使えるようにしよう", "h1"),
        p("ZIP（ジップ）は、アプリと説明書を小さくまとめた箱のようなものです。最初に中身を展開してから使います。"),
        step(1, "ZIPファイルを右クリックし、<b>すべて展開</b>を選びます。"),
        step(2, "展開したフォルダを開き、<b>SnapPin.exe</b>をダブルクリックします。"),
        step(3, "起動すると、画面右下の通知領域にSnapPinのアイコンが出ます。見えないときは「∧」を押します。"),
        Spacer(1, 4 * mm),
        callout(
            "青い警告画面が出たら",
            "この試用版には、発行元を証明する正式なデジタル署名がありません。<b>配布元を信頼できるときだけ</b>「詳細情報」→「実行」を選んでください。配布元が分からない場合は実行しないでください。",
            PALE_RED,
        ),
        p("SnapPinはどこにいる？", "h2"),
        p("SnapPinは普通の大きな画面を出さず、通知領域に待機します。アイコンを右クリックすると、撮影・履歴・自動起動・終了のメニューが出ます。"),
        callout(
            "ずっと使える状態にする",
            "通知領域のSnapPinアイコンを右クリックし、「Windowsログイン時に自動起動」をオンにします。次回から、Windowsへログインしたとき自動でSnapPinが開きます。",
        ),
        PageBreak(),
    ]

    story += [
        p("2. 画面を切り取ってピン留めしよう", "h1"),
        p("いちばん簡単な撮影方法", "h2"),
        step(1, "キーボードの<b>Ctrl + Alt + 2</b>を同時に押します。"),
        step(2, "残したい場所の端から端まで、マウスを押したまま動かします。これをドラッグといいます。"),
        step(3, "マウスのボタンを離すと、選んだ部分が小さな画像として画面の手前に残ります。"),
        Spacer(1, 3 * mm),
        keycap("Ctrl + Alt + 2", "範囲を選んで撮影する"),
        Spacer(1, 2 * mm),
        keycap("Esc", "範囲選択をやめる"),
        p("ピン留めした画像の操作", "h2"),
        keycap("ドラッグ", "画像を好きな場所へ移動する"),
        Spacer(1, 2 * mm),
        keycap("端・角をドラッグ", "矢印が出たら、画像の大きさを変える"),
        Spacer(1, 2 * mm),
        keycap("マウスホイール", "画像を大きくしたり小さくしたりする"),
        Spacer(1, 2 * mm),
        keycap("右クリック", "コピー、PNG保存、画像を閉じる"),
        p("履歴を見る", "h2"),
        p("<b>Ctrl + Alt + H</b>を押すと、前に撮影した画像を最大50件まで確認できます。「復元」で再表示し、「全削除」で全部消せます。"),
        callout(
            "画像はパソコン内だけで処理",
            "撮影した画像が自動でインターネットへ送られることはありません。履歴は <b>%LocalAppData%\\SnapPin\\history</b> に保存されます。",
        ),
        PageBreak(),
    ]

    story += [
        p("3. 困ったとき・削除するとき", "h1"),
    ]
    problems = [
        ("ショートカットが反応しない", "別のアプリが同じキーを使っている可能性があります。通知領域のSnapPinアイコンから「範囲を撮影」を選んでください。"),
        ("SnapPinのアイコンが見つからない", "画面右下の「∧」を押します。それでもなければSnapPin.exeをもう一度開きます。"),
        ("切り取る場所がずれる", "画面の拡大率が違う複数モニターでは、初版はずれる場合があります。まず1台の画面で試してください。"),
        ("Windowsの警告で開けない", "配布元を信頼できる場合だけ「詳細情報」から実行します。学校や会社のパソコンでは、管理者へ相談してください。"),
    ]
    for title, body in problems:
        story.append(KeepTogether([p(title, "h2"), p(body)]))
    story += [
        p("SnapPinを削除する", "h2"),
        step(1, "自動起動をオンにしている場合は、通知領域のメニューからオフにします。"),
        step(2, "通知領域のメニューから「SnapPinを終了」を選びます。"),
        step(3, "SnapPin.exeが入ったフォルダを削除します。履歴も消す場合は <b>%LocalAppData%\\SnapPin</b> を削除します。"),
        Spacer(1, 4 * mm),
        callout(
            "Windows初版で未対応の機能",
            "日本語OCR（画像の文字読み取り）、共有、選択範囲のあとからの調整、QRコード、画像への線や文字の書き込みには、まだ対応していません。正式なデジタル署名も未実施です。",
            PALE_YELLOW,
        ),
        Spacer(1, 5 * mm),
        p("分からないことがあったら、配布元へ「どの画面で、何が起きたか」を伝えてください。", "small"),
    ]
    return story


def main() -> None:
    global STYLES
    register_fonts()
    STYLES = make_styles()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    doc = BaseDocTemplate(
        str(OUTPUT),
        pagesize=A4,
        leftMargin=22 * mm,
        rightMargin=22 * mm,
        topMargin=20 * mm,
        bottomMargin=23 * mm,
        title="SnapPin 0.1.0 Windows版 やさしい説明書",
        author="SnapPin",
        subject="Windows版SnapPinの使い方",
    )
    frame = Frame(doc.leftMargin, doc.bottomMargin, doc.width, doc.height, id="main")
    doc.addPageTemplates([PageTemplate(id="all", frames=[frame], onPage=decorate_page)])
    doc.build(build_story())
    print(f"作成完了: {OUTPUT}")


if __name__ == "__main__":
    main()

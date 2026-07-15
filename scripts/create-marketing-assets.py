#!/usr/bin/env python3

from __future__ import annotations

from pathlib import Path
import glob
import struct

from PIL import Image, ImageDraw, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parent.parent
BACKGROUND = ROOT / "Resources/Marketing/x-post-background.png"
ICON_SOURCE = ROOT / "Resources/Marketing/app-icon-source.png"
ICONSET = ROOT / "Resources/AppIcon.iconset"
PROMO_OUTPUT = ROOT / "output/imagegen/snappin-x-post.png"
PROMO_COPY = ROOT / "marketing/snappin-x-post.png"
ICON_OUTPUT = ROOT / "output/imagegen/SnapPin-AppIcon-1024.png"
ICNS_OUTPUT = ROOT / "Resources/SnapPin.icns"


def japanese_font(weight: int, size: int) -> ImageFont.FreeTypeFont:
    candidates = glob.glob(f"/System/Library/Fonts/*角*W{weight}.ttc")
    if not candidates:
        raise RuntimeError("日本語フォントが見つかりません。")
    return ImageFont.truetype(candidates[0], size=size, index=0)


def make_promo() -> None:
    source = Image.open(BACKGROUND).convert("RGB")
    canvas = ImageOps.fit(source, (1600, 900), method=Image.Resampling.LANCZOS)
    canvas = canvas.convert("RGBA")

    # 左側の文字が読みやすくなるよう、背景だけをなだらかに暗くします。
    shade = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    shade_pixels = shade.load()
    for x in range(980):
        alpha = int(178 * (1 - x / 980) ** 1.7)
        for y in range(900):
            shade_pixels[x, y] = (2, 7, 25, alpha)
    canvas = Image.alpha_composite(canvas, shade)

    draw = ImageDraw.Draw(canvas)
    bold = japanese_font(8, 72)
    medium = japanese_font(6, 30)
    regular = japanese_font(3, 25)
    small = japanese_font(6, 20)
    label = japanese_font(6, 23)

    x = 84
    draw.rounded_rectangle((x, 64, x + 198, 108), radius=22, fill=(69, 92, 255, 230))
    draw.text((x + 22, 73), "macOS 14以降", font=small, fill=(255, 255, 255, 255))

    draw.text((x, 148), "画面の一部を", font=bold, fill=(255, 255, 255, 255))
    draw.text((x, 242), "そのままピン留め。", font=bold, fill=(255, 255, 255, 255))
    draw.text((x, 360), "資料を見ながら、勉強も作業もスムーズに。", font=medium, fill=(205, 220, 255, 255))

    features = ["範囲を選ぶ", "いつでも最前面", "日本語OCR"]
    y = 444
    for feature in features:
        box = draw.textbbox((0, 0), feature, font=label)
        width = box[2] - box[0] + 56
        draw.rounded_rectangle((x, y, x + width, y + 54), radius=27, fill=(10, 20, 55, 205), outline=(112, 144, 255, 150), width=2)
        draw.ellipse((x + 18, y + 20, x + 32, y + 34), fill=(255, 205, 57, 255))
        draw.text((x + 42, y + 11), feature, font=label, fill=(255, 255, 255, 255))
        y += 70

    draw.text((x, 700), "SnapPin", font=japanese_font(8, 42), fill=(255, 255, 255, 255))
    draw.text((x + 245, 716), "0.1.0", font=regular, fill=(162, 184, 235, 255))
    draw.text((x, 770), "画面の必要なところだけ、付せんのように残せます。", font=regular, fill=(196, 211, 244, 255))

    PROMO_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    PROMO_COPY.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(PROMO_OUTPUT, quality=95)
    canvas.convert("RGB").save(PROMO_COPY, quality=95)


def make_icon() -> None:
    source = Image.open(ICON_SOURCE).convert("RGBA")
    margin = max(20, int(min(source.size) * 0.025))
    source = source.crop((margin, margin, source.width - margin, source.height - margin))
    source = source.resize((1024, 1024), Image.Resampling.LANCZOS)

    mask = Image.new("L", (1024, 1024), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle((8, 8, 1016, 1016), radius=225, fill=255)
    source.putalpha(mask)

    ICON_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    source.save(ICON_OUTPUT)

    ICONSET.mkdir(parents=True, exist_ok=True)
    sizes = {
        "icon_16x16.png": 16,
        "icon_16x16@2x.png": 32,
        "icon_32x32.png": 32,
        "icon_32x32@2x.png": 64,
        "icon_128x128.png": 128,
        "icon_128x128@2x.png": 256,
        "icon_256x256.png": 256,
        "icon_256x256@2x.png": 512,
        "icon_512x512.png": 512,
        "icon_512x512@2x.png": 1024,
    }
    for name, size in sizes.items():
        source.resize((size, size), Image.Resampling.LANCZOS).save(ICONSET / name)

    # ICNSはPNGデータをサイズ別の箱に収める単純な形式です。
    # iconutilが使えないCommand Line Tools環境でも同じ結果を作れるようにします。
    chunks = [
        (b"icp4", ICONSET / "icon_16x16.png"),
        (b"icp5", ICONSET / "icon_32x32.png"),
        (b"icp6", ICONSET / "icon_32x32@2x.png"),
        (b"ic07", ICONSET / "icon_128x128.png"),
        (b"ic08", ICONSET / "icon_256x256.png"),
        (b"ic09", ICONSET / "icon_512x512.png"),
        (b"ic10", ICONSET / "icon_512x512@2x.png"),
    ]
    body = bytearray()
    for kind, path in chunks:
        png = path.read_bytes()
        body.extend(kind)
        body.extend(struct.pack(">I", len(png) + 8))
        body.extend(png)
    ICNS_OUTPUT.write_bytes(b"icns" + struct.pack(">I", len(body) + 8) + body)


if __name__ == "__main__":
    make_promo()
    make_icon()
    print(f"作成完了: {PROMO_OUTPUT}")
    print(f"作成完了: {ICON_OUTPUT}")
    print(f"作成完了: {ICNS_OUTPUT}")

#!/usr/bin/env python3
"""App Store用 iPad 13インチ プロモーション画像を生成するスクリプト"""

from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

# --- 設定 ---
# 13インチ iPad: 2064 x 2752
OUTPUT_W, OUTPUT_H = 2064, 2752
SCREENSHOT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.join(SCREENSHOT_DIR, "AppStore")

FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"
FONT_REGULAR = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

STATUS_BAR_CROP = 80

SCREENSHOTS = [
    (
        "Simulator Screenshot - iPad (A16) - 2026-03-10 at 15.54.33.png",
        "ホーム画面にメモを表示",
        "ウィジェットでいつでも確認",
    ),
    (
        "Simulator Screenshot - iPad (A16) - 2026-03-10 at 15.53.27.png",
        "シンプルで使いやすい",
        "すばやくメモを作成・編集",
    ),
    (
        "Simulator Screenshot - iPad (A16) - 2026-03-10 at 15.52.54.png",
        "メモを一覧で管理",
        "検索・並び替えもかんたん",
    ),
    (
        "Simulator Screenshot - iPad (A16) - 2026-03-10 at 15.53.14.png",
        "ウィジェットを自由にカスタマイズ",
        "フォント・カラーを自分好みに",
    ),
]

GRAD_TOP = (255, 149, 0)
GRAD_BOTTOM = (255, 94, 58)


def create_gradient_ultra_fast(width, height, top_color, bottom_color):
    strip = Image.new("RGB", (1, height))
    for y in range(height):
        ratio = y / height
        r = int(top_color[0] + (bottom_color[0] - top_color[0]) * ratio)
        g = int(top_color[1] + (bottom_color[1] - top_color[1]) * ratio)
        b = int(top_color[2] + (bottom_color[2] - top_color[2]) * ratio)
        strip.putpixel((0, y), (r, g, b))
    return strip.resize((width, height), Image.NEAREST)


def round_corners(img, radius):
    mask = Image.new("L", img.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([(0, 0), img.size], radius=radius, fill=255)
    result = img.copy()
    result.putalpha(mask)
    return result


def add_shadow(img, offset=(0, 15), blur_radius=30, shadow_color=(0, 0, 0, 80)):
    padding = blur_radius * 2
    shadow_canvas = Image.new(
        "RGBA",
        (img.width + padding * 2, img.height + padding * 2),
        (0, 0, 0, 0),
    )
    shadow_shape = Image.new("RGBA", img.size, shadow_color)
    if img.mode == "RGBA":
        shadow_shape.putalpha(img.split()[3])
    shadow_canvas.paste(
        shadow_shape,
        (padding + offset[0], padding + offset[1]),
        shadow_shape,
    )
    shadow_canvas = shadow_canvas.filter(ImageFilter.GaussianBlur(blur_radius))
    shadow_canvas.paste(img, (padding, padding), img if img.mode == "RGBA" else None)
    return shadow_canvas, padding


def generate_promo_image(screenshot_path, main_text, sub_text, output_path):
    print(f"  Processing: {os.path.basename(screenshot_path)}")

    bg = create_gradient_ultra_fast(OUTPUT_W, OUTPUT_H, GRAD_TOP, GRAD_BOTTOM)
    bg = bg.convert("RGBA")

    ss = Image.open(screenshot_path).convert("RGBA")
    ss = ss.crop((0, STATUS_BAR_CROP, ss.width, ss.height))

    # iPadスクショを出力キャンバスに合わせてリサイズ
    target_w = int(OUTPUT_W * 0.78)
    scale = target_w / ss.width
    target_h = int(ss.height * scale)
    ss = ss.resize((target_w, target_h), Image.LANCZOS)

    corner_radius = 40
    ss = round_corners(ss, corner_radius)
    ss_with_shadow, shadow_padding = add_shadow(ss)

    draw = ImageDraw.Draw(bg)

    # フォントサイズはiPad用に大きめ
    max_text_w = OUTPUT_W - 160
    main_font_size = 100
    font_main = ImageFont.truetype(FONT_BOLD, main_font_size)
    main_bbox = draw.textbbox((0, 0), main_text, font=font_main)
    while (main_bbox[2] - main_bbox[0]) > max_text_w and main_font_size > 50:
        main_font_size -= 2
        font_main = ImageFont.truetype(FONT_BOLD, main_font_size)
        main_bbox = draw.textbbox((0, 0), main_text, font=font_main)

    font_sub = ImageFont.truetype(FONT_REGULAR, 60)

    text_area_top = 180
    main_w = main_bbox[2] - main_bbox[0]
    main_x = (OUTPUT_W - main_w) // 2
    main_y = text_area_top

    sub_bbox = draw.textbbox((0, 0), sub_text, font=font_sub)
    sub_w = sub_bbox[2] - sub_bbox[0]
    sub_x = (OUTPUT_W - sub_w) // 2
    sub_y = main_y + 130

    draw.text((main_x, main_y), main_text, fill=(255, 255, 255, 255), font=font_main)
    draw.text((sub_x, sub_y), sub_text, fill=(255, 255, 255, 200), font=font_sub)

    ss_x = (OUTPUT_W - ss_with_shadow.width) // 2
    ss_y = OUTPUT_H - ss_with_shadow.height + shadow_padding + 20

    bg.paste(ss_with_shadow, (ss_x, ss_y), ss_with_shadow)

    bg_rgb = bg.convert("RGB")
    bg_rgb.save(output_path, "PNG", quality=95)
    print(f"  Saved: {output_path}")


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print("iPad 13インチ用プロモーション画像を生成中...")

    for i, (filename, main_text, sub_text) in enumerate(SCREENSHOTS, 1):
        screenshot_path = os.path.join(SCREENSHOT_DIR, filename)
        if not os.path.exists(screenshot_path):
            print(f"  WARNING: {filename} が見つかりません。スキップします。")
            continue

        output_path = os.path.join(OUTPUT_DIR, f"ipad_appstore_{i:02d}.png")
        generate_promo_image(screenshot_path, main_text, sub_text, output_path)

    print("完了!")


if __name__ == "__main__":
    main()

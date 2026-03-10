#!/usr/bin/env python3
"""App Store用プロモーション画像を生成するスクリプト"""

from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

# --- 設定 ---
OUTPUT_W, OUTPUT_H = 1284, 2778
SCREENSHOT_DIR = os.path.dirname(os.path.abspath(__file__))
OUTPUT_DIR = os.path.join(SCREENSHOT_DIR, "AppStore")

FONT_BOLD = "/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc"
FONT_REGULAR = "/System/Library/Fonts/ヒラギノ角ゴシック W3.ttc"

# ステータスバーのクロップ高さ（元画像 1206x2622 のうち上部を除去）
STATUS_BAR_CROP = 160

# 各画像の定義: (ファイル名, メインコピー, サブコピー)
SCREENSHOTS = [
    (
        "Simulator Screenshot - iPhone 17 - 2026-03-09 at 22.48.23.png",
        "ホーム画面にメモを表示",
        "ウィジェットでいつでも確認",
    ),
    (
        "Simulator Screenshot - iPhone 17 - 2026-03-09 at 22.48.43.png",
        "シンプルで使いやすい",
        "すばやくメモを作成・編集",
    ),
    (
        "Simulator Screenshot - iPhone 17 - 2026-03-09 at 22.48.48.png",
        "メモを一覧で管理",
        "検索・並び替えもかんたん",
    ),
    (
        "Simulator Screenshot - iPhone 17 - 2026-03-09 at 22.48.56.png",
        "ウィジェットを自由にカスタマイズ",
        "フォント・カラーを自分好みに",
    ),
]

# グラデーション色（オレンジ系）
GRAD_TOP = (255, 149, 0)      # 明るいオレンジ
GRAD_BOTTOM = (255, 94, 58)   # 深いオレンジ〜レッド


def create_gradient(width, height, top_color, bottom_color):
    """縦方向のグラデーション背景を生成"""
    img = Image.new("RGB", (width, height))
    for y in range(height):
        ratio = y / height
        r = int(top_color[0] + (bottom_color[0] - top_color[0]) * ratio)
        g = int(top_color[1] + (bottom_color[1] - top_color[1]) * ratio)
        b = int(top_color[2] + (bottom_color[2] - top_color[2]) * ratio)
        for x in range(width):
            img.putpixel((x, y), (r, g, b))
    return img


def create_gradient_fast(width, height, top_color, bottom_color):
    """高速なグラデーション生成"""
    base = Image.new("RGB", (width, height))
    top = Image.new("RGB", (width, height), top_color)
    bottom = Image.new("RGB", (width, height), bottom_color)
    # グラデーションマスクを作成
    mask = Image.new("L", (width, height))
    for y in range(height):
        val = int(255 * y / height)
        for x in range(width):
            mask.putpixel((x, y), val)
    base = Image.composite(bottom, top, mask)
    return base


def create_gradient_ultra_fast(width, height, top_color, bottom_color):
    """さらに高速なグラデーション生成（1px幅 → リサイズ）"""
    # 1px幅の縦グラデーションを作成
    strip = Image.new("RGB", (1, height))
    for y in range(height):
        ratio = y / height
        r = int(top_color[0] + (bottom_color[0] - top_color[0]) * ratio)
        g = int(top_color[1] + (bottom_color[1] - top_color[1]) * ratio)
        b = int(top_color[2] + (bottom_color[2] - top_color[2]) * ratio)
        strip.putpixel((0, y), (r, g, b))
    return strip.resize((width, height), Image.NEAREST)


def round_corners(img, radius):
    """画像に角丸を適用"""
    mask = Image.new("L", img.size, 0)
    draw = ImageDraw.Draw(mask)
    draw.rounded_rectangle([(0, 0), img.size], radius=radius, fill=255)
    result = img.copy()
    result.putalpha(mask)
    return result


def add_shadow(img, offset=(0, 15), blur_radius=30, shadow_color=(0, 0, 0, 80)):
    """ドロップシャドウを追加"""
    # シャドウ用の大きなキャンバス
    padding = blur_radius * 2
    shadow_canvas = Image.new(
        "RGBA",
        (img.width + padding * 2, img.height + padding * 2),
        (0, 0, 0, 0),
    )
    # シャドウの形状を配置
    shadow_shape = Image.new("RGBA", img.size, shadow_color)
    if img.mode == "RGBA":
        shadow_shape.putalpha(img.split()[3])
    shadow_canvas.paste(
        shadow_shape,
        (padding + offset[0], padding + offset[1]),
        shadow_shape,
    )
    # ぼかし
    shadow_canvas = shadow_canvas.filter(ImageFilter.GaussianBlur(blur_radius))
    # 元画像を重ねる
    shadow_canvas.paste(img, (padding, padding), img if img.mode == "RGBA" else None)
    return shadow_canvas, padding


def generate_promo_image(screenshot_path, main_text, sub_text, output_path):
    """1枚のプロモーション画像を生成"""
    print(f"  Processing: {os.path.basename(screenshot_path)}")

    # 背景グラデーション
    bg = create_gradient_ultra_fast(OUTPUT_W, OUTPUT_H, GRAD_TOP, GRAD_BOTTOM)
    bg = bg.convert("RGBA")

    # スクリーンショットを読み込み・クロップ
    ss = Image.open(screenshot_path).convert("RGBA")
    # ステータスバーを除去
    ss = ss.crop((0, STATUS_BAR_CROP, ss.width, ss.height))

    # スクリーンショットをリサイズ（出力幅の約78%）
    target_w = int(OUTPUT_W * 0.78)
    scale = target_w / ss.width
    target_h = int(ss.height * scale)
    ss = ss.resize((target_w, target_h), Image.LANCZOS)

    # 角丸適用
    corner_radius = 40
    ss = round_corners(ss, corner_radius)

    # シャドウ追加
    ss_with_shadow, shadow_padding = add_shadow(ss)

    # テキスト描画
    draw = ImageDraw.Draw(bg)

    # メインテキストのフォントサイズを自動調整（左右マージン確保）
    max_text_w = OUTPUT_W - 100  # 左右50pxずつマージン
    main_font_size = 80
    font_main = ImageFont.truetype(FONT_BOLD, main_font_size)
    main_bbox = draw.textbbox((0, 0), main_text, font=font_main)
    while (main_bbox[2] - main_bbox[0]) > max_text_w and main_font_size > 40:
        main_font_size -= 2
        font_main = ImageFont.truetype(FONT_BOLD, main_font_size)
        main_bbox = draw.textbbox((0, 0), main_text, font=font_main)

    font_sub = ImageFont.truetype(FONT_REGULAR, 48)

    # テキスト位置（上部）
    text_area_top = 160
    main_w = main_bbox[2] - main_bbox[0]
    main_x = (OUTPUT_W - main_w) // 2
    main_y = text_area_top

    sub_bbox = draw.textbbox((0, 0), sub_text, font=font_sub)
    sub_w = sub_bbox[2] - sub_bbox[0]
    sub_x = (OUTPUT_W - sub_w) // 2
    sub_y = main_y + 110

    # テキスト描画（白文字）
    draw.text((main_x, main_y), main_text, fill=(255, 255, 255, 255), font=font_main)
    draw.text((sub_x, sub_y), sub_text, fill=(255, 255, 255, 200), font=font_sub)

    # スクリーンショットを配置（テキストの下、下寄せ）
    ss_x = (OUTPUT_W - ss_with_shadow.width) // 2
    # 下端に合わせつつ少しだけ余白を残す
    ss_y = OUTPUT_H - ss_with_shadow.height + shadow_padding + 20

    bg.paste(ss_with_shadow, (ss_x, ss_y), ss_with_shadow)

    # PNG保存
    bg_rgb = bg.convert("RGB")
    bg_rgb.save(output_path, "PNG", quality=95)
    print(f"  Saved: {output_path}")


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    print("App Store用プロモーション画像を生成中...")

    for i, (filename, main_text, sub_text) in enumerate(SCREENSHOTS, 1):
        screenshot_path = os.path.join(SCREENSHOT_DIR, filename)
        if not os.path.exists(screenshot_path):
            print(f"  WARNING: {filename} が見つかりません。スキップします。")
            continue

        output_path = os.path.join(OUTPUT_DIR, f"appstore_{i:02d}.png")
        generate_promo_image(screenshot_path, main_text, sub_text, output_path)

    print("完了!")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""生成足扑图标：白底/黑底 + 绿色足球与「足」字，iOS 18 三变体。

若三张 PNG 已存在则跳过（CI 不覆盖已提交的设计稿）。
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
ICON_DIR = os.path.join(ROOT, "Resources", "Assets.xcassets", "AppIcon.appiconset")
SIZE = 1024

FONT_CANDIDATES = [
    "/System/Library/Fonts/PingFang.ttc",
    "/System/Library/Fonts/STHeiti Medium.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/truetype/noto/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]


def load_font(size):
    for path in FONT_CANDIDATES:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default()


def draw_ball(draw, cx, cy, r, line_color, fill_color):
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill_color, outline=line_color, width=14)
    # 中央五边形
    pts = []
    for i in range(5):
        angle = -math.pi / 2 + i * 2 * math.pi / 5
        pts.append((cx + r * 0.38 * math.cos(angle), cy + r * 0.38 * math.sin(angle)))
    draw.polygon(pts, fill=line_color)
    # 五边形顶点向外辐射线
    for (x, y) in pts:
        dx, dy = x - cx, y - cy
        norm = math.hypot(dx, dy) or 1
        draw.line([x, y, cx + dx / norm * r * 0.97, cy + dy / norm * r * 0.97],
                  fill=line_color, width=10)


def make(bg, ball_line, ball_fill, text_color, path):
    img = Image.new("RGB", (SIZE, SIZE), bg)
    draw = ImageDraw.Draw(img)
    draw_ball(draw, SIZE // 2, 400, 250, ball_line, ball_fill)
    font = load_font(300)
    draw.text((SIZE // 2, 800), "足", font=font, fill=text_color, anchor="mm")
    img.save(path)
    print("wrote", path)


def main():
    os.makedirs(ICON_DIR, exist_ok=True)
    targets = {
        "icon-1024.png": ((255, 255, 255), (16, 120, 60), (255, 255, 255), (16, 120, 60)),
        "icon-1024-dark.png": ((0, 0, 0), (46, 204, 113), (0, 0, 0), (46, 204, 113)),
        "icon-1024-tinted.png": ((0, 0, 0), (200, 200, 200), (0, 0, 0), (200, 200, 200)),
    }
    if all(os.path.exists(os.path.join(ICON_DIR, name)) for name in targets):
        print("icons exist, skip")
        return
    for name, (bg, line, fill, text) in targets.items():
        make(bg, line, fill, text, os.path.join(ICON_DIR, name))


if __name__ == "__main__":
    main()

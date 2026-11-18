# -*- coding: utf-8 -*-
"""一次性：App 图标 4K 源图 -> 五档 mipmap + adaptive icon 前景/背景。
用法：python tools/make_icons.py
"""
from pathlib import Path
from PIL import Image

SRC = Path(r"D:\chenxu.joey\Downloads\l98b3do5pbh3njsdjqi5yqrtgzubta5odsrltkp2eqq-4m-w2048-h2048.png")
RES = Path(__file__).resolve().parent.parent / "android" / "app" / "src" / "main" / "res"

SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

img = Image.open(SRC).convert("RGBA")
img = img.resize((512, 512), Image.LANCZOS)  # 统一基准

# 1) 普通启动图标（launcher 直接可见的）
for folder, size in SIZES.items():
    out = RES / folder / "ic_launcher.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    img.resize((size, size), Image.LANCZOS).save(out)
    print(f"[ok] {out} ({size}px)")

# 2) 圆形图标（部分 launcher 用）
for folder, size in SIZES.items():
    out = RES / folder / "ic_launcher_round.png"
    mask = Image.new("L", (size, size), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
    square = img.resize((size, size), Image.LANCZOS)
    round_icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    round_icon.paste(square, (0, 0), mask)
    round_icon.save(out)

# 3) Adaptive icon：前景 = 图标内容缩到 66%（安全区），背景 = 墨绿纯色
fg = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
inner = img.resize((340, 340), Image.LANCZOS)  # 66% 安全区
fg.paste(inner, (86, 86), inner if inner.mode == "RGBA" else None)
for folder, size in SIZES.items():
    out = RES / folder / "ic_launcher_foreground.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    fg.resize((size, size), Image.LANCZOS).save(out)

# adaptive 背景常驻：墨绿（与图标本体一致），9-patch 太重不需要，同尺寸纯色
bg = Image.new("RGBA", (512, 512), (45, 90, 74, 255))  # #2D5A4A 墨绿
for folder, size in SIZES.items():
    out = RES / folder / "ic_launcher_background.png"
    bg.resize((size, size), Image.NEAREST).save(out)

print("[done] all icons")

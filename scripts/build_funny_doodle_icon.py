# -*- coding: utf-8 -*-
"""在 CI 中生成饱和滑稽简笔画 App 图标全套尺寸（仅依赖 Pillow）"""
import os, json, math, random
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICONSET = os.path.join(ROOT, "FunnyDoodleTranslator", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(ICONSET, exist_ok=True)

def make_icon():
    S = 1024
    img = Image.new("RGB", (S, S))
    px = img.load()
    for y in range(S):
        for x in range(S):
            t = (x + y) / (2 * S)
            r = int(255 - 30 * t)
            g = int(150 - 120 * t + 25 * math.sin(t * math.pi))
            b = int(70 + 130 * t)
            px[x, y] = (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
    d = ImageDraw.Draw(img)
    random.seed(2026)
    for _ in range(38):
        cx, cy = random.randint(60, S-60), random.randint(60, S-60)
        if 230 < cx < 790 and 180 < cy < 860:
            continue
        rr = random.randint(8, 26)
        col = random.choice([(255, 231, 86), (86, 240, 210), (255, 255, 255), (120, 210, 255)])
        d.ellipse([cx-rr, cy-rr, cx+rr, cy+rr], fill=col)
    W, INK = (255, 255, 255), (48, 32, 60)
    d.ellipse([318, 196, 706, 584], fill=W, outline=INK, width=26)
    d.ellipse([392, 330, 470, 424], fill=W, outline=INK, width=18)
    d.ellipse([548, 314, 638, 414], fill=W, outline=INK, width=18)
    d.ellipse([424, 356, 456, 398], fill=INK)
    d.ellipse([580, 342, 616, 388], fill=INK)
    d.arc([404, 420, 620, 540], start=12, end=168, fill=INK, width=22)
    d.ellipse([350, 430, 402, 466], fill=(255, 120, 150))
    d.ellipse([626, 424, 678, 460], fill=(255, 120, 150))
    d.line([(512, 584), (500, 760)], fill=W, width=40, joint="curve")
    d.line([(500, 640), (276, 545), (208, 470)], fill=W, width=36, joint="curve")
    d.line([(500, 640), (736, 560), (812, 486)], fill=W, width=36, joint="curve")
    d.line([(500, 760), (356, 902)], fill=W, width=38, joint="curve")
    d.line([(500, 760), (660, 896)], fill=W, width=38, joint="curve")
    for cx, cy in [(200, 462), (820, 478), (344, 910), (672, 904)]:
        d.ellipse([cx-30, cy-30, cx+30, cy+30], fill=W, outline=INK, width=12)
    d.rounded_rectangle([700, 120, 940, 256], radius=44, fill=(255, 231, 86), outline=INK, width=18)
    d.polygon([(740, 246), (712, 316), (800, 254)], fill=(255, 231, 86), outline=INK)
    d.line([(768, 164), (786, 214)], fill=INK, width=18)
    d.ellipse([780, 224, 798, 242], fill=INK)
    d.line([(854, 164), (854, 214)], fill=INK, width=18)
    d.ellipse([846, 224, 864, 242], fill=INK)
    return img

icon = make_icon()
icon.save(os.path.join(ICONSET, "icon_1024.png"))
sizes = [
    ("icon_20@2x.png", 40), ("icon_20@3x.png", 60),
    ("icon_29@2x.png", 58), ("icon_29@3x.png", 87),
    ("icon_40@2x.png", 80), ("icon_40@3x.png", 120),
    ("icon_60@2x.png", 120), ("icon_60@3x.png", 180),
]
entries = []
for fn, px in sizes:
    icon.resize((px, px), Image.LANCZOS).save(os.path.join(ICONSET, fn))
    base = fn.split("@")[0].replace("icon_", "")
    entries.append({"idiom": "iphone", "size": f"{base}x{base}",
                    "scale": "@2x" if "@2x" in fn else "@3x", "filename": fn})
entries.append({"idiom": "ios-marketing", "size": "1024x1024", "scale": "1x", "filename": "icon_1024.png"})
with open(os.path.join(ICONSET, "Contents.json"), "w", encoding="utf-8") as f:
    json.dump({"images": entries, "info": {"author": "xcode", "version": 1}}, f, indent=2)
print("generated", len(entries), "icons")

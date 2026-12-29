#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成《战国争霸棋》iOS App 图标（全部尺寸，RGB 无透明通道，符合 App Store 要求）。

用法（Mac 终端）：
    cd <本脚本所在目录>
    python3 generate_icons.py

只使用 Python 标准库，无需 pip 安装任何依赖。
如需换成自己的图标，直接把 1024x1024 的 PNG 覆盖写入
ZhanguoChess/ZhanguoChess/Assets.xcassets/AppIcon.appiconset/Icon-1024.png，
再配合其他尺寸即可（也可让设计师按 Contents.json 中的尺寸表导出）。
"""

import json
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
# 同时兼容两种目录布局：
#   1. GitHub 仓库 zhanguo/ 下的单层结构：ZhanguoChess/Assets.xcassets/AppIcon.appiconset
#   2. 本地 outputs/ios 下的双层结构：ZhanguoChess/ZhanguoChess/Assets.xcassets/AppIcon.appiconset
ICONSET = None
for _rel in (
    ("ZhanguoChess", "Assets.xcassets", "AppIcon.appiconset"),
    ("ZhanguoChess", "ZhanguoChess", "Assets.xcassets", "AppIcon.appiconset"),
):
    _candidate = os.path.join(HERE, *_rel)
    if os.path.isfile(os.path.join(_candidate, "Contents.json")):
        ICONSET = _candidate
        break
if ICONSET is None:
    raise SystemExit("未找到 AppIcon.appiconset/Contents.json，请检查工程目录结构")

# “王”字点阵（11 列 x 9 行）
WANG_BITMAP = [
    "00000000000",
    "11111111111",
    "00000100000",
    "00000100000",
    "01111111110",
    "00000100000",
    "00000100000",
    "11111111111",
    "00000000000",
]


def mix(c1, c2, t):
    return tuple(int(a + (b - a) * t) for a, b in zip(c1, c2))


def render_rgb(size):
    """按归一化矢量坐标渲染图标，返回 RGB 字节串。"""
    ss = 1 if size >= 300 else 3  # 小尺寸 3x 超采样抗锯齿
    big = size * ss
    buf = bytearray(big * big * 3)

    bg_top = (246, 232, 200)
    bg_bot = (224, 193, 126)
    line_col = (139, 105, 20)
    gold = (196, 154, 60)
    red = (220, 38, 38)
    dark_red = (140, 24, 24)
    white = (255, 250, 240)

    cx = cy = big / 2.0
    radius = big * 0.315
    border = big * 0.018

    # 棋盘网格归一化范围
    grid_lo, grid_hi = 0.13, 0.87
    grid_lines = 8
    grid_w = max(1.0, big * 0.006)

    # “王”字区域
    gw = big * 0.34
    gh = gw * (len(WANG_BITMAP) / 11.0)
    gx0, gy0 = cx - gw / 2, cy - gh / 2
    cell_w, cell_h = gw / 11.0, gh / len(WANG_BITMAP)

    for y in range(big):
        ny = y / big
        base = mix(bg_top, bg_bot, ny)
        # 中心柔光
        for x in range(big):
            nx = x / big
            r = mix(base, (255, 246, 224), 0.28 * (1 - min(1.0, math.hypot(nx - 0.5, ny - 0.42) * 1.4)))

            # 外框金线
            m = 0.035
            if (m - 0.005 <= nx <= m + 0.005 or 1 - m - 0.005 <= nx <= 1 - m + 0.005) and (m <= ny <= 1 - m):
                r = mix(r, gold, 0.9)
            elif (m - 0.005 <= ny <= m + 0.005 or 1 - m - 0.005 <= ny <= 1 - m + 0.005) and (m <= nx <= 1 - m):
                r = mix(r, gold, 0.9)

            # 棋盘网格（中央棋子会盖住）
            for k in range(grid_lines + 1):
                p = grid_lo + (grid_hi - grid_lo) * k / grid_lines
                if abs(nx - p) * big <= grid_w or abs(ny - p) * big <= grid_w:
                    if grid_lo <= nx <= grid_hi and grid_lo <= ny <= grid_hi:
                        r = mix(r, line_col, 0.35)
                        break

            # 中央红色棋子
            d = math.hypot(x - cx, y - cy)
            if d <= radius:
                if d >= radius - border:
                    r = dark_red
                elif d <= radius * 0.82:
                    r = mix(red, (255, 110, 90), 0.18 * max(0.0, 1 - math.hypot(nx - 0.40, ny - 0.34) * 3))
                else:
                    r = red

                # 白色内环
                if abs(d - radius * 0.78) <= big * 0.004:
                    r = mix(r, white, 0.65)

                # “王”字
                col = int((x - gx0) / cell_w)
                row = int((y - gy0) / cell_h)
                if 0 <= row < len(WANG_BITMAP) and 0 <= col < 11 and WANG_BITMAP[row][col] == "1":
                    r = white

            idx = (y * big + x) * 3
            buf[idx] = r[0]
            buf[idx + 1] = r[1]
            buf[idx + 2] = r[2]

    if ss == 1:
        return bytes(buf)

    # 下采样
    out = bytearray(size * size * 3)
    n = ss * ss
    for y in range(size):
        for x in range(size):
            acc = [0, 0, 0]
            for dy in range(ss):
                for dx in range(ss):
                    i = ((y * ss + dy) * big + (x * ss + dx)) * 3
                    acc[0] += buf[i]
                    acc[1] += buf[i + 1]
                    acc[2] += buf[i + 2]
            o = (y * size + x) * 3
            out[o] = acc[0] // n
            out[o + 1] = acc[1] // n
            out[o + 2] = acc[2] // n
    return bytes(out)


def png_chunk(tag, data):
    return (
        struct.pack(">I", len(data))
        + tag
        + data
        + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    )


def write_png(path, size, rgb):
    raw = b"".join(b"\x00" + rgb[y * size * 3:(y + 1) * size * 3] for y in range(size))
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)  # 8-bit RGB, 无 alpha
    data = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(raw, 9))
        + png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(data)


def main():
    contents_path = os.path.join(ICONSET, "Contents.json")
    with open(contents_path, "r", encoding="utf-8") as f:
        contents = json.load(f)

    cache = {}
    for item in contents["images"]:
        w_str, h_str = item["size"].split("x")
        scale = float(item["scale"].rstrip("x"))
        # App Icon 实际像素 = size * scale（如 83.5x83.5 @2x = 167x167，60x60 @3x = 180x180）
        px = int(round(float(w_str) * scale))
        assert w_str == h_str, "App 图标必须为正方形"
        if px not in cache:
            cache[px] = render_rgb(px)
        out_path = os.path.join(ICONSET, item["filename"])
        write_png(out_path, px, cache[px])
        print("generated %-16s %4dx%-4d" % (item["filename"], px, px))

    print("\n完成：共生成 %d 个图标文件（RGB，无透明通道）。" % len(contents["images"]))


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成《战国争霸棋》iOS App 图标（全部 18 种尺寸，8-bit RGB，无透明通道）。

设计：青铜方鼎「问鼎中原」+ 鎏金棋盘格 + 朱砂宝石 + 战国云雷纹（1024 主图 icon_master.png）。

用法：
    python3 generate_icons.py

仅使用 Python 标准库，无需 Pillow 或任何 pip 依赖：
从同目录 icon_master.png 解码像素，按面积平均（box filter）缩放到每种尺寸，
再以 8-bit RGB PNG 写回 AppIcon.appiconset，完全符合 App Store 图标规范。
"""

import json
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
MASTER = os.path.join(HERE, "icon_master.png")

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
    raise SystemExit("AppIcon.appiconset/Contents.json not found")


def paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def read_png_rgb(path):
    """解码 8-bit RGB / RGBA 非隔行 PNG，返回 (width, height, rgb_bytes)。"""
    with open(path, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG file: " + path)

    pos = 8
    width = height = bit_depth = color_type = interlace = None
    idat = bytearray()
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            width, height, bit_depth, color_type, comp, filt, interlace = struct.unpack(
                ">IIBBBBB", chunk
            )
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
    if bit_depth != 8 or color_type not in (2, 6) or interlace != 0:
        raise ValueError("need 8-bit non-interlaced RGB/RGBA PNG")

    channels = 3 if color_type == 2 else 4
    stride = width * channels
    raw = zlib.decompress(bytes(idat))
    out = bytearray(height * stride)
    prev = bytearray(stride)
    p = 0
    for y in range(height):
        ftype = raw[p]
        p += 1
        line = bytearray(raw[p:p + stride])
        p += stride
        if ftype == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                line[i] = (line[i] + paeth(a, b, c)) & 0xFF
        elif ftype != 0:
            raise ValueError("unsupported PNG filter: %d" % ftype)
        out[y * stride:(y + 1) * stride] = line
        prev = line

    if channels == 3:
        return width, height, bytes(out)
    rgb = bytearray(width * height * 3)
    for i in range(width * height):
        rgb[i * 3:i * 3 + 3] = out[i * 4:i * 4 + 3]
    return width, height, bytes(rgb)


def resize_box(src_w, src_h, src, dst_size):
    """面积平均缩放（适合任意缩小比例，抗锯齿且不引入外部依赖）。"""
    out = bytearray(dst_size * dst_size * 3)
    sx = src_w / float(dst_size)
    sy = src_h / float(dst_size)
    for dy in range(dst_size):
        y0, y1 = dy * sy, (dy + 1) * sy
        iy0, iy1 = int(y0), min(src_h, int(y1) + 1)
        wy = [max(0.0, min(i + 1.0, y1) - max(i, y0)) for i in range(iy0, iy1)]
        sy_sum = sum(wy)
        for dx in range(dst_size):
            x0, x1 = dx * sx, (dx + 1) * sx
            ix0, ix1 = int(x0), min(src_w, int(x1) + 1)
            wx = [max(0.0, min(i + 1.0, x1) - max(i, x0)) for i in range(ix0, ix1)]
            sx_sum = sum(wx)
            r = g = b = 0.0
            for j, iy in enumerate(range(iy0, iy1)):
                wyj = wy[j] / sy_sum
                row = iy * src_w * 3
                for i, ix in enumerate(range(ix0, ix1)):
                    w = wx[i] / sx_sum * wyj
                    k = row + ix * 3
                    r += src[k] * w
                    g += src[k + 1] * w
                    b += src[k + 2] * w
            o = (dy * dst_size + dx) * 3
            out[o] = int(r + 0.5)
            out[o + 1] = int(g + 0.5)
            out[o + 2] = int(b + 0.5)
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
    ihdr = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)  # 8-bit RGB, no alpha
    data = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(raw, 9))
        + png_chunk(b"IEND", b"")
    )
    with open(path, "wb") as f:
        f.write(data)


def main():
    if not os.path.isfile(MASTER):
        raise SystemExit("icon_master.png not found next to generate_icons.py")
    sw, sh, src = read_png_rgb(MASTER)
    with open(os.path.join(ICONSET, "Contents.json"), "r", encoding="utf-8") as f:
        contents = json.load(f)

    cache = {}
    for item in contents["images"]:
        w_str, h_str = item["size"].split("x")
        scale = float(item["scale"].rstrip("x"))
        # App Icon 实际像素 = size * scale（如 83.5 @2x -> 167, 60 @3x -> 180）
        px = int(round(float(w_str) * scale))
        assert w_str == h_str, "App icons must be square"
        if px not in cache:
            cache[px] = src if px == sw else resize_box(sw, sh, src, px)
        out_path = os.path.join(ICONSET, item["filename"])
        write_png(out_path, px, cache[px])
        print("generated %-16s %4dx%-4d" % (item["filename"], px, px))

    print("\nDone: %d RGB icons (no alpha) from icon_master.png." % len(contents["images"]))


if __name__ == "__main__":
    main()

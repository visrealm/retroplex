#!/usr/bin/env python3
#
# Project: retroplex
#
# Copyright (c) 2026 Troy Schrapel
#
# This code is licensed under the MIT license
#
# https://github.com/visrealm/retroplex
#
"""Convert the slurp frames (res/slurp.png) to CVBasic DATA for the GPU.

Usage: slurp_to_bas.py slurp.png palette.bas output.bas

One row of 16x16 frames for each thing Murphy can slurp. Each frame becomes 100
bytes: 32 for each of the three bitplanes (four 8x8 patterns, ordered top left,
bottom left, top right, bottom right), then an attribute for each quarter, in
the order the advanced tile map wants them (top left, top right, bottom left,
bottom right). Each quarter gets whichever palette suits it best.
"""
import re
import sys

from PIL import Image


def load_palettes(path):
    data = [int(b, 16) for b in re.findall(r"\$([0-9A-Fa-f]{2})", open(path).read())]
    colors = [tuple(17 * c for c in (data[i], data[i + 1] >> 4, data[i + 1] & 15))
              for i in range(0, 128, 2)]
    return [colors[i:i + 8] for i in range(0, 64, 8)]


def distance(a, b):
    return sum(w * (x - y) ** 2 for w, x, y in zip((3, 4, 3), a, b))


def convert(quarter, palettes):
    """The best palette for these 64 pixels, and their colours in it."""
    best = None
    for number, palette in enumerate(palettes):
        nearest = [min((distance(p, c), i) for i, c in enumerate(palette)) for p in quarter]
        error = sum(n[0] for n in nearest)
        if best is None or error < best[0]:
            best = (error, number, [n[1] for n in nearest])
    return best[1:]


def main(source, palette_path, output):
    palettes = load_palettes(palette_path)
    image = Image.open(source).convert("RGB")
    lines = ["' Generated from slurp.png by tools/slurp_to_bas.py", "", "slurp:"]
    for top in range(0, image.height, 16):
        for left in range(0, image.width, 16):
            quarters = [convert([image.getpixel((left + dx + x, top + dy + y))
                                 for y in range(8) for x in range(8)], palettes)
                        for dx in (0, 8) for dy in (0, 8)]
            data = [sum((pixels[row * 8 + x] >> plane & 1) << (7 - x) for x in range(8))
                    for plane in range(3) for _, pixels in quarters for row in range(8)]
            data += [quarters[i][0] * 2 for i in (0, 2, 1, 3)]
            lines.append("  ' row %d, frame %d" % (top // 16, left // 16))
            for i in range(0, len(data), 16):
                lines.append("  DATA BYTE " + ", ".join("$%02X" % b for b in data[i:i + 16]))
    open(output, "w", newline="\r\n").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main(*sys.argv[1:])

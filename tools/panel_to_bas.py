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
"""Convert the status panel (res/panel_128.png) to CVBasic DATA.

Usage: panel_to_bas.py panel_128.png output.bas

Two pixels to a byte. The first 16 pixels are only there to show the palette, so they
come out as zeros.
"""
import sys

from PIL import Image


def main(source, output):
    pixels = [0] * 16 + list(Image.open(source).tobytes())[16:]
    data = [a << 4 | b for a, b in zip(pixels[::2], pixels[1::2])]
    lines = ["' Generated from panel_128.png (128x24), 4-bit packed",
             "' First 16 pixels define palette; palette pixels output as $00", "panel:"]
    for i in range(0, len(data), 16):
        lines.append("DATA BYTE " + ",".join("$%02X" % b for b in data[i:i + 16]))
    open(output, "w", newline="\r\n").write("\n".join(lines))


if __name__ == "__main__":
    main(*sys.argv[1:])

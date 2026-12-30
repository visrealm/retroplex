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
"""Make the glossy version of the instruction booklet from MANUAL.md.

Usage: manual_to_pdf.py [output.pdf] [--light] [--browser path] [--html path]

A5, one section to a page, with a cover and a contents page in front. The headings are in
the game's own typeface. Needs Python-Markdown and Pillow, and Edge or Chrome to print it.
"""
import argparse
import base64
import html
import io
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import markdown
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
PICTURES = ROOT / "docs/manual"
BROWSERS = [
    "msedge", "google-chrome", "chromium", "chrome",
    "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    "C:/Program Files/Google/Chrome/Application/chrome.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
]

# what to fill the rest of a page with: pictures, and how wide in mm
ART = {
    "the-story-so-far": [("infotron", 17), ("murphy", 52), ("infotron", 17)],
    "what-you-will-need": [("ram-chip", 24), ("terminal", 34), ("ram-chip", 24)],
    "loading-instructions": [("red-disk", 17), ("orange-disk", 17), ("yellow-disk", 17)],
    "the-screen": [("chaos", 98)],
    "your-mission": [("murphy", 24), ("infotron", 24), ("exit", 24)],
    "gravity-and-other-inconveniences": [("port", 26), ("murphy", 26), ("zonk", 26)],
    "hints-and-tips": [("electron", 20), ("snik-snak", 20), ("bug", 20)],
    "if-something-goes-wrong": [("snik-snak", 20), ("murphy", 32), ("electron", 20)],
}

CSS = """
@page { size: 148mm 210mm; margin: 0 }
* { box-sizing: border-box; -webkit-print-color-adjust: exact; print-color-adjust: exact }
body { margin: 0; font: 9.2pt/1.42 "Trebuchet MS", "Segoe UI", sans-serif; color: #1b1b2b }
.page { position: relative; width: 148mm; height: 210mm; overflow: hidden; break-after: page;
        display: flex; flex-direction: column; background: linear-gradient(#fff, #fff 60%, #e6f3ec) }
.page:last-child { break-after: auto }
.strip { height: 4mm; flex: none; background: url(@base@) 0 0 / 4mm 4mm }
header { position: relative; flex: none; height: 21mm; padding: 0 10mm; display: flex; align-items: center;
         background: linear-gradient(#3b4a8c, #141a45 49%, #05071c 51%, #10163c) }
h2, h1 { margin: 0; font-size: 1pt; color: transparent }
header svg { max-width: 128mm; height: 7.5mm; display: block }
main { flex: 1; min-height: 0; padding: 5mm 10mm 2mm; display: flex; flex-direction: column }
footer { flex: none; height: 10mm; padding: 0 10mm; display: flex; justify-content: space-between; align-items: center;
         font-size: 7.5pt; letter-spacing: .12em; color: #fff; background: linear-gradient(#2a3570, #0a0e2c) }
footer b { font-size: 11pt; letter-spacing: 0; color: #ffd21a }
p { margin: 0 0 2.4mm } ul, ol { margin: 0 0 2.4mm; padding-left: 5.5mm } li { margin-bottom: 1.1mm }
h3 { margin: 1mm 0 2mm; font-size: 11pt; color: #c01810 }
a { color: inherit; text-decoration: none }
b, strong { color: #a81410 }
code { font: bold 8.2pt Consolas, monospace; padding: .2mm 1.2mm; border-radius: 1mm; white-space: nowrap;
       color: #fff; background: linear-gradient(#56649f, #1c2456) }
blockquote { margin: 1mm 0 3mm; padding: 2.5mm 4mm; border-radius: 2.5mm; border: .4mm solid #e0a800;
             background: linear-gradient(#fffbe0, #ffe98a) } blockquote p { margin: 0 }
table { width: 100%; margin: 0 0 3mm; border-collapse: separate; border-spacing: 0; border: .4mm solid #1c2456;
        border-radius: 2.5mm; overflow: hidden }
th { color: #ffd21a; text-align: left; background: linear-gradient(#3b4a8c, #141a45) }
td, th { padding: 1.25mm 2.2mm; vertical-align: middle } tr:nth-child(even) td { background: #dff0e6 }
td img { display: block; width: 11mm; border-radius: 1.5mm }
td:has(img) { width: 15mm } td:has(img) + td { width: 27mm }
#controls table { font-size: 8.2pt } #controls td, #controls th { padding: 1.1mm 1.6mm }
.centre { text-align: center } .centre p { margin: 0 0 1.5mm; font-size: 8.5pt }
.shot { border: 1.2mm solid #fff; outline: .3mm solid #888; border-radius: .6mm; width: 98mm }
#things-you-will-meet .shot { width: 74mm }
#hints-and-tips main { font-size: 10pt }
#controls td:nth-child(2), .together { white-space: nowrap }
main > p > img { width: 100%; border-radius: 1.5mm }
.art { flex: 1; min-height: 0; display: flex; justify-content: space-evenly; align-items: center }
#your-mission main { font-size: 13pt } #your-mission strong { font-size: 17pt }
#the-story-so-far { font-size: 12pt } #gravity-and-other-inconveniences { font-size: 11pt }
#what-you-will-need { font-size: 11.5pt }
#contents table { border: 0; font-size: 10.8pt } #contents td { padding: 1.75mm 3mm; font-weight: bold }
#contents blockquote { margin-top: 5mm; text-align: center; font-size: 10pt }
#contents td:last-child { text-align: right; color: #a81410 }

.page.dark { color: #fff; background: radial-gradient(circle at 50% 42%, #2b7bd0, #17246f 45%, #04051a 85%) }
.dark b, .dark strong { color: #ffd21a }
.floor { left: 0; bottom: 0; width: 148mm }
.cover > * { position: absolute }
.cover .logo { left: 9mm; top: 15mm; width: 130mm }
.cover .title { left: 0; right: 0; top: 48mm; text-align: center } .title svg { height: 5mm }
.cover .screen { left: 20mm; top: 65mm; width: 104mm; transform: rotate(-4deg); border: 2mm solid #fff;
                 border-radius: 2mm; overflow: hidden; background: #000 }
.screen img { display: block; width: 100% }
.cover .burst { right: 3mm; top: 52mm; width: 42mm; transform: rotate(12deg) }
.cover .chip { left: 9mm; top: 154mm; width: 78mm; transform: rotate(-4deg) }
.cover .hero { right: 7mm; bottom: 24mm; width: 48mm }
.cover .machines { left: 0; right: 0; bottom: 0; padding: 3.2mm 0; text-align: center; font-weight: bold; font-size: 9pt;
                   letter-spacing: .04em; background: linear-gradient(#e8362a, #a80f0a 49%, #800500 51%, #b01510) }
.back main { justify-content: center; padding: 12mm 14mm; text-align: center; font-size: 11pt; position: relative }
.back .logo { width: 104mm; margin: 0 auto 9mm; display: block } .back img.hero { width: 38mm }
.back p:has(img) { margin: 7mm 0 }
"""

# the colours of the help screen and the level selector
DARK = """
.page { color: #f0f0f0; background: linear-gradient(#000, #000 55%, #00202c) }
b, strong, h3, #contents td:last-child { color: #ffdd22 }
em { color: #b8dcc8 }
table { border-color: #0f6e4c } td { background: #001119 } tr:nth-child(even) td { background: #002233 }
th { background: linear-gradient(#3a62cc, #2244aa 49%, #183080 51%, #2244aa) }
#contents td { color: #11dd44 }
blockquote { color: #ffe9a0; border-color: #ffaa00; background: linear-gradient(#3a2a00, #1c1200) }
.shot { border-color: #0f6e4c; outline-color: #00aa66 }
"""


def uri(image):
    data = io.BytesIO()
    image.save(data, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(data.getvalue()).decode()


def picture(name, cutout=False):
    """a picture, made bigger here so that nothing blurs the pixels later"""
    image = Image.open(PICTURES / f"{name}.png").convert("RGBA")
    if name == "logo" and cutout:
        image = image.crop((0, 24, image.width, 120))
    if cutout: # the black around the outside
        for corner in ((0, 0), (image.width - 1, 0), (0, image.height - 1), (image.width - 1, image.height - 1)):
            if image.getpixel(corner)[:3] == (0, 0, 0):
                ImageDraw.floodfill(image, corner, (0, 0, 0, 0))
        image = image.crop(image.getbbox())
    scale = max(1, 1536 // image.width) if image.width > 60 else 12
    return uri(image.resize((image.width * scale, image.height * scale), Image.NEAREST))


def glossy(name):
    """a picture with light across the corner. Browsers lose see-through gradients in a PDF"""
    image = Image.open(PICTURES / f"{name}.png").convert("RGB")
    image = image.resize((image.width * 3, image.height * 3), Image.NEAREST)
    shine = Image.new("L", image.size)
    edge = image.width * .62
    for y in range(image.height):
        end = int(edge - y * .55)
        for x in range(end):
            shine.putpixel((x, y), int(105 - 75 * (x + y * .55) / edge))
    return uri(Image.composite(Image.new("RGB", image.size, "white"), image, shine))


def floor(width=1480, height=460):
    """base, as far as the eye can see. They lose perspective too"""
    base = Image.open(PICTURES / "base.png").convert("RGB")
    image = Image.new("RGBA", (width, height))
    for y in range(height):
        depth = 520 / (y + 40)
        light = min(1, y / height * 1.25)
        for x in range(width):
            colour = base.getpixel((int((x - width / 2) * depth / 5) % base.width, int(depth * 105) % base.height))
            image.putpixel((x, y), (*(int(c * light) for c in colour), int(255 * min(1, y / 90))))
    return uri(image)


def load_font():
    source = (ROOT / "src/pletter/font.bas").read_text(encoding="utf8")
    rows = re.findall(r"^\s*DATA BYTE ((?:\$\w\w(?:, *)?){8})", source, re.M)
    return [[int(value, 16) for value in re.findall(r"\$(\w\w)", row)] for row in rows]


FONT = load_font()


def lettering(text, colours=("#ffe600", "#ff9a00", "#e01c10")):
    """text in the game's typeface, as an SVG"""
    path = []
    for i, char in enumerate(text.upper()):
        for y, bits in enumerate(FONT[ord(char) - 32]):
            for run in re.finditer("1+", f"{bits:08b}"):
                path.append(f"M{i * 8 + run.start()} {y}h{len(run[0])}v1h-{len(run[0])}z")
    name = "g" + re.sub(r"\W", "", text)
    stops = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in zip((.15, .5, .95), colours))
    return (f'<svg viewBox="0 0 {len(text) * 8} 8.6" shape-rendering="crispEdges"><defs><linearGradient id="{name}" '
            f'x1="0" y1="0" x2="0" y2="8" gradientUnits="userSpaceOnUse">{stops}</linearGradient></defs>'
            f'<path transform="translate(.6 .6)" fill="#000" d="{"".join(path)}"/>'
            f'<path fill="url(#{name})" d="{"".join(path)}"/></svg>')


def place(text, x, y, width, colours):
    """lettering inside another SVG, without its shadow"""
    return lettering(text, colours).replace(
        "<svg ", f'<svg x="{x}" y="{y}" width="{width}" height="{width * 8.6 / len(text) / 8:.1f}" ', 1).replace('fill="#000"', 'fill="none"')


def chip():
    """what you can't play without"""
    pins = "".join(f'<path d="M{x} {y}h7v9h-7z" fill="url(#pin)" stroke="#444" stroke-width=".4"/>'
                   for x in range(13, 180, 15) for y in (0, 71))
    return ('<svg class="chip" viewBox="0 0 192 80"><defs><linearGradient id="pin"><stop offset="0" stop-color="#888"/>'
            '<stop offset=".4" stop-color="#fff"/><stop offset="1" stop-color="#777"/></linearGradient>'
            '<linearGradient id="chip" x2="0" y2="1"><stop offset="0" stop-color="#5a5f68"/><stop offset=".12" stop-color="#2c2f36"/>'
            f'<stop offset=".5" stop-color="#181a1f"/><stop offset="1" stop-color="#050506"/></linearGradient></defs>{pins}'
            '<rect x="1" y="8" width="190" height="64" rx="3" fill="url(#chip)" stroke="#8a919c" stroke-width=".8"/>'
            '<path d="M1 32a8 8 0 0 1 0 16z" fill="#000" stroke="#8a919c" stroke-width=".6"/><circle cx="14" cy="63" r="2.6" fill="#000"/>'
            f'{place("PICO9918", 20, 17, 156, ("#fff",) * 3)}{place("REQUIRED", 34, 43, 128, ("#ffe600", "#ffb000", "#ff7a00"))}</svg>')


def burst():
    from math import cos, pi, sin
    points = " ".join(f"{50 + r * sin(i * pi / 18):.1f},{50 - r * cos(i * pi / 18):.1f}"
                      for i, r in enumerate([49, 40] * 18))
    red = ("#d01010",) * 3
    return (f'<svg class="burst" viewBox="0 0 100 100"><defs><radialGradient id="burst"><stop offset="0" stop-color="#fffbd0"/>'
            f'<stop offset="1" stop-color="#ffc400"/></radialGradient></defs><polygon points="{points}" fill="url(#burst)" '
            f'stroke="#d01010" stroke-width="1.5"/>{place("111", 24, 26, 54, red)}{place("LEVELS!", 17, 53, 68, red)}</svg>')


def convert(text):
    text = text.replace('<div align="center">', '<div class="centre" markdown="1">')
    text = re.sub(r'<img src="docs/manual/murphy.png"[^>]*align="left"[^>]*>\s*', "", text)
    result = markdown.markdown(text, extensions=["tables", "md_in_html", "sane_lists"])
    result = result.replace("TI-99/4A", '<span class="together">TI-99/4A</span>')
    result = re.sub(r"<thead>\s*<tr>(?:\s*<th[^>]*></th>)+\s*</tr>\s*</thead>", "", result)

    def image(match):
        name = match[1]
        kind = ' class="shot"' if name in ("chaos", "ports", "snik-snaks", "boom", "menu") else ""
        return f'<img{kind} src="{picture(name)}">'
    return re.sub(r'<img [^>]*src="docs/manual/([\w-]+)\.png"[^>]*>', image, result)


def slug(title):
    return re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-")


def page(title, body, number):
    name = slug(title)
    art = "".join(f'<img class="{"shot" if width > 60 else ""}" style="width:{width}mm" src="{picture(art, width <= 60)}">'
                  for art, width in ART.get(name, []))
    return (f'<section class="page" id="{name}"><div class="strip"></div><header><h2>{html.escape(title)}{lettering(title)}</h2></header>'
            f'<div class="strip"></div><main>{convert(body)}{f"<div class=art>{art}</div>" if art else ""}</main>'
            f'<footer><span>RETROPLEX INSTRUCTION BOOKLET</span><b>{number}</b></footer></section>')


def build(light):
    source = (ROOT / "MANUAL.md").read_text(encoding="utf8")
    front, *sections = re.split(r"\n---\n+(?=## )", source)
    sections = [re.match(r"## ([^\n]+)\n(.*)", section, re.S).groups() for section in sections]

    # the page numbers are written in the contents, so make sure that they're right
    listed = re.findall(r"\| \[(.+?)\]\(#(.+?)\) \| (\d+) \|", sections[0][1])
    actual = [(title, slug(title), str(i)) for i, (title, _) in enumerate(sections) if i]
    if listed != actual:
        sys.exit(f"The contents don't match the sections:\n{listed}\n{actual}")

    machines = re.search(r"\*For the (.+)\*", front)[1].upper()
    logo = f'<img class="logo" src="{picture("logo", True)}">'
    hero = f'<img class="hero" src="{picture("murphy", True)}">'
    pages = [f'<section class="page dark cover"><img class="floor" src="{floor()}">{logo}'
             f'<div class="title">{lettering("INSTRUCTION BOOKLET", ("#ffffff", "#bfe0ff", "#6fa8ff"))}</div>'
             f'<div class="screen"><img src="{glossy("chaos")}"></div>{burst()}{chip()}{hero}'
             f'<div class="machines">{machines}</div></section>']
    warning = re.search(r"\*\*PLEASE.+\n.+", front)[0].replace("\n", "\n> ")
    sections[0] = (sections[0][0], f"{sections[0][1]}\n\n> {warning}\n")
    for number, (title, body) in enumerate(sections[:-1]):
        pages.append(page(title, body, number or ""))
    title, body = sections[-1]
    body = convert(body).replace(f'src="{picture("murphy")}"', f'class="hero" src="{picture("murphy", True)}"')
    pages.append(f'<section class="page dark back" id="{slug(title)}"><div class="strip"></div>'
                 f'<main>{logo}{body}</main><div class="strip"></div></section>')
    return ('<!DOCTYPE html><html lang="en"><meta charset="utf8"><title>RetroPLEX Instruction Booklet</title>'
            f'<style>{CSS.replace("@base@", picture("base"))}{"" if light else DARK}</style>{"".join(pages)}</html>')


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("output", nargs="?", default=ROOT / "MANUAL.pdf", type=Path)
    parser.add_argument("--browser", help="Edge or Chrome, if it isn't found")
    parser.add_argument("--html", type=Path, help="keep the page it's printed from")
    parser.add_argument("--light", action="store_true", help="black on white, to save ink")
    args = parser.parse_args()
    browser = args.browser or next(filter(None, map(shutil.which, BROWSERS)), None)
    if not browser:
        sys.exit("Couldn't find Edge or Chrome. Use --browser")

    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        source = args.html or Path(folder) / "manual.html"
        source.write_text(build(args.light), encoding="utf8")
        output = args.output.resolve()
        output.unlink(missing_ok=True)
        subprocess.run([browser, "--headless", "--disable-gpu", f"--user-data-dir={folder}/profile", "--no-pdf-header-footer",
                        f"--print-to-pdf={output}", source.resolve().as_uri()], check=True, capture_output=True, timeout=120)
    if not output.exists():
        sys.exit("The browser didn't make a PDF")
    print(f"{output}: {output.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()

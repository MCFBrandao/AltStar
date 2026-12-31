"""Draws a layout dump from tests/run.lua as a PNG: preview.py dump.txt out.png. An approximation, not a screenshot."""
import re, sys
from PIL import Image, ImageDraw, ImageFont
S = 2
rows = [l.rstrip("\n").split("\t") for l in open(sys.argv[1], encoding="utf-8")]
L0, R0, T0, B0 = (float(v) for v in rows[0][1:5])
img = Image.new("RGBA", (int((R0 - L0) * S), int((T0 - B0) * S)), (30, 27, 24, 255))
font = lambda f: ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", {"L": 14, "H": 11, "": 9.5}[f] * S)
rgba = lambda s: tuple(int(float(v) * 255) for v in (s.split(",") + ["1"])[:4])
def text(d, x, y, s, base, f, just, l, r):
    parts, color = [], base
    for bit in re.split(r"(\|cff[0-9a-fA-F]{6}|\|r)", s):
        if bit.startswith("|cff"): color = tuple(int(bit[i:i + 2], 16) for i in (4, 6, 8)) + (255,)
        elif bit == "|r": color = base
        elif bit: parts.append((bit, color))
    w = sum(d.textlength(p, f) for p, _ in parts)
    if just == "RIGHT": x = r - w
    if just == "CENTER": x = (l + r - w) / 2
    if w > r - l + 2 and r > l: print("too wide:", s, round(w / S), round((r - l) / S))
    for p, c in parts:
        d.text((x, y), p, c, f, anchor="lm"); x += d.textlength(p, f)
for kind, l, r, t, b, c, extra, just, fnt in rows:
    if kind == "text" and l == r: r = str(float(l) + 999)
    l, r, t, b = (float(l) - L0) * S, (float(r) - L0) * S, (T0 - float(t)) * S, (T0 - float(b)) * S
    layer = Image.new("RGBA", img.size); d = ImageDraw.Draw(layer)
    f = font("L" if "Large" in fnt else "H" if fnt in ("GameFontHighlight", "GameFontNormal") else "")
    if kind == "close":
        d.text(((l + r) / 2, (t + b) / 2), "×", (200, 200, 200, 255), font("L"), anchor="mm")
    elif kind == "fill" and r > l: d.rectangle((l, t, r, b), fill=rgba(c))
    elif kind == "text": text(d, l, (t + b) / 2, extra, rgba(c), f, just, l, r)
    img = Image.alpha_composite(img, layer)
img.convert("RGB").save(sys.argv[2])

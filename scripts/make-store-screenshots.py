#!/usr/bin/env python3
"""Builds framed App Store screenshots (886x1920) from raw simulator shots in AppStoreScreenshots/raw."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os

W, H = 886, 1920
S = 2  # supersampling
FONT = "/System/Library/Fonts/Avenir Next.ttc"
OUT = "AppStoreScreenshots/iPhone-886x1920"

SLIDES = [
    ("1-mix", "Mix your own calm", "Blend nature, water and city sounds", ((14, 16, 40), (62, 40, 96)), (150, 120, 255)),
    ("2-mixes", "Save your favorite mixes", "One tap to your perfect soundscape", ((10, 22, 36), (36, 54, 92)), (110, 170, 255)),
    ("3-all-sounds", "A growing sound library", "Nature, water, melodies, noise and more", ((16, 14, 30), (70, 36, 78)), (230, 130, 190)),
    ("4-fullscreen", "Drift into focus", "Fullscreen mode with a living sky", ((8, 10, 28), (30, 40, 90)), (120, 150, 255)),
]

def font(size, idx):
    return ImageFont.truetype(FONT, size * S, index=idx)

def gradient(c1, c2):
    g = Image.new("RGB", (1, H * S))
    px = g.load()
    for y in range(H * S):
        t = y / (H * S - 1)
        px[0, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return g.resize((W * S, H * S))

def glow(img, color, center, radius, alpha):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center
    d.ellipse([cx - radius, cy - radius, cx + radius, cy + radius], fill=color + (alpha,))
    layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.45))
    img.alpha_composite(layer)

def fit_text(draw, text, idx, max_w, start):
    size = start
    while size > 20:
        f = font(size, idx)
        if draw.textlength(text, font=f) <= max_w:
            return f
        size -= 2
    return font(20, idx)

def build(name, title, sub, bg, accent):
    img = gradient(*bg).convert("RGBA")
    glow(img, accent, (W * S // 2, 1150 * S), 520 * S, 90)
    d = ImageDraw.Draw(img)

    f1 = fit_text(d, title, 8, (W - 90) * S, 72)
    f2 = fit_text(d, sub, 5, (W - 90) * S, 34)
    d.text((W * S // 2, 118 * S), title, font=f1, fill=(255, 255, 255), anchor="mm")
    d.text((W * S // 2, 190 * S), sub, font=f2, fill=(205, 205, 225), anchor="mm")

    # phone
    bezel = 16
    sw = 700                      # screen width in output px
    shot = Image.open(f"AppStoreScreenshots/raw/{name}.png").convert("RGB")
    sh = round(sw * shot.height / shot.width)
    scr = shot.resize((sw * S, sh * S), Image.LANCZOS)
    pw, ph = sw + 2 * bezel, sh + 2 * bezel
    px0, py0 = (W - pw) // 2, 270
    r_out, r_in = 112, 96

    # shadow
    sh_layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh_layer).rounded_rectangle(
        [px0 * S, (py0 + 24) * S, (px0 + pw) * S, (py0 + ph + 24) * S], r_out * S, fill=(0, 0, 0, 170))
    img.alpha_composite(sh_layer.filter(ImageFilter.GaussianBlur(34 * S)))

    body = Image.new("RGBA", img.size, (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([px0 * S, py0 * S, (px0 + pw) * S, (py0 + ph) * S], r_out * S, fill=(18, 18, 22, 255))
    bd.rounded_rectangle([px0 * S, py0 * S, (px0 + pw) * S, (py0 + ph) * S], r_out * S, outline=(92, 92, 104, 255), width=3 * S)
    img.alpha_composite(body)

    mask = Image.new("L", scr.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, scr.width - 1, scr.height - 1], r_in * S, fill=255)
    img.paste(scr, ((px0 + bezel) * S, (py0 + bezel) * S), mask)

    # simctl screenshots leave out the Dynamic Island, so draw it
    iw, ih, top = 198, 57, 23
    ix = px0 + bezel + (sw - iw) // 2
    iy = py0 + bezel + top
    ImageDraw.Draw(img).rounded_rectangle([ix * S, iy * S, (ix + iw) * S, (iy + ih) * S], ih // 2 * S, fill=(0, 0, 0, 255))

    out = img.convert("RGB").resize((W, H), Image.LANCZOS)
    path = f"{OUT}/{name}.png"
    out.save(path)
    print(path, out.size)

os.makedirs(OUT, exist_ok=True)
for s in SLIDES:
    build(*s)

#!/usr/bin/env python3
"""Generate the Muyan app icon (Assets/AppIcon.icns).

Art direction takes the two reference icons on the Desktop:
- the dark rounded squircle from Presenter-Dark.icns as the canvas,
- the teal/cyan identity from AppIcon.icns as the emblem palette.

The emblem is a stacked slide deck (two rounded cards) with a glowing
play triangle, a stand bar, and a small sparkle (the UI's ✦ accent).

Usage: python3 Scripts/make_icon.py
Writes build/AppIcon.iconset and Assets/AppIcon.icns, plus a 1024 preview.
"""
from __future__ import annotations

import os
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 3  # supersampling factor
W = 1024


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def vgrad(size, top, bottom):
    w, h = size
    img = Image.new("RGB", (1, h))
    px = img.load()
    for y in range(h):
        px[0, y] = lerp(top, bottom, y / max(1, h - 1))
    return img.resize((w, h))


def dgrad(size, c0, c1, c2=None):
    """Diagonal gradient (top-left -> bottom-right)."""
    w, h = size
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = (x / max(1, w - 1) * 0.55 + y / max(1, h - 1) * 0.45)
            if c2 is None:
                col = lerp(c0, c1, t)
            else:
                col = lerp(c0, c1, t * 2) if t < 0.5 else lerp(c1, c2, (t - 0.5) * 2)
            px[x, y] = col
    return img


def rounded_mask(size, radius, inset=0):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    w, h = size
    d.rounded_rectangle([inset, inset, w - 1 - inset, h - 1 - inset], radius=radius, fill=255)
    return m


def main():
    n = W * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))

    # ---------- squircle body (824pt inside 1024, macOS grid) ----------
    pad = int(100 * S)
    body = n - 2 * pad
    radius = int(186 * S)

    # soft drop shadow
    shadow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [pad, pad + int(12 * S), n - pad, n - pad + int(12 * S)],
        radius=radius,
        fill=(0, 0, 0, 150),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(int(24 * S)))
    img.alpha_composite(shadow)

    # body: deep charcoal, a touch cooler at the top (Presenter-Dark feel)
    bg = vgrad((n, n), (34, 38, 46), (12, 14, 18)).convert("RGBA")
    # faint top-left cool glow
    glow = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse(
        [int(n * 0.10), int(n * 0.02), int(n * 0.95), int(n * 0.70)],
        fill=(90, 120, 150, 26),
    )
    glow = glow.filter(ImageFilter.GaussianBlur(int(70 * S)))
    bg.alpha_composite(glow)
    img.paste(bg, (0, 0), rounded_mask((n, n), radius, inset=pad))

    # rim light: bright hairline at the top, faint all around
    rim = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim)
    rd.rounded_rectangle(
        [pad + S, pad + S, n - pad - S, n - pad - S],
        radius=radius,
        outline=(255, 255, 255, 40),
        width=int(2 * S),
    )
    rim = rim.filter(ImageFilter.GaussianBlur(int(0.8 * S)))
    img.alpha_composite(rim)

    # ---------- emblem: stacked slide cards ----------
    def card(cx, cy, cw, ch, r, top_l, bottom_r, mid=None, outline=None, ow=0):
        layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        grad = dgrad((cw, ch), top_l, mid or bottom_r, bottom_r if mid else None)
        mask = rounded_mask((cw, ch), r)
        layer.paste(grad, (cx - cw // 2, cy - ch // 2), mask)
        if outline:
            od = ImageDraw.Draw(layer)
            od.rounded_rectangle(
                [cx - cw // 2, cy - ch // 2, cx + cw // 2, cy + ch // 2],
                radius=r,
                outline=outline,
                width=ow,
            )
        return layer

    # back card (offset up-right), dim teal
    back = card(
        int(0.560 * n), int(0.425 * n), int(0.385 * n), int(0.290 * n), int(0.058 * n),
        (16, 82, 110, 235), (14, 60, 96, 235), mid=(20, 120, 140, 235),
        outline=(120, 220, 240, 60), ow=int(2 * S),
    )
    img.alpha_composite(back)

    # teal halo behind the front card
    halo = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.rounded_rectangle(
        [int(0.185 * n), int(0.360 * n), int(0.700 * n), int(0.720 * n)],
        radius=int(0.070 * n),
        fill=(34, 211, 238, 70),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(int(26 * S)))
    img.alpha_composite(halo)

    # front card: teal -> cyan -> blue gradient (AppIcon palette)
    front = card(
        int(0.455 * n), int(0.525 * n), int(0.490 * n), int(0.340 * n), int(0.072 * n),
        (94, 234, 212, 255), (37, 99, 235, 255), mid=(34, 211, 238, 255),
    )
    # inner glossy top highlight
    gloss = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    gd2 = ImageDraw.Draw(gloss)
    gd2.rounded_rectangle(
        [int(0.225 * n), int(0.368 * n), int(0.685 * n), int(0.560 * n)],
        radius=int(0.060 * n),
        fill=(255, 255, 255, 30),
    )
    gloss = gloss.filter(ImageFilter.GaussianBlur(int(10 * S)))
    # clip gloss to front card
    clip = Image.new("L", (n, n), 0)
    cd = ImageDraw.Draw(clip)
    cd.rounded_rectangle(
        [int(0.210 * n), int(0.355 * n), int(0.700 * n), int(0.695 * n)],
        radius=int(0.072 * n), fill=255,
    )
    gloss.putalpha(ImageChops.multiply(gloss.getchannel("A"), clip))
    img.alpha_composite(front)
    img.alpha_composite(gloss)

    # play triangle (white, rounded feel via slight blur + redraw)
    tri = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    td = ImageDraw.Draw(tri)
    cx = int(0.462 * n)
    cy = int(0.525 * n)
    r = int(0.070 * n)
    pts = [
        (cx - r * 0.62, cy - r),
        (cx - r * 0.62, cy + r),
        (cx + r * 1.02, cy),
    ]
    # shadow under triangle
    sh = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([(x, y + int(6 * S)) for x, y in pts], fill=(6, 40, 90, 110))
    sh = sh.filter(ImageFilter.GaussianBlur(int(7 * S)))
    img.alpha_composite(sh)
    td.polygon(pts, fill=(248, 253, 255, 255))
    # round triangle joins
    for p in pts:
        td.ellipse([p[0] - int(5 * S), p[1] - int(5 * S), p[0] + int(5 * S), p[1] + int(5 * S)], fill=(248, 253, 255, 255))
    img.alpha_composite(tri)

    # stand + base (muted cyan-gray, sits under the cards)
    stand = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sd2 = ImageDraw.Draw(stand)
    sc = (154, 176, 194, 235)
    sd2.rounded_rectangle(
        [int(0.455 * n), int(0.700 * n), int(0.505 * n), int(0.782 * n)],
        radius=int(0.016 * n), fill=sc,
    )
    sd2.rounded_rectangle(
        [int(0.360 * n), int(0.768 * n), int(0.600 * n), int(0.800 * n)],
        radius=int(0.018 * n), fill=sc,
    )
    img.alpha_composite(stand)

    # sparkle (the UI's ✦ accent) top-right of the front card
    sp_cx, sp_cy, sp_r = int(0.706 * n), int(0.352 * n), int(0.046 * n)
    sp = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    spd = ImageDraw.Draw(sp)
    k = 0.26
    spd.polygon([
        (sp_cx, sp_cy - sp_r),
        (sp_cx + sp_r * k, sp_cy - sp_r * k),
        (sp_cx + sp_r, sp_cy),
        (sp_cx + sp_r * k, sp_cy + sp_r * k),
        (sp_cx, sp_cy + sp_r),
        (sp_cx - sp_r * k, sp_cy + sp_r * k),
        (sp_cx - sp_r, sp_cy),
        (sp_cx - sp_r * k, sp_cy - sp_r * k),
    ], fill=(228, 252, 255, 255))
    glow_sp = sp.filter(ImageFilter.GaussianBlur(int(8 * S)))
    img.alpha_composite(glow_sp)
    img.alpha_composite(sp)

    # ---------- downscale & export ----------
    out = img.resize((W, W), Image.LANCZOS)
    build_dir = os.path.join(ROOT, "build")
    os.makedirs(build_dir, exist_ok=True)
    png_path = os.path.join(build_dir, "AppIcon-1024.png")
    out.save(png_path)

    iconset = os.path.join(build_dir, "AppIcon.iconset")
    os.makedirs(iconset, exist_ok=True)
    sizes = [
        ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
        ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
        ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
        ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
        ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
    ]
    for name, px in sizes:
        out.resize((px, px), Image.LANCZOS).save(os.path.join(iconset, name))

    assets_dir = os.path.join(ROOT, "Assets")
    icns_path = os.path.join(assets_dir, "AppIcon.icns")
    subprocess.run(["iconutil", "-c", "icns", iconset, "-o", icns_path], check=True)
    print("wrote", png_path)
    print("wrote", icns_path)


if __name__ == "__main__":
    sys.exit(main())

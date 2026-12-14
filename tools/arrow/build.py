#!/usr/bin/env python3
"""Draws the direction arrow and quest pin textures into Art/Arrow/ (32-bit TGA, bottom-left).

Every texture is a white mask: the game tints it with the tracker theme's colors (metal, glow,
gem), so one set of files serves every class and talent tree. Needs Pillow.
Run from anywhere: python3 tools/arrow/build.py
"""
import os
import struct
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "Art", "Arrow")
SS = 4  # supersampling for smooth edges

# The arrow points up in a 128x128 square: a navigation chevron with a notch at the back.
TIP, RIGHT, NOTCH, LEFT = (64, 12), (102, 104), (64, 84), (26, 104)  # inside a 60 px radius: rotates without clipping


def scaled(points, s=SS):
    return [(x * s, y * s) for x, y in points]


def write_tga(img, path):
    img = img.convert("RGBA")
    w, h = img.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8)
    rows = []
    px = img.load()
    for y in range(h - 1, -1, -1):  # bottom-left origin
        row = bytearray()
        for x in range(w):
            r, g, b, a = px[x, y]
            row += bytes((b, g, r, a))
        rows.append(bytes(row))
    with open(path, "wb") as f:
        f.write(header + b"".join(rows))


def mask_to_rgba(mask, gray=None):
    """White (or a gray level image) with the mask as alpha."""
    rgb = gray if gray is not None else Image.new("L", mask.size, 255)
    return Image.merge("RGBA", (rgb, rgb, rgb, mask))


def silhouette(size=128):
    m = Image.new("L", (size * SS, size * SS), 0)
    ImageDraw.Draw(m).polygon(scaled([TIP, RIGHT, NOTCH, LEFT]), fill=255)
    return m.resize((size, size), Image.LANCZOS)


def body():
    """Two facets: the left one lit, the right one in shade, so a flat tint reads as a bevel."""
    big = SS * 128
    shade = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(shade)
    d.polygon(scaled([TIP, NOTCH, LEFT]), fill=255)
    d.polygon(scaled([TIP, RIGHT, NOTCH]), fill=165)
    # A soft lighter band along the left leading edge.
    edge = Image.new("L", (big, big), 0)
    ImageDraw.Draw(edge).line(scaled([TIP, LEFT]), fill=255, width=6 * SS)
    edge = edge.filter(ImageFilter.GaussianBlur(4 * SS))
    shade = ImageChops.lighter(shade, ImageChops.multiply(edge, Image.new("L", (big, big), 200)))
    shade = shade.resize((128, 128), Image.LANCZOS)
    return mask_to_rgba(silhouette(), shade)


def rim():
    big = SS * 128
    m = Image.new("L", (big, big), 0)
    ImageDraw.Draw(m).line(scaled([TIP, RIGHT, NOTCH, LEFT, TIP]), fill=255, width=5 * SS, joint="curve")
    m = ImageChops.multiply(m, silhouette().resize((big, big), Image.LANCZOS).point(lambda v: 255 if v > 0 else 0))
    # The ridge down the middle, where the facets meet.
    ImageDraw.Draw(m).line(scaled([TIP, NOTCH]), fill=150, width=2 * SS)
    return mask_to_rgba(m.resize((128, 128), Image.LANCZOS))


def glow():
    m = silhouette()
    m = m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(7))
    return mask_to_rgba(m.point(lambda v: int(v * 0.85)))


def gem():
    """A round gem set where the facets meet, lit from the top left."""
    big = SS * 128
    cx, cy, r = 64 * SS, 62 * SS, 9 * SS
    m = Image.new("L", (big, big), 0)
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    shade = Image.new("L", (big, big), 0)
    sd = ImageDraw.Draw(shade)
    for i in range(r, 0, -SS):
        v = int(120 + 135 * (1 - i / r))
        o = (r - i) // 3
        sd.ellipse((cx - i - o, cy - i - o, cx + i - o, cy + i - o), fill=v)
    m = m.resize((128, 128), Image.LANCZOS)
    shade = shade.resize((128, 128), Image.LANCZOS)
    return mask_to_rgba(m, shade)


def shine():
    """The gem's white highlight, drawn untinted on top."""
    big = SS * 128
    m = Image.new("L", (big, big), 0)
    cx, cy, r = 61 * SS, 59 * SS, 3 * SS
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=235)
    m = m.filter(ImageFilter.GaussianBlur(SS))
    return mask_to_rgba(m.resize((128, 128), Image.LANCZOS))


def ring(size=128, width=7, blur=3):
    """Arrival ring: a bright band with a soft glow either side."""
    big = SS * size
    m = Image.new("L", (big, big), 0)
    pad = (width + blur * 3) * SS
    ImageDraw.Draw(m).ellipse((pad, pad, big - pad, big - pad), outline=255, width=width * SS)
    soft = m.filter(ImageFilter.GaussianBlur(blur * SS * 2))
    m = ImageChops.lighter(m, soft.point(lambda v: min(255, int(v * 1.6))))
    return mask_to_rgba(m.resize((size, size), Image.LANCZOS))


def area(size=64):
    """Objective area on the map: a faint disc inside a ring, with a center dot."""
    big = SS * size
    m = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(m)
    pad = 4 * SS
    d.ellipse((pad, pad, big - pad, big - pad), fill=70)
    d.ellipse((pad, pad, big - pad, big - pad), outline=255, width=3 * SS)
    c, r = big // 2, 5 * SS
    d.ellipse((c - r, c - r, c + r, c + r), fill=255)
    return mask_to_rgba(m.resize((size, size), Image.LANCZOS))


def dot(size=32):
    """One spawn on the map: a white disc (tinted in game) with a dark rim, readable on any map."""
    big = SS * size
    m = Image.new("L", (big, big), 0)
    g = Image.new("L", (big, big), 0)
    pad = 3 * SS
    ImageDraw.Draw(m).ellipse((pad, pad, big - pad, big - pad), fill=255)
    rim = 4 * SS
    ImageDraw.Draw(g).ellipse((pad + rim, pad + rim, big - pad - rim, big - pad - rim), fill=255)
    g = g.filter(ImageFilter.GaussianBlur(SS * 0.6))
    return mask_to_rgba(m.resize((size, size), Image.LANCZOS), g.resize((size, size), Image.LANCZOS))


def shade(size=128):
    """Where to search: a soft-edged disc, a little stronger at its edge so the area reads."""
    big = SS * size
    m = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(m)
    pad = 10 * SS
    d.ellipse((pad, pad, big - pad, big - pad), fill=150)
    d.ellipse((pad, pad, big - pad, big - pad), outline=255, width=3 * SS)
    m = m.filter(ImageFilter.GaussianBlur(3 * SS))
    return mask_to_rgba(m.resize((size, size), Image.LANCZOS))


def main():
    os.makedirs(OUT, exist_ok=True)
    made = {
        "arrow_body": body(), "arrow_rim": rim(), "arrow_glow": glow(), "arrow_gem": gem(),
        "arrow_shine": shine(), "arrow_ring": ring(), "pin_area": area(), "pin_dot": dot(), "pin_shade": shade(),
    }
    for name, img in made.items():
        write_tga(img, os.path.join(OUT, name + ".tga"))
    print("textures:", len(made), "->", os.path.relpath(OUT, ROOT))
    if "--preview" in sys.argv:
        # A contact sheet tinted like a Fire Mage look, for checking the art by eye.
        sheet = Image.new("RGBA", (128 * 6, 128), (20, 16, 14, 255))
        tint = {"arrow_glow": (232, 96, 63), "arrow_body": (255, 140, 60), "arrow_rim": (240, 220, 200),
                "arrow_gem": (255, 200, 80), "arrow_shine": (255, 255, 255)}
        arrow = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        for k in ("arrow_glow", "arrow_body", "arrow_rim", "arrow_gem", "arrow_shine"):
            layer = ImageChops.multiply(made[k], Image.new("RGBA", (128, 128), tint[k] + (255,)))
            arrow = Image.alpha_composite(arrow, layer)
        sheet.alpha_composite(arrow, (0, 0))
        sheet.alpha_composite(arrow.rotate(-40, resample=Image.BICUBIC), (128, 0))
        sheet.alpha_composite(ImageChops.multiply(made["arrow_ring"], Image.new("RGBA", (128, 128), (232, 96, 63, 255))), (256, 0))
        sheet.alpha_composite(ImageChops.multiply(made["pin_area"], Image.new("RGBA", (64, 64), (232, 96, 63, 255))), (416, 32))
        sheet.alpha_composite(ImageChops.multiply(made["pin_shade"], Image.new("RGBA", (128, 128), (232, 96, 63, 110))), (512, 0))
        for i, (x, y) in enumerate([(540, 40), (560, 70), (590, 50), (600, 85), (575, 30)]):
            sheet.alpha_composite(ImageChops.multiply(made["pin_dot"].resize((14, 14), Image.LANCZOS), Image.new("RGBA", (14, 14), (255, 170, 90, 255))), (x, y))
        sheet.alpha_composite(ImageChops.multiply(made["pin_dot"], Image.new("RGBA", (32, 32), (255, 170, 90, 255))), (680, 48))
        sheet.save(sys.argv[sys.argv.index("--preview") + 1])


if __name__ == "__main__":
    main()

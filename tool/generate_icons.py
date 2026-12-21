"""Génère les icônes web / PWA depuis la géométrie officielle du logo.

Usage : python tool/generate_icons.py   (nécessite Pillow)
Même géométrie (repère 512 x 512) que BrandMark dans lib/core/widgets/brand.dart.
"""
from pathlib import Path

from PIL import Image, ImageDraw

WEB = Path(__file__).resolve().parent.parent / "web"
TOP, BOTTOM, GLYPH = (0xF9, 0x73, 0x16), (0xEF, 0x47, 0x10), (0xFA, 0xFA, 0xF9)
S = 2048  # rendu suréchantillonné, réduit ensuite en Lanczos
K = S / 512


def gradient():
    n = 256
    im = Image.new("RGB", (n, n))
    im.putdata([
        tuple(round(a + (b - a) * (x + y) / (2 * n - 2)) for a, b in zip(TOP, BOTTOM))
        for y in range(n) for x in range(n)
    ])
    return im.resize((S, S), Image.BICUBIC)


def glyph_mask(scale=1.0):
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)

    def box(l, t, r, b):
        return [v * K for v in (l, t, r, b)]

    d.ellipse(box(255 - 129, 299 - 129, 255 + 129, 299 + 129), fill=255)
    d.ellipse(box(255 - 65.7, 299 - 65.7, 255 + 65.7, 299 + 65.7), fill=0)
    d.rectangle(box(255, 270, 400, 328), fill=0)
    # Deux tranches à 45° : bandes a <= x + y <= b, à partir de y = top.
    for a, b, top in ((461, 482, 0), (628, 649, 299)):
        d.polygon(
            [v * K for v in (a - top, top, b - top, top, b - 512, 512, a - 512, 512)],
            fill=0)
    d.rounded_rectangle(box(74, 98, 438, 150), radius=26 * K, fill=255)
    if scale != 1:
        n = round(S * scale)
        out = Image.new("L", (S, S), 0)
        out.paste(m.resize((n, n), Image.LANCZOS), ((S - n) // 2,) * 2)
        m = out
    return m


def render(size, path, rounded=True, scale=1.0):
    im = gradient()
    im.paste(GLYPH, (0, 0), glyph_mask(scale))
    if rounded:
        alpha = Image.new("L", (S, S), 0)
        ImageDraw.Draw(alpha).rounded_rectangle(
            [0, 0, S - 1, S - 1], radius=128 * K, fill=255)
        im.putalpha(alpha)
    im.resize((size, size), Image.LANCZOS).save(WEB / path, optimize=True)


if __name__ == "__main__":
    render(32, "favicon.png")
    render(192, "icons/icon-192.png")
    render(512, "icons/icon-512.png")
    # Plein cadre : le système applique sa propre découpe. Le glyphe reste dans
    # la zone sûre (cercle de 80 %) de l'icône maskable.
    render(512, "icons/icon-maskable.png", rounded=False, scale=0.82)
    render(180, "apple-touch-icon.png", rounded=False)

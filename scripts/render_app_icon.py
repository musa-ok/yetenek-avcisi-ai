#!/usr/bin/env python3
"""Scoutiq uygulama ikonu — altı özellikli yetenek radarı.

Uygulamanın imza öğesi olan altıgen radar (hız, şut, pas, dripling, savunma,
fizik) markanın nane yeşiliyle çizilir. Üst köşedeki parlak nokta "keşfedilen
yeteneği" temsil eder.

    python3 scripts/render_app_icon.py            # varlıkları yaz
    python3 scripts/render_app_icon.py --preview /tmp/onizleme.png

Ardından launcher ikonları için:
    cd yetenek_avcisi && dart run flutter_launcher_icons
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "yetenek_avcisi"
ICON_DIR = APP / "assets" / "icon"
BRANDING = APP / "assets" / "branding" / "scoutiq_icon.png"

SIZE = 1024
SS = 4  # süper örnekleme (kenar yumuşatma)

INK_TOP = (15, 24, 33)
INK_BOTTOM = (4, 6, 10)
MINT = (0, 232, 138)
MINT_LIGHT = (116, 255, 198)
MINT_DEEP = (0, 178, 108)
PERIWINKLE = (139, 155, 255)

# Tepe noktasından saat yönünde altı özelliğin doluluk oranı.
SHAPE = (1.00, 0.74, 0.92, 0.72, 0.84, 0.90)


def _hex_points(cx: float, cy: float, radius: float, factors=None):
    points = []
    for i in range(6):
        angle = -math.pi / 2 + i * math.pi / 3
        r = radius * (factors[i] if factors else 1.0)
        points.append((cx + math.cos(angle) * r, cy + math.sin(angle) * r))
    return points


def _linear(size: int, start, end) -> Image.Image:
    """Sol üstten sağ alta doğrusal renk geçişi."""
    ramp = np.linspace(0.0, 1.0, size, dtype=np.float32)
    t = ((ramp[None, :] + ramp[:, None]) / 2.0)[..., None]
    a = np.array(start, dtype=np.float32)
    b = np.array(end, dtype=np.float32)
    return Image.fromarray((a + (b - a) * t).astype(np.uint8))


def _radial_alpha(size: int, cx: float, cy: float, radius: float, peak: float) -> Image.Image:
    ys, xs = np.mgrid[0:size, 0:size].astype(np.float32)
    dist = np.sqrt((xs - cx * size) ** 2 + (ys - cy * size) ** 2) / (radius * size)
    alpha = np.clip(1.0 - dist, 0.0, 1.0) ** 2 * peak
    return Image.fromarray((alpha * 255).astype(np.uint8))


def _background(size: int) -> Image.Image:
    bg = _linear(size, INK_TOP, INK_BOTTOM).convert("RGBA")
    for color, (cx, cy), radius, peak in (
        (MINT, (0.22, 0.14), 0.78, 0.34),
        (PERIWINKLE, (0.95, 0.98), 0.60, 0.12),
    ):
        glow = Image.new("RGBA", (size, size), color + (0,))
        glow.putalpha(_radial_alpha(size, cx, cy, radius, peak))
        bg = Image.alpha_composite(bg, glow)
    return bg


def _mark(size: int, scale: float) -> Image.Image:
    """Saydam zemin üzerinde radar işareti."""
    cx = size / 2
    cy = size * 0.515
    radius = size * 0.36 * scale
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))

    # Izgara: dış altıgen, iç altıgen ve eksenler.
    grid = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(grid)
    outer = _hex_points(cx, cy, radius)
    draw.line(outer + [outer[0]], fill=(255, 255, 255, 58), width=round(size * 0.011), joint="curve")
    inner = _hex_points(cx, cy, radius * 0.5)
    draw.line(inner + [inner[0]], fill=(255, 255, 255, 26), width=round(size * 0.007), joint="curve")
    for point in outer:
        draw.line([(cx, cy), point], fill=(255, 255, 255, 20), width=round(size * 0.006))
    layer = Image.alpha_composite(layer, grid)

    # Oyuncu şekli.
    shape = _hex_points(cx, cy, radius, SHAPE)
    mask = Image.new("L", (size, size), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.polygon(shape, fill=255)
    mask_draw.line(shape + [shape[0]], fill=255, width=round(size * 0.03), joint="curve")
    for x, y in shape:  # köşeleri yuvarlat
        r = size * 0.015
        mask_draw.ellipse((x - r, y - r, x + r, y + r), fill=255)

    glow = Image.new("RGBA", (size, size), MINT + (0,))
    glow.putalpha(mask.filter(ImageFilter.GaussianBlur(size * 0.045)).point(lambda v: int(v * 0.55)))
    layer = Image.alpha_composite(layer, glow)

    fill = _linear(size, MINT_LIGHT, MINT_DEEP).convert("RGBA")
    fill.putalpha(mask)
    layer = Image.alpha_composite(layer, fill)

    # Şeklin içinde, merkeze doğru hafif koyulaşan derinlik.
    facets = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    facet_draw = ImageDraw.Draw(facets)
    for i in range(0, 6, 2):
        facet_draw.polygon([(cx, cy), shape[i], shape[(i + 1) % 6]], fill=(2, 40, 26, 26))
    facets.putalpha(ImageChops.multiply(facets.getchannel("A"), mask))
    layer = Image.alpha_composite(layer, facets)

    # Tepe noktası: keşfedilen yetenek.
    top_x, top_y = shape[0]
    spark = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    spark_draw = ImageDraw.Draw(spark)
    halo = size * 0.060 * scale
    spark_draw.ellipse((top_x - halo, top_y - halo, top_x + halo, top_y + halo), fill=(255, 255, 255, 90))
    spark = spark.filter(ImageFilter.GaussianBlur(size * 0.018))
    spark_draw = ImageDraw.Draw(spark)
    ring = size * 0.040 * scale
    core = size * 0.026 * scale
    spark_draw.ellipse((top_x - ring, top_y - ring, top_x + ring, top_y + ring), fill=INK_BOTTOM + (255,))
    spark_draw.ellipse((top_x - core, top_y - core, top_x + core, top_y + core), fill=(255, 255, 255, 255))
    return Image.alpha_composite(layer, spark)


def render_icon() -> Image.Image:
    size = SIZE * SS
    image = Image.alpha_composite(_background(size), _mark(size, 1.0))
    return image.resize((SIZE, SIZE), Image.LANCZOS).convert("RGB")


def render_foreground() -> Image.Image:
    """Android uyarlanabilir ikon ön planı — güvenli alan için küçültülmüş."""
    size = SIZE * SS
    return _mark(size, 0.70).resize((SIZE, SIZE), Image.LANCZOS)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", type=Path, help="Varlıklara dokunmadan tek PNG yaz")
    args = parser.parse_args()

    icon = render_icon()
    if args.preview:
        icon.save(args.preview)
        print(f"wrote {args.preview}")
        return

    ICON_DIR.mkdir(parents=True, exist_ok=True)
    BRANDING.parent.mkdir(parents=True, exist_ok=True)
    foreground = render_foreground()
    for path, image in (
        (ICON_DIR / "app_icon.png", icon),
        (BRANDING, icon),
        (ICON_DIR / "app_icon_foreground.png", foreground),
    ):
        image.save(path, optimize=True)
        print(f"wrote {path.relative_to(ROOT)} ({path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()

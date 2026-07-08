#!/usr/bin/env python3
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


BASE_SIZE = 1024
ACCENT = (59, 130, 246, 255)
ACCENT_SOFT = (59, 130, 246, 120)
BACKGROUND_DARK = (10, 10, 11, 255)
BACKGROUND_MID = (21, 21, 24, 255)
BACKGROUND_LIGHT = (34, 34, 38, 255)
NOTCH = (16, 16, 18, 255)
NOTCH_EDGE = (255, 255, 255, 22)
OUTER_EDGE = (255, 255, 255, 16)


def clamp(value: float) -> int:
    return max(0, min(255, int(round(value))))


def mix(color_a: tuple[int, int, int, int], color_b: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    return tuple(clamp(a + (b - a) * t) for a, b in zip(color_a, color_b))


def create_canvas() -> Image.Image:
    image = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), BACKGROUND_DARK)
    pixels = image.load()

    for y in range(BASE_SIZE):
        v = y / (BASE_SIZE - 1)
        vertical = mix(BACKGROUND_LIGHT, BACKGROUND_DARK, v)
        for x in range(BASE_SIZE):
            h = x / (BASE_SIZE - 1)
            diagonal = mix(vertical, BACKGROUND_MID, h * 0.28)

            dx = (x - BASE_SIZE * 0.52) / (BASE_SIZE * 0.34)
            dy = (y - BASE_SIZE * 0.58) / (BASE_SIZE * 0.34)
            spotlight = max(0.0, 1.0 - math.sqrt(dx * dx + dy * dy))
            glow = spotlight ** 1.8

            r = diagonal[0] + 18 * glow
            g = diagonal[1] + 18 * glow
            b = diagonal[2] + 24 * glow
            pixels[x, y] = (clamp(r), clamp(g), clamp(b), 255)

    vignette = Image.new("L", (BASE_SIZE, BASE_SIZE), 0)
    vdraw = ImageDraw.Draw(vignette)
    vdraw.ellipse((-120, -80, BASE_SIZE + 120, BASE_SIZE + 120), fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(120))
    vignette_pixels = vignette.load()
    pixels = image.load()
    for y in range(BASE_SIZE):
        for x in range(BASE_SIZE):
            fade = 1.0 - vignette_pixels[x, y] / 255.0
            if fade > 0:
                r, g, b, a = pixels[x, y]
                pixels[x, y] = (
                    clamp(r * (1 - 0.12 * fade)),
                    clamp(g * (1 - 0.12 * fade)),
                    clamp(b * (1 - 0.12 * fade)),
                    a,
                )
    return image


def draw_notch(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    center_x = BASE_SIZE // 2

    pill_width = 250
    pill_height = 60
    pill_box = (
        center_x - pill_width // 2,
        0,
        center_x + pill_width // 2,
        pill_height,
    )
    draw.rounded_rectangle(pill_box, radius=30, fill=NOTCH)

    shadow = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow)
    shadow_draw.rounded_rectangle((pill_box[0] + 8, pill_box[3] - 2, pill_box[2] - 8, pill_box[3] + 18), radius=16, fill=(0, 0, 0, 150))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    image.alpha_composite(shadow)

    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle(pill_box, radius=30, outline=NOTCH_EDGE, width=2)
    draw.rounded_rectangle((pill_box[0] + 14, pill_box[1] + 6, pill_box[2] - 14, pill_box[1] + 18), radius=8, fill=(255, 255, 255, 16))

    # subtle body under the notch to anchor the motif
    body = (
        center_x - 170,
        90,
        center_x + 170,
        360,
    )
    draw.rounded_rectangle(body, radius=88, fill=(0, 0, 0, 24))


def draw_sparkle(image: Image.Image) -> None:
    accent = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), (0, 0, 0, 0))
    glow = ImageDraw.Draw(accent)

    cx = BASE_SIZE // 2
    cy = 620

    glow.ellipse((cx - 150, cy - 150, cx + 150, cy + 150), fill=ACCENT_SOFT)
    glow.ellipse((cx - 85, cy - 85, cx + 85, cy + 85), fill=(80, 160, 255, 130))

    sparkle = ImageDraw.Draw(accent)
    points = [
        (cx, cy - 92),
        (cx + 30, cy - 32),
        (cx + 92, cy),
        (cx + 30, cy + 32),
        (cx, cy + 92),
        (cx - 30, cy + 32),
        (cx - 92, cy),
        (cx - 30, cy - 32),
    ]
    sparkle.polygon(points, fill=ACCENT)
    sparkle.ellipse((cx - 28, cy - 28, cx + 28, cy + 28), fill=(255, 255, 255, 70))
    sparkle.rounded_rectangle((cx - 11, cy - 118, cx + 11, cy - 16), radius=6, fill=ACCENT)
    sparkle.rounded_rectangle((cx - 118, cy - 11, cx - 16, cy + 11), radius=6, fill=ACCENT)
    sparkle.rounded_rectangle((cx + 16, cy - 11, cx + 118, cy + 11), radius=6, fill=ACCENT)

    accent = accent.filter(ImageFilter.GaussianBlur(12))
    image.alpha_composite(accent)

    draw = ImageDraw.Draw(image)
    draw.polygon(points, fill=ACCENT)
    draw.ellipse((cx - 28, cy - 28, cx + 28, cy + 28), fill=(245, 250, 255, 180))
    draw.rounded_rectangle((cx - 9, cy - 112, cx + 9, cy - 16), radius=5, fill=(245, 250, 255, 210))
    draw.rounded_rectangle((cx - 112, cy - 9, cx - 16, cy + 9), radius=5, fill=(245, 250, 255, 180))
    draw.rounded_rectangle((cx + 16, cy - 9, cx + 112, cy + 9), radius=5, fill=(245, 250, 255, 180))


def render_icon() -> Image.Image:
    image = create_canvas()
    draw_notch(image)
    draw_sparkle(image)

    border = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), (0, 0, 0, 0))
    border_draw = ImageDraw.Draw(border)
    border_draw.rounded_rectangle((12, 12, BASE_SIZE - 12, BASE_SIZE - 12), radius=190, outline=OUTER_EDGE, width=2)
    image.alpha_composite(border)
    return image


def sizes() -> list[tuple[str, int, int, str]]:
    return [
        ("AppIcon_16x16.png", 16, 16, "1x"),
        ("AppIcon_16x16@2x.png", 32, 32, "2x"),
        ("AppIcon_32x32.png", 32, 32, "1x"),
        ("AppIcon_32x32@2x.png", 64, 64, "2x"),
        ("AppIcon_128x128.png", 128, 128, "1x"),
        ("AppIcon_128x128@2x.png", 256, 256, "2x"),
        ("AppIcon_256x256.png", 256, 256, "1x"),
        ("AppIcon_256x256@2x.png", 512, 512, "2x"),
        ("AppIcon_512x512.png", 512, 512, "1x"),
        ("AppIcon_512x512@2x.png", 1024, 1024, "2x"),
    ]


def main() -> None:
    repo_root = Path(__file__).resolve().parents[1]
    output_dir = repo_root / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
    output_dir.mkdir(parents=True, exist_ok=True)

    icon = render_icon()
    for filename, width, height, _scale in sizes():
        resized = icon.resize((width, height), Image.Resampling.LANCZOS)
        resized.save(output_dir / filename)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


BASE_SIZE = 1024
ACCENT = (59, 130, 246, 255)
ACCENT_GLOW = (59, 130, 246, 110)
BACKGROUND_TOP = (16, 16, 18, 255)
BACKGROUND_BOTTOM = (8, 8, 9, 255)
NOTCH = (11, 11, 13, 255)
NOTCH_EDGE = (255, 255, 255, 18)


def mix(a: tuple[int, int, int, int], b: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


def create_background() -> Image.Image:
    image = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), BACKGROUND_BOTTOM)
    pixels = image.load()

    for y in range(BASE_SIZE):
        vertical = mix(BACKGROUND_TOP, BACKGROUND_BOTTOM, y / (BASE_SIZE - 1))
        for x in range(BASE_SIZE):
            lateral = abs(x - BASE_SIZE / 2) / (BASE_SIZE / 2)
            center_lift = max(0.0, 1.0 - lateral) ** 1.7
            r = min(255, int(vertical[0] + center_lift * 10))
            g = min(255, int(vertical[1] + center_lift * 10))
            b = min(255, int(vertical[2] + center_lift * 14))
            pixels[x, y] = (r, g, b, 255)

    vignette = Image.new("L", (BASE_SIZE, BASE_SIZE), 0)
    vignette_draw = ImageDraw.Draw(vignette)
    vignette_draw.ellipse((-80, -60, BASE_SIZE + 80, BASE_SIZE + 80), fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(130))
    vpx = vignette.load()
    for y in range(BASE_SIZE):
        for x in range(BASE_SIZE):
            fade = 1.0 - vpx[x, y] / 255.0
            if fade:
                r, g, b, a = pixels[x, y]
                pixels[x, y] = (
                    int(r * (1 - fade * 0.08)),
                    int(g * (1 - fade * 0.08)),
                    int(b * (1 - fade * 0.08)),
                    a,
                )

    return image


def draw_notch(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    width = 238
    height = 54
    left = (BASE_SIZE - width) // 2
    pill = (left, 0, left + width, height)
    shadow = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((left + 6, 2, left + width - 6, height + 18), radius=24, fill=(0, 0, 0, 110))
    image.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(12)))
    draw.rounded_rectangle(pill, radius=27, fill=NOTCH)
    draw.rounded_rectangle(pill, radius=27, outline=NOTCH_EDGE, width=2)


def draw_music_note(image: Image.Image) -> None:
    glow = Image.new("RGBA", (BASE_SIZE, BASE_SIZE), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    cx = BASE_SIZE // 2
    cy = 615

    # Soft glow behind the glyph.
    gdraw.ellipse((cx - 170, cy - 170, cx + 170, cy + 170), fill=ACCENT_GLOW)
    gdraw.ellipse((cx - 112, cy - 112, cx + 112, cy + 112), fill=(80, 160, 255, 70))
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(18)))

    draw = ImageDraw.Draw(image)

    # Music note stem.
    stem_w = 44
    stem_h = 255
    stem_x = cx + 62
    stem_y = cy - 155
    draw.rounded_rectangle((stem_x, stem_y, stem_x + stem_w, stem_y + stem_h), radius=20, fill=ACCENT)

    # Flag on the stem.
    flag = [
        (stem_x + stem_w - 4, stem_y + 18),
        (stem_x + stem_w + 118, stem_y + 58),
        (stem_x + stem_w + 118, stem_y + 126),
        (stem_x + stem_w - 4, stem_y + 88),
    ]
    draw.polygon(flag, fill=ACCENT)

    # Note heads.
    head_r = 58
    head1 = (cx - 132, cy + 12, cx - 132 + head_r * 2, cy + 12 + head_r * 2)
    head2 = (cx - 46, cy + 70, cx - 46 + head_r * 2, cy + 70 + head_r * 2)
    draw.ellipse(head1, fill=ACCENT)
    draw.ellipse(head2, fill=ACCENT)

    # Sparkle accent at the upper-right of the glyph group.
    sparkle_cx = cx + 136
    sparkle_cy = cy - 122
    sparkle_points = [
        (sparkle_cx, sparkle_cy - 52),
        (sparkle_cx + 14, sparkle_cy - 14),
        (sparkle_cx + 52, sparkle_cy),
        (sparkle_cx + 14, sparkle_cy + 14),
        (sparkle_cx, sparkle_cy + 52),
        (sparkle_cx - 14, sparkle_cy + 14),
        (sparkle_cx - 52, sparkle_cy),
        (sparkle_cx - 14, sparkle_cy - 14),
    ]
    draw.polygon(sparkle_points, fill=ACCENT)
    draw.ellipse((sparkle_cx - 18, sparkle_cy - 18, sparkle_cx + 18, sparkle_cy + 18), fill=(245, 250, 255, 185))


def render_icon() -> Image.Image:
    image = create_background()
    draw_notch(image)
    draw_music_note(image)
    return image


def sizes() -> list[tuple[str, int, int]]:
    return [
        ("AppIcon_16x16.png", 16, 16),
        ("AppIcon_16x16@2x.png", 32, 32),
        ("AppIcon_32x32.png", 32, 32),
        ("AppIcon_32x32@2x.png", 64, 64),
        ("AppIcon_128x128.png", 128, 128),
        ("AppIcon_128x128@2x.png", 256, 256),
        ("AppIcon_256x256.png", 256, 256),
        ("AppIcon_256x256@2x.png", 512, 512),
        ("AppIcon_512x512.png", 512, 512),
        ("AppIcon_512x512@2x.png", 1024, 1024),
    ]


def main() -> None:
    repo_root = Path(__file__).resolve().parents[1]
    output_dir = repo_root / "Resources" / "Assets.xcassets" / "AppIcon.appiconset"
    output_dir.mkdir(parents=True, exist_ok=True)

    icon = render_icon()
    for filename, width, height in sizes():
        icon.resize((width, height), Image.Resampling.LANCZOS).save(output_dir / filename)


if __name__ == "__main__":
    main()

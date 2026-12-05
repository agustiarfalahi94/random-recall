#!/usr/bin/env python3
"""Build the paid-ad creatives for Meta and Google in `store/promo/`.

    python3 tools/make_promo_ads.py            # every size, both locales
    python3 tools/make_promo_ads.py id         # only Bahasa Indonesia

Outputs, per locale:

    store/promo/meta-feed-<lang>.png        1080x1080   Meta/Instagram feed
    store/promo/meta-story-<lang>.png       1080x1920   Stories, Reels cover, TikTok
    store/promo/google-display-<lang>.png   1200x628    Google Display / Demand Gen

These are ad creatives, not Play Store assets: the listing graphics live in
`store/assets/` and are built by `make_store_graphics.py` /
`make_store_screenshots.py`. What differs here is the promise — an ad has to say
one concrete thing in the first second, so each creative pairs a short claim
with a real device capture and a call to action.

Copy rules that keep these creatives honest: everything they claim is also
claimed in `store/PLAY_STORE_LISTING.md` (free, no subscription, no in-app
purchases, ads-supported). Do not invent a price, a rating or a feature here —
`tools/claims.json` is the list of what the app may say about itself.

Device captures come from `store/raw/` with the same crop as the Play
screenshots, so the ads show the same build the store does.
"""

from __future__ import annotations

import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "store" / "raw"
OUT = ROOT / "store" / "promo"

SS = 2  # supersample: draw at 2x, downscale for smooth edges

TOP = (20, 10, 44)
BOTTOM = (74, 36, 156)
INK = (255, 255, 255, 255)
MUTED = (208, 194, 255, 255)
BODY = (237, 232, 255, 255)
ACCENT = (178, 142, 255, 255)
DEEP = (31, 15, 66, 255)

# name -> (width, height, layout). "tall" stacks copy over a device that bleeds
# off the bottom edge; "wide" puts the copy left and the device right.
SIZES = {
    "meta-feed": (1080, 1080, "tall"),
    "meta-story": (1080, 1920, "tall"),
    "google-display": (1200, 628, "wide"),
}

# The capture and crop for each locale mirror `make_store_screenshots.py`: the
# English captures come off the 12T (taller status bar, visible ad strip), the
# Indonesian ones off the 15 (ad strip already collapsed).
CAPTURES = {
    "en": {"raw": RAW, "crop": (96, 200)},
    "id": {"raw": RAW / "id", "crop": (140, 60)},
}

COPY = {
    ("en", "tall"): {
        "badge": "FREE · NO SUBSCRIPTION",
        "headline": ["Turn your notes", "into flashcards"],
        "sub": ["Answer from memory, a few", "seconds a day — and it sticks."],
        "cta": "Try it free",
        "foot": "Available on Google Play",
    },
    ("en", "wide"): {
        "badge": "FREE · NO SUBSCRIPTION",
        "headline": ["Turn your notes", "into flashcards"],
        "sub": ["Active recall and spaced repetition,", "without building a schedule."],
        "cta": "Try it free",
        "foot": "Available on Google Play",
    },
    ("id", "tall"): {
        "badge": "GRATIS · TANPA LANGGANAN",
        "headline": ["Ubah catatanmu", "jadi flashcard"],
        "sub": ["Jawab dari ingatan, beberapa", "detik sehari — dan melekat."],
        "cta": "Coba gratis",
        "foot": "Tersedia di Google Play",
    },
    ("id", "wide"): {
        "badge": "GRATIS · TANPA LANGGANAN",
        "headline": ["Ubah catatanmu", "jadi flashcard"],
        "sub": ["Active recall dan pengulangan berjeda,", "tanpa menyusun jadwal."],
        "cta": "Coba gratis",
        "foot": "Tersedia di Google Play",
    },
}


def L(n: float) -> int:
    return int(round(n * SS))


def font(size: float, bold: bool = True) -> ImageFont.FreeTypeFont:
    for path in (
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf"
        if bold
        else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "/Library/Fonts/Arial.ttf",
    ):
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, L(size))
            except OSError:
                continue
    return ImageFont.load_default()


def gradient(w: int, h: int) -> Image.Image:
    strip = Image.new("RGB", (1, h))
    px = strip.load()
    for y in range(h):
        t = y / (h - 1)
        px[0, y] = tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
    return strip.resize((w, h), Image.BILINEAR).convert("RGBA")


def glow(size: tuple[int, int], centre: tuple[int, int], radius: int, colour) -> Image.Image:
    layer = Image.new("RGBA", size, (0, 0, 0, 0))
    x, y = centre
    ImageDraw.Draw(layer).ellipse((x - radius, y - radius, x + radius, y + radius), fill=colour)
    return layer.filter(ImageFilter.GaussianBlur(radius // 2))


def rounded(img: Image.Image, radius: int) -> Image.Image:
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width, img.height), radius=radius, fill=255)
    out = img.copy()
    out.putalpha(mask)
    return out


def badge(img: Image.Image, xy: tuple[int, int], text: str) -> int:
    """Translucent pill with tracked capitals; returns its bottom y."""
    fnt = font(17)
    tracking = int(L(2.4))
    d = ImageDraw.Draw(img)
    text_w = sum(fnt.getlength(c) for c in text) + tracking * (len(text) - 1)
    ascent, descent = fnt.getmetrics()
    pad_x, pad_y = L(20), L(12)
    x, y = xy
    height = ascent + descent + pad_y * 2

    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rounded_rectangle(
        (x, y, x + text_w + pad_x * 2, y + height),
        radius=height // 2,
        fill=(255, 255, 255, 40),
        outline=(255, 255, 255, 78),
        width=max(1, L(1)),
    )
    cx = x + pad_x
    for ch in text:
        ld.text((cx, y + pad_y), ch, font=fnt, fill=INK)
        cx += fnt.getlength(ch) + tracking
    img.alpha_composite(layer)
    return int(y + height)


def button(img: Image.Image, xy: tuple[int, int], text: str) -> int:
    """Solid accent call-to-action pill; returns its bottom y."""
    fnt = font(28)
    d = ImageDraw.Draw(img)
    pad_x, pad_y = L(38), L(19)
    text_w = d.textlength(text, font=fnt)
    ascent, descent = fnt.getmetrics()
    height = ascent + descent + pad_y * 2
    x, y = xy

    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rounded_rectangle(
        (x, y, x + text_w + pad_x * 2, y + height), radius=height // 2, fill=DEEP
    )
    ld.text((x + pad_x, y + pad_y), text, font=fnt, fill=INK)
    img.alpha_composite(layer)
    return int(y + height)


def lines(d: ImageDraw.ImageDraw, x: int, y: int, rows: list[str], fnt, fill, leading: int) -> int:
    for row in rows:
        d.text((x, y), row, font=fnt, fill=fill)
        y += leading
    return y


def device(locale: dict, width: int, max_h: int) -> Image.Image:
    """The home capture, cropped like the Play screenshots and scaled to fit.

    `max_h` may be up to 40% larger than the space actually left under the copy:
    the overshoot is what crops the device off the bottom edge the way a print ad
    does, instead of shrinking it into a stamp in the middle of the canvas.
    """
    shot = Image.open(locale["raw"] / "home.png").convert("RGB")
    top_crop, bottom_crop = locale["crop"]
    shot = shot.crop((0, top_crop, shot.width, shot.height - bottom_crop))
    scale = min(width / shot.width, max_h / shot.height)
    shot = shot.resize((int(shot.width * scale), int(shot.height * scale)), Image.LANCZOS)
    return rounded(shot, L(28))


def place_device(canvas: Image.Image, shot: Image.Image, x: int, top: int) -> None:
    """Composite the device with a soft shadow at `top`; the bottom may run off."""
    shadow = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (x + L(8), top + L(18), x + shot.width + L(8), top + shot.height + L(18)),
        radius=L(28),
        fill=(0, 0, 0, 135),
    )
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(L(18))))
    canvas.alpha_composite(shot, (x, top))


def render(lang: str, name: str) -> None:
    w, h, mode = SIZES[name]
    c = COPY[(lang, mode)]
    canvas = gradient(w * SS, h * SS)
    canvas.alpha_composite(glow(canvas.size, (L(w * 0.82), L(h * 0.10)), L(w * 0.34), (150, 110, 255, 110)))
    canvas.alpha_composite(glow(canvas.size, (L(w * 0.10), L(h * 0.95)), L(w * 0.28), (92, 58, 200, 100)))

    if mode == "tall":
        left = L(80)
        y = badge(canvas, (left, L(96)), c["badge"]) + L(26)
        d = ImageDraw.Draw(canvas)
        y = lines(d, left, y, c["headline"], font(78), INK, L(88)) + L(22)
        y = lines(d, left, y, c["sub"], font(30, bold=False), BODY, L(42)) + L(30)
        y = button(canvas, (left, y), c["cta"]) + L(20)
        d = ImageDraw.Draw(canvas)
        d.text((left, y), c["foot"], font=font(22, bold=False), fill=MUTED)

        # Everything under the copy belongs to the device, cropped at the bottom.
        top = y + L(58)
        shot = device(CAPTURES[lang], int(w * SS * 0.78), int((canvas.height - top) * 1.4))
        place_device(canvas, shot, (canvas.width - shot.width) // 2, top)

    else:  # wide
        left = L(64)
        y = badge(canvas, (left, L(64)), c["badge"]) + L(18)
        d = ImageDraw.Draw(canvas)
        y = lines(d, left, y, c["headline"], font(60), INK, L(68)) + L(14)
        y = lines(d, left, y, c["sub"], font(25, bold=False), BODY, L(34)) + L(26)
        y = button(canvas, (left, y), c["cta"]) + L(14)
        d = ImageDraw.Draw(canvas)
        d.text((left, y), c["foot"], font=font(19, bold=False), fill=MUTED)

        top = L(28)
        shot = device(CAPTURES[lang], int(w * SS * 0.36), canvas.height - top)
        place_device(canvas, shot, canvas.width - shot.width - L(64), top)

    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}-{lang}.png"
    canvas.convert("RGB").resize((w, h), Image.LANCZOS).save(path, "PNG", optimize=True)
    print(f"wrote {path.relative_to(ROOT)}")


def main() -> None:
    wanted = sys.argv[1:] or list(CAPTURES)
    for code in wanted:
        if code not in CAPTURES:
            raise SystemExit(f"unknown locale {code!r}; pick from {', '.join(CAPTURES)}")
        for name in SIZES:
            if not (CAPTURES[code]["raw"] / "home.png").exists():
                print(f"skip {code}/{name}: no capture in {CAPTURES[code]['raw']}/")
                continue
            render(code, name)


if __name__ == "__main__":
    main()

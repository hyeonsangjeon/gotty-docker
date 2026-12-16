#!/usr/bin/env python3
"""Make the README demo and social preview from tests/browser.py captures."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ASSETS = Path(__file__).resolve().parents[1] / "assets"
INK = "#f3f6fc"
MINT = "#77e8ca"
MUTED = "#b1bdd1"
BG = "#10131c"


def font(size, bold=False):
    for path in (
        Path("/System/Library/Fonts/Supplemental") / ("Arial Bold.ttf" if bold else "Arial.ttf"),
        Path("/usr/share/fonts/truetype/dejavu") / ("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"),
    ):
        if path.exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size=size)


def capture(directory, phase, index):
    path = directory / f"{phase}-{index}.png"
    with Image.open(path) as image:
        if image.size != (720, 405):
            raise ValueError(f"Expected a 720x405 browser capture, got {image.size} in {path}")
        return image.convert("RGB")


def render_demo(before, after):
    cut = Image.new("RGB", before[0].size, BG)
    draw = ImageDraw.Draw(cut)
    draw.text((360, 174), "10 seconds later", MINT, font(38, True), anchor="mm")
    draw.text((360, 225), "Reopening the tab", INK, font(22), anchor="mm")

    frames = [frame.quantize(colors=128) for frame in [*before, cut, *after]]
    path = ASSETS / "demo.gif"
    frames[0].save(
        path, save_all=True, append_images=frames[1:], loop=0,
        duration=[1000, 1000, 1200, 1400, 1000, 1000, 2000], optimize=True,
    )
    if path.stat().st_size > 2 * 1024 * 1024:
        raise ValueError("demo.gif exceeds 2 MiB")


def render_social(terminal):
    image = Image.new("RGB", (1280, 640), BG)
    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle((60, 62, 112, 114), radius=12, fill=MINT)
    draw.line([(74, 78), (85, 88), (74, 98)], fill=BG, width=5)
    draw.line([(88, 98), (99, 98)], fill=BG, width=5)
    draw.text((132, 87), "GoTTY Docker", INK, font(34, True), anchor="lm")

    draw.text((58, 211), "Close the tab.", INK, font(52, True))
    draw.text((58, 276), "Keep it running.", MINT, font(52, True))
    draw.text((60, 366), "A shared tmux terminal in your browser.", MUTED, font(21))
    draw.text((60, 560), "github.com/hyeonsangjeon/gotty-docker", MUTED, font(20))

    draw.rounded_rectangle((504, 108, 1242, 531), radius=15, fill="#252b39", outline="#424c60")
    image.paste(terminal, (513, 117))
    image.save(ASSETS / "social-preview.png", optimize=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path, help="Directory passed to tests/browser.py --frames")
    args = parser.parse_args()
    ASSETS.mkdir(exist_ok=True)
    first = [capture(args.frames, "before", i) for i in (1, 2, 3)]
    second = [capture(args.frames, "after", i) for i in (1, 2, 3)]
    render_demo(first, second)
    render_social(second[-1])

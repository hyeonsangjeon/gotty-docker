#!/usr/bin/env python3
from __future__ import annotations

from pathlib import Path
from typing import Iterable

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"
SOCIAL = ASSETS / "social-preview.png"
DEMO = ASSETS / "demo.gif"

BG = (10, 14, 24)
PANEL = (20, 28, 45)
PANEL_2 = (27, 38, 59)
INK = (238, 245, 255)
MUTED = (145, 161, 181)
GREEN = (77, 224, 151)
CYAN = (85, 205, 252)
YELLOW = (255, 204, 102)
RED = (255, 94, 104)
BLUE = (118, 139, 255)
PURPLE = (203, 128, 255)


def font(size: int, bold: bool = False, mono: bool = False) -> ImageFont.FreeTypeFont:
    candidates = []
    if mono:
        candidates.extend(
            [
                "/System/Library/Fonts/Menlo.ttc",
                "/System/Library/Fonts/Supplemental/Courier New.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
            ]
        )
    elif bold:
        candidates.extend(
            [
                "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
                "/System/Library/Fonts/Supplemental/Helvetica Bold.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
            ]
        )
    else:
        candidates.extend(
            [
                "/System/Library/Fonts/Supplemental/Arial.ttf",
                "/System/Library/Fonts/Supplemental/Helvetica.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            ]
        )

    for candidate in candidates:
        if Path(candidate).exists():
            return ImageFont.truetype(candidate, size)

    return ImageFont.load_default()


def rounded(draw: ImageDraw.ImageDraw, box: tuple[int, int, int, int], fill: tuple[int, int, int], radius: int = 18) -> None:
    draw.rounded_rectangle(box, radius=radius, fill=fill)


def text(draw: ImageDraw.ImageDraw, xy: tuple[int, int], value: str, fill: tuple[int, int, int], size: int, *, bold: bool = False, mono: bool = False) -> None:
    draw.text(xy, value, fill=fill, font=font(size, bold=bold, mono=mono))


def terminal_window(draw: ImageDraw.ImageDraw, box: tuple[int, int, int, int], lines: Iterable[tuple[str, tuple[int, int, int]]]) -> None:
    x1, y1, x2, y2 = box
    rounded(draw, box, PANEL, 20)
    draw.rounded_rectangle((x1, y1, x2, y1 + 46), radius=20, fill=PANEL_2)
    draw.rectangle((x1, y1 + 26, x2, y1 + 46), fill=PANEL_2)

    for i, color in enumerate([RED, YELLOW, GREEN]):
        draw.ellipse((x1 + 20 + i * 24, y1 + 16, x1 + 32 + i * 24, y1 + 28), fill=color)

    text(draw, (x1 + 105, y1 + 12), "gotty-docker / authenticated shell", MUTED, 16, mono=True)

    y = y1 + 72
    for line, color in lines:
        text(draw, (x1 + 26, y), line, color, 21, mono=True)
        y += 32


def render_social() -> None:
    img = Image.new("RGB", (1280, 640), BG)
    draw = ImageDraw.Draw(img)

    for offset, color in [(0, BLUE), (24, CYAN), (48, GREEN)]:
        draw.line((0, 610 - offset, 1280, 510 - offset), fill=color, width=3)

    rounded(draw, (56, 56, 1224, 584), (14, 20, 34), 28)
    draw.rectangle((56, 56, 1224, 114), fill=(18, 26, 43))

    text(draw, (88, 88), "modenaf360/gotty-docker", CYAN, 28, bold=True)
    text(draw, (88, 164), "GoTTY Docker", INK, 80, bold=True)
    text(draw, (92, 270), "Share a real terminal in the browser.", MUTED, 34)
    text(draw, (92, 318), "Ubuntu 26.04 + GoTTY v1.8.0", GREEN, 30, bold=True)
    text(draw, (92, 356), "Basic Auth out of the box", CYAN, 27, bold=True)

    pills = [
        ("docker run", BLUE),
        ("compose ready", GREEN),
        ("tmux cockpit", PURPLE),
        ("zero-port tunnels", YELLOW),
    ]
    for idx, (label, color) in enumerate(pills):
        row = idx // 2
        col = idx % 2
        x = 92 + col * 230
        y = 420 + row * 58
        width = int(draw.textlength(label, font=font(22, bold=True))) + 34
        draw.rounded_rectangle((x, y, x + width, y + 46), radius=23, fill=(26, 37, 58), outline=color, width=2)
        text(draw, (x + 17, y + 10), label, color, 22, bold=True)

    terminal_lines = [
        ("$ docker run -p 8989:8080 \\", CYAN),
        ("  -e GOTTY_USER=gotty \\", INK),
        ("  -e GOTTY_PASSWORD='***' \\", INK),
        ("  modenaf360/gotty-docker", INK),
        ("GoTTY is serving a protected shell", GREEN),
    ]
    terminal_window(draw, (700, 158, 1168, 476), terminal_lines)

    text(draw, (92, 530), "github.com/hyeonsangjeon/gotty-docker", MUTED, 24, mono=True)
    img.save(SOCIAL)


DEMO_WIDTH = 720
DEMO_HEIGHT = 405
MAX_DEMO_FRAMES = 60
MAX_DEMO_BYTES = 2 * 1024 * 1024


def demo_frame(typed_lines: list[str], footer: str, cursor: bool) -> Image.Image:
    img = Image.new("RGB", (DEMO_WIDTH, DEMO_HEIGHT), BG)
    draw = ImageDraw.Draw(img)

    text(draw, (32, 20), "GoTTY Docker", INK, 28, bold=True)
    text(draw, (32, 54), "Browser terminal & zero-port tmux cockpit for coding agents", MUTED, 15)

    badge = "Ubuntu 26.04 • GoTTY v1.8.0"
    badge_font = font(12, bold=True)
    badge_w = int(draw.textlength(badge, font=badge_font)) + 22
    draw.rounded_rectangle((DEMO_WIDTH - 32 - badge_w, 22, DEMO_WIDTH - 32, 46), radius=12, fill=(22, 36, 56), outline=CYAN, width=1)
    text(draw, (DEMO_WIDTH - 32 - badge_w + 11, 27), badge, CYAN, 12, bold=True)

    # Compact terminal window sized for 720x405
    x1, y1, x2, y2 = (32, 86, DEMO_WIDTH - 32, 344)
    rounded(draw, (x1, y1, x2, y2), PANEL, 16)
    draw.rounded_rectangle((x1, y1, x2, y1 + 36), radius=16, fill=PANEL_2)
    draw.rectangle((x1, y1 + 20, x2, y1 + 36), fill=PANEL_2)
    for i, color in enumerate([RED, YELLOW, GREEN]):
        draw.ellipse((x1 + 16 + i * 18, y1 + 13, x1 + 26 + i * 18, y1 + 23), fill=color)
    text(draw, (x1 + 80, y1 + 10), "gotty-docker / agent-cockpit (tmux)", MUTED, 13, mono=True)

    y = y1 + 52
    line_font = font(15, mono=True)
    for line in typed_lines:
        if line.startswith("OK"):
            color = GREEN
        elif line.startswith("$"):
            color = CYAN
        elif line.startswith("[0:"):
            color = YELLOW
        else:
            color = INK
        text(draw, (x1 + 20, y), line, color, 15, mono=True)
        y += 28

    if cursor and typed_lines:
        cursor_x = x1 + 20 + int(draw.textlength(typed_lines[-1], font=line_font)) + 3
        draw.rectangle((cursor_x, y - 24, cursor_x + 9, y - 7), fill=GREEN)

    draw.rounded_rectangle((32, 358, DEMO_WIDTH - 32, 388), radius=14, fill=(21, 31, 49))
    text(draw, (48, 365), footer, MUTED, 13)
    return img


def render_demo() -> None:
    script = [
        ("$ docker compose -f docker-compose.agent-cockpit.yml \\", 7),
        ("    --profile tailscale up -d", 4),
        ("OK  0 public TCP ports | HTTPS via Tailscale Serve", 1),
        ("OK  Basic Auth enforced | persistent tmux session", 1),
        ("$ tmux new-session -A -s agent-cockpit", 6),
        ("[0:claude]  [1:codex]  [2:copilot]  [3:shell]", 1),
    ]
    footer_main = "Basic Auth • Tailscale Serve / Cloudflare Tunnel • tmux • amd64 & arm64"
    footer_end = "Zero open ports. Reconnect from any browser without interrupting agents."

    frames: list[Image.Image] = []
    visible: list[str] = []

    for line, steps in script:
        visible.append("")
        if steps <= 1:
            visible[-1] = line
            frames.extend([demo_frame(visible.copy(), footer_main, False)] * 3)
        else:
            chunk = max(1, (len(line) + steps - 1) // steps)
            for idx in range(chunk, len(line) + chunk, chunk):
                visible[-1] = line[:idx]
                frames.append(demo_frame(visible.copy(), footer_main, True))
            frames.append(demo_frame(visible.copy(), footer_main, False))

    frames.extend([demo_frame(visible.copy(), footer_end, i % 2 == 0) for i in range(12)])

    if len(frames) > MAX_DEMO_FRAMES:
        raise ValueError(f"demo.gif has {len(frames)} frames (limit: {MAX_DEMO_FRAMES})")

    quantized = [frame.quantize(colors=64, method=Image.Quantize.MEDIANCUT) for frame in frames]
    quantized[0].save(
        DEMO,
        save_all=True,
        append_images=quantized[1:],
        duration=120,
        loop=0,
        optimize=True,
    )

    if DEMO.stat().st_size > MAX_DEMO_BYTES:
        raise ValueError(f"demo.gif is {DEMO.stat().st_size} bytes (limit: {MAX_DEMO_BYTES})")


def main() -> None:
    ASSETS.mkdir(exist_ok=True)
    render_social()
    render_demo()
    print(SOCIAL)
    print(DEMO)


if __name__ == "__main__":
    main()

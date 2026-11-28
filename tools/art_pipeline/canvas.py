#!/usr/bin/env python3
"""
Core pixel-art canvas, hue-shifted 4-tone color ramps, integer Bresenham geometry,
ASCII pixel-matrix stamping, and Selective Outlining (Sel-Out).
Zero blurry anti-aliasing; every pixel is crisp, deliberateRGBA art.
"""

import io
import os
import time
from pathlib import Path
from PIL import Image

OUTLINE_DARK = (17, 13, 28, 255)
TRANSPARENT = (0, 0, 0, 0)
WHITE = (250, 252, 255, 255)
CREAM = (255, 247, 224, 255)

ROOT = Path(__file__).resolve().parent.parent.parent
ASSETS = ROOT / "assets"


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix_col(c1: tuple, c2: tuple, t: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(round(c1[0] + (c2[0] - c1[0]) * t)))),
        max(0, min(255, int(round(c1[1] + (c2[1] - c1[1]) * t)))),
        max(0, min(255, int(round(c1[2] + (c2[2] - c1[2]) * t)))),
        max(0, min(255, int(round(c1[3] + (c2[3] - c1[3]) * t)))),
    )


def tone(col: tuple, mult: float) -> tuple[int, int, int, int]:
    """Hue-shifted pixel-art shading: shadows shift cool-violet, highlights shift warm-sun."""
    r, g, b, a = col
    if mult < 1.0:
        # Cool shadow shift toward deep indigo
        nr = int(r * mult * 0.90)
        ng = int(g * mult * 0.93)
        nb = int(min(255, b * (mult * 1.08) + (1.0 - mult) * 14))
        return (max(0, min(255, nr)), max(0, min(255, ng)), max(0, min(255, nb)), a)
    else:
        boost = mult - 1.0
        nr = int(r * mult + boost * 22)
        ng = int(g * mult + boost * 16)
        nb = int(b * (1.0 + boost * 0.78) + boost * 6)
        return (max(0, min(255, nr)), max(0, min(255, ng)), max(0, min(255, nb)), a)


def ramp(hex_base: str) -> dict[str, tuple[int, int, int, int]]:
    """Returns a 5-step hue-shifted pixel ramp: dk2, dk, mid, lt, spec."""
    base = hex_rgba(hex_base)
    return {
        "dk2": tone(base, 0.48),
        "dk": tone(base, 0.70),
        "mid": base,
        "lt": tone(base, 1.22),
        "spec": tone(base, 1.48),
    }


class PixelCanvas:
    """Crisp integer-grid pixel canvas with alpha blending, ASCII bitmap stamps, and Sel-Out."""

    def __init__(self, w: int, h: int, bg: tuple = TRANSPARENT):
        self.w = w
        self.h = h
        self.img = Image.new("RGBA", (w, h), bg)
        self.px_access = self.img.load()

    def px(self, x: int, y: int, col: tuple) -> None:
        ix, iy = int(round(x)), int(round(y))
        if 0 <= ix < self.w and 0 <= iy < self.h and col[3] > 0:
            if col[3] >= 255 or self.px_access[ix, iy][3] == 0:
                self.px_access[ix, iy] = col
            else:
                dst = self.px_access[ix, iy]
                sa = col[3] / 255.0
                da = dst[3] / 255.0
                oa = sa + da * (1.0 - sa)
                if oa > 0:
                    r = int((col[0] * sa + dst[0] * da * (1.0 - sa)) / oa)
                    g = int((col[1] * sa + dst[1] * da * (1.0 - sa)) / oa)
                    b = int((col[2] * sa + dst[2] * da * (1.0 - sa)) / oa)
                    self.px_access[ix, iy] = (r, g, b, int(oa * 255))

    def get(self, x: int, y: int) -> tuple:
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.px_access[x, y]
        return TRANSPARENT

    def rect(self, x0: int, y0: int, x1: int, y1: int, col: tuple) -> None:
        ax0, ax1 = int(min(x0, x1)), int(max(x0, x1))
        ay0, ay1 = int(min(y0, y1)), int(max(y0, y1))
        for y in range(max(0, ay0), min(self.h, ay1 + 1)):
            for x in range(max(0, ax0), min(self.w, ax1 + 1)):
                self.px(x, y, col)

    def box_outline(self, x0: int, y0: int, x1: int, y1: int, col: tuple) -> None:
        self.hline(x0, x1, y0, col)
        self.hline(x0, x1, y1, col)
        self.vline(x0, y0, y1, col)
        self.vline(x1, y0, y1, col)

    def hline(self, x0: int, x1: int, y: int, col: tuple) -> None:
        for x in range(int(min(x0, x1)), int(max(x0, x1)) + 1):
            self.px(x, int(y), col)

    def vline(self, x: int, y0: int, y1: int, col: tuple) -> None:
        for y in range(int(min(y0, y1)), int(max(y0, y1)) + 1):
            self.px(int(x), y, col)

    def line(self, x0: int, y0: int, x1: int, y1: int, col: tuple) -> None:
        """Crisp 1px integer Bresenham line."""
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx = abs(x1 - x0)
        sx = 1 if x0 < x1 else -1
        dy = -abs(y1 - y0)
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.px(x0, y0, col)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def oval(self, cx: float, cy: float, rx: float, ry: float, col: tuple) -> None:
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                nx = (x - cx) / rx
                ny = (y - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    self.px(x, y, col)

    def ring(self, cx: float, cy: float, rx: float, ry: float, col: tuple, thickness: float = 1.15) -> None:
        if rx <= 0 or ry <= 0:
            return
        irx = max(0.1, rx - thickness)
        iry = max(0.1, ry - thickness)
        for y in range(int(cy - ry - 1), int(cy + ry + 2)):
            for x in range(int(cx - rx - 1), int(cx + rx + 2)):
                d_out = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                d_in = ((x - cx) / irx) ** 2 + ((y - cy) / iry) ** 2
                if d_out <= 1.0 and d_in >= 1.0:
                    self.px(x, y, col)

    def stamp(self, x0: int, y0: int, rows: list[str], cmap: dict[str, tuple], flip_x: bool = False) -> None:
        """Stamps an authored ASCII pixel-art matrix onto the canvas."""
        for dy, row in enumerate(rows):
            chars = row[::-1] if flip_x else row
            for dx, ch in enumerate(chars):
                if ch in (".", " "):
                    continue
                col = cmap.get(ch)
                if col is not None:
                    self.px(x0 + dx, y0 + dy, col)

    def stamp_centered(self, cx: int, cy: int, rows: list[str], cmap: dict[str, tuple], flip_x: bool = False) -> None:
        if not rows:
            return
        rw = max(len(r) for r in rows)
        rh = len(rows)
        self.stamp(cx - rw // 2, cy - rh // 2, rows, cmap, flip_x=flip_x)

    def selective_outline(self, dark_col: tuple = OUTLINE_DARK) -> None:
        """Applies crisp 1px silhouette outline with subtle top-lit hue tinting (Sel-Out)."""
        snap = self.img.copy()
        src = snap.load()
        for y in range(self.h):
            for x in range(self.w):
                if src[x, y][3] == 0:
                    adj_col = None
                    has_below = False
                    for dx, dy in ((0, 1), (-1, 0), (1, 0), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < self.w and 0 <= ny < self.h and src[nx, ny][3] >= 190:
                            adj_col = src[nx, ny]
                            if dy == 1:
                                has_below = True
                            break
                    if adj_col is not None:
                        if has_below and y < self.h // 2:
                            # Top silhouette edge: blend 28% of neighbor's hue into dark outline
                            tinted = mix_col(dark_col, (adj_col[0], adj_col[1], adj_col[2], 255), 0.24)
                            self.px_access[x, y] = tinted
                        else:
                            self.px_access[x, y] = dark_col

    def white_hit_flash(self, strength: float = 0.80) -> None:
        for y in range(self.h):
            for x in range(self.w):
                c = self.px_access[x, y]
                if c[3] > 0:
                    self.px_access[x, y] = (
                        int(c[0] + (255 - c[0]) * strength),
                        int(c[1] + (255 - c[1]) * strength),
                        int(c[2] + (255 - c[2]) * strength),
                        c[3],
                    )


def safe_save_png(img: Image.Image, full: Path) -> None:
    full.parent.mkdir(parents=True, exist_ok=True)
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    raw = buf.getvalue()
    for attempt in range(6):
        try:
            full.write_bytes(raw)
            return
        except OSError:
            if attempt == 5:
                raise
            time.sleep(0.05 * (attempt + 1))


def save_sheet(
    rel_path: str,
    frames: list[Image.Image],
    manifest: list,
    category: str,
    owner: str,
    anim: str,
    fps: int,
    palette_desc: str = "Aether4Ramp",
    usage: str = "SpriteFramesBuilder",
) -> None:
    full = ASSETS / rel_path
    fw, fh = frames[0].size
    sheet = Image.new("RGBA", (fw * len(frames), fh), TRANSPARENT)
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))
    safe_save_png(sheet, full)
    manifest.append(
        {
            "path": f"assets/{rel_path.replace(os.sep, '/')}",
            "category": category,
            "owner": owner,
            "animation": anim,
            "cell_w": fw,
            "cell_h": fh,
            "frames": len(frames),
            "fps": fps,
            "palette": palette_desc,
            "usage": usage,
            "status": "implemented",
        }
    )

#!/usr/bin/env python3
"""
Aether Crypt — Procedural Pixel-Art Spritesheet Generator (100% Original Assets)
Generates consistent, outlined, shaded RGBA pixel-art spritesheets for:
- 6 playable characters (9 animations each, 32x32 cells)
- 1 allied pet (3 animations, 16x16 cells)
- 11 enemies across 3 biomes (6 animations each, 32x32 or 48x48 cells)
- 3 multi-phase bosses (7 animations each, 64x64 or 96x96 cells)
- 24 weapons across 10 categories (4-frame horizontal sheets)
- 15 projectiles + 17 VFX/summon animations
- 3 biome tilesets + shared interactables + UI/buff/skill icons
"""

import math
import os
import json
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"

OUTLINE = (18, 16, 30, 255)
TRANSPARENT = (0, 0, 0, 0)
WHITE = (248, 250, 255, 255)
SHADOW_SOFT = (12, 10, 22, 100)


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(col, factor: float):
    r, g, b, a = col
    # Subtle cool shift for shadows, warm shift for highlights
    if factor < 1.0:
        return (
            max(0, min(255, int(r * factor * 0.94))),
            max(0, min(255, int(g * factor * 0.96))),
            max(0, min(255, int(b * min(1.05, factor * 1.08)))),
            a,
        )
    return (
        max(0, min(255, int(r * factor * 1.04))),
        max(0, min(255, int(g * factor * 1.02))),
        max(0, min(255, int(b * factor * 0.97))),
        a,
    )


def apply_outline(img: Image.Image, outline_col=OUTLINE) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        dst[x, y] = outline_col
                        break
    return out


def white_flash(img: Image.Image, mix: float = 0.8) -> Image.Image:
    out = img.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                px[x, y] = (
                    int(r + (255 - r) * mix),
                    int(g + (255 - g) * mix),
                    int(b + (255 - b) * mix),
                    a,
                )
    return out


def save_sheet(rel_path: str, frames: list[Image.Image], manifest: list, category: str, owner: str, anim: str, fps: int):
    full = ASSETS / rel_path
    full.parent.mkdir(parents=True, exist_ok=True)
    fw, fh = frames[0].size
    sheet = Image.new("RGBA", (fw * len(frames), fh), TRANSPARENT)
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * fw, 0))
    sheet.save(full)
    manifest.append({
        "path": f"assets/{rel_path.replace(os.sep, '/')}",
        "category": category,
        "owner": owner,
        "animation": anim,
        "cell_w": fw,
        "cell_h": fh,
        "frames": len(frames),
        "fps": fps,
        "status": "implemented",
    })


def draw_rect(draw, x0, y0, x1, y1, col):
    if x1 >= x0 and y1 >= y0:
        draw.rectangle([int(x0), int(y0), int(x1), int(y1)], fill=col)


def draw_chibi_frame(spec: dict, anim: str, fi: int, total: int) -> Image.Image:
    """Draw a single 32x32 frame of a distinct chibi pixel-art hero."""
    img = Image.new("RGBA", (32, 32), TRANSPARENT)
    d = ImageDraw.Draw(img)

    primary = hex_rgba(spec["primary"])
    secondary = hex_rgba(spec["secondary"])
    accent = hex_rgba(spec["accent"])
    skin = hex_rgba(spec["skin"])
    eye = hex_rgba(spec["eye"])
    metal = hex_rgba(spec.get("metal", "#CBD5E1"))
    prim_dk = shade(primary, 0.72)
    prim_lt = shade(primary, 1.22)
    sec_dk = shade(secondary, 0.72)
    acc_lt = shade(accent, 1.25)

    t = fi / max(1, total)
    phase = t * math.tau

    cx = 16
    base_y = 28
    bob_y = 0
    lean_x = 0
    leg_l = 0
    leg_r = 0
    arm_y = 0
    arm_x = 0

    if anim == "idle":
        bob_y = -1 if fi in (1, 2) else 0
    elif anim == "walk":
        bob_y = -2 if fi in (1, 4) else (-1 if fi in (2, 5) else 0)
        leg_l = int(round(math.sin(phase) * 2))
        leg_r = -leg_l
        arm_x = int(round(math.cos(phase) * 1))
    elif anim == "attack":
        lean_x = [0, 2, 3, 1][fi % 4]
        arm_x = [0, 3, 4, 1][fi % 4]
        bob_y = [0, -1, 0, 0][fi % 4]
    elif anim == "shoot":
        lean_x = [-2, -1, 0][fi % 3]
        arm_x = [-1, 0, 0][fi % 3]
    elif anim == "reload":
        bob_y = [0, 1, 1, 0][fi % 4]
        arm_y = [0, -2, -1, 0][fi % 4]
    elif anim == "skill":
        bob_y = [0, -2, -3, -3, -2, 0][fi % 6]
        arm_y = -3
    elif anim == "hurt":
        lean_x = -2 if fi == 0 else -1
        bob_y = -1 if fi == 0 else 0
    elif anim == "victory":
        bob_y = [0, -3, -4, -1][fi % 4]
        arm_y = -3 if fi in (1, 2) else -1
    elif anim == "death":
        # Progressive collapse to ground
        collapse = fi / max(1, total - 1)
        if fi >= 4:
            # Fallen horizontal silhouette
            alpha = 255 if fi == 4 else 140
            c1 = (primary[0], primary[1], primary[2], alpha)
            c2 = (secondary[0], secondary[1], secondary[2], alpha)
            c3 = (accent[0], accent[1], accent[2], alpha)
            draw_rect(d, 8, 22, 23, 27, c1)
            draw_rect(d, 10, 20, 17, 25, c2)
            draw_rect(d, 18, 23, 24, 26, c3)
            return apply_outline(img, (18, 16, 30, alpha))
        bob_y = int(collapse * 5)
        lean_x = -int(collapse * 3)

    ox = cx + lean_x
    oy = base_y + bob_y

    # Cape / Scarf behind body
    if spec.get("cape"):
        flutter = int(round(math.sin(phase + 1.0) * 1.5)) if anim in ("walk", "skill", "victory") else 0
        draw_rect(d, ox - 7 + flutter, oy - 13, ox - 2, oy - 3, sec_dk)
        draw_rect(d, ox - 6 + flutter, oy - 12, ox - 3, oy - 4, secondary)

    # Legs / Boots
    draw_rect(d, ox - 4 + leg_l, oy - 4, ox - 2 + leg_l, oy - 1, sec_dk)
    draw_rect(d, ox + 2 + leg_r, oy - 4, ox + 4 + leg_r, oy - 1, sec_dk)

    # Torso / Armor
    draw_rect(d, ox - 5, oy - 12, ox + 5, oy - 4, primary)
    draw_rect(d, ox - 5, oy - 12, ox - 3, oy - 4, prim_dk)
    draw_rect(d, ox + 2, oy - 12, ox + 4, oy - 5, prim_lt)
    # Belt / trim
    draw_rect(d, ox - 5, oy - 6, ox + 5, oy - 5, secondary)
    draw_rect(d, ox - 1, oy - 7, ox + 1, oy - 5, accent)

    # Shoulder pads / Arms
    draw_rect(d, ox - 6, oy - 11 + arm_y, ox - 4, oy - 7 + arm_y, secondary)
    draw_rect(d, ox + 4 + arm_x, oy - 11 + arm_y, ox + 6 + arm_x, oy - 7 + arm_y, secondary)

    # Head base
    head_top = oy - 20
    draw_rect(d, ox - 5, head_top, ox + 5, oy - 12, skin)
    draw_rect(d, ox - 5, head_top, ox - 4, oy - 12, shade(skin, 0.85))

    # Headgear by character archetype
    style = spec["head_style"]
    if style == "knight_helm":
        draw_rect(d, ox - 6, head_top - 1, ox + 6, oy - 13, metal)
        draw_rect(d, ox - 6, head_top - 1, ox - 4, oy - 13, shade(metal, 0.72))
        # Visor slit
        draw_rect(d, ox - 3, oy - 16, ox + 4, oy - 14, OUTLINE)
        draw_rect(d, ox - 1, oy - 15, ox + 3, oy - 15, eye)
        # Crimson plume + small horns
        draw_rect(d, ox - 2, head_top - 4, ox + 2, head_top - 1, accent)
        draw_rect(d, ox - 4, head_top - 3, ox - 2, head_top - 2, shade(accent, 0.8))
        draw_rect(d, ox - 7, head_top - 2, ox - 6, head_top, WHITE)
        draw_rect(d, ox + 6, head_top - 2, ox + 7, head_top, WHITE)
    elif style == "ranger_hood":
        draw_rect(d, ox - 6, head_top - 1, ox + 6, head_top + 2, primary)
        draw_rect(d, ox - 6, head_top, ox - 4, oy - 12, prim_dk)
        draw_rect(d, ox + 4, head_top, ox + 6, oy - 13, prim_lt)
        # Brass visor goggles
        draw_rect(d, ox - 3, oy - 17, ox + 4, oy - 15, accent)
        draw_rect(d, ox - 2, oy - 16, ox, oy - 16, eye)
        draw_rect(d, ox + 2, oy - 16, ox + 3, oy - 16, eye)
        # Feather on hood
        draw_rect(d, ox - 5, head_top - 4, ox - 3, head_top - 1, acc_lt)
        # Scarf
        draw_rect(d, ox - 5, oy - 13, ox + 5, oy - 11, accent)
    elif style == "wizard_hat":
        # Dark shadowy face with glowing cyan eyes
        draw_rect(d, ox - 4, oy - 17, ox + 4, oy - 13, (24, 20, 44, 255))
        draw_rect(d, ox - 2, oy - 16, ox - 1, oy - 15, eye)
        draw_rect(d, ox + 2, oy - 16, ox + 3, oy - 15, eye)
        # Wide brim & pointed starry hat
        draw_rect(d, ox - 8, head_top + 1, ox + 8, head_top + 2, primary)
        draw_rect(d, ox - 5, head_top - 1, ox + 5, head_top + 1, accent)  # gold band
        draw_rect(d, ox - 4, head_top - 4, ox + 4, head_top - 1, primary)
        draw_rect(d, ox - 3, head_top - 6, ox + 2, head_top - 4, prim_lt)
        draw_rect(d, ox - 2, head_top - 7, ox, head_top - 6, primary)
    elif style == "assassin_cowl":
        draw_rect(d, ox - 6, head_top - 1, ox + 6, oy - 12, primary)
        draw_rect(d, ox - 4, oy - 17, ox + 4, oy - 14, (14, 12, 24, 255))
        # Glowing violet eyes
        draw_rect(d, ox - 2, oy - 16, ox - 1, oy - 15, eye)
        draw_rect(d, ox + 2, oy - 16, ox + 3, oy - 15, eye)
        # Crimson ninja scarf with tail
        draw_rect(d, ox - 5, oy - 13, ox + 5, oy - 11, accent)
        tail = int(round(math.sin(phase) * 1.5))
        draw_rect(d, ox - 8, oy - 12 + tail, ox - 5, oy - 10 + tail, shade(accent, 0.85))
    elif style == "engineer_goggles":
        # Cap + big brass goggles + smile/face
        draw_rect(d, ox - 6, head_top - 2, ox + 6, head_top + 1, primary)
        draw_rect(d, ox - 4, head_top - 1, ox - 1, head_top + 2, accent)
        draw_rect(d, ox + 1, head_top - 1, ox + 4, head_top + 2, accent)
        draw_rect(d, ox - 3, head_top, ox - 2, head_top + 1, eye)
        draw_rect(d, ox + 2, head_top, ox + 3, head_top + 1, eye)
        # Eyes below
        draw_rect(d, ox - 2, oy - 15, ox - 1, oy - 14, OUTLINE)
        draw_rect(d, ox + 2, oy - 15, ox + 3, oy - 14, OUTLINE)
        # Mechanical backpack sticking out on left
        draw_rect(d, ox - 8, oy - 12, ox - 5, oy - 6, metal)
        draw_rect(d, ox - 7, oy - 11, ox - 6, oy - 10, eye)
    elif style == "paladin_circlet":
        # Golden hair + circlet + radiant visor/eyes
        draw_rect(d, ox - 6, head_top - 1, ox + 6, head_top + 2, accent)
        draw_rect(d, ox - 5, head_top - 2, ox + 5, head_top, WHITE)
        draw_rect(d, ox - 1, head_top - 3, ox + 1, head_top - 1, eye)  # gem
        draw_rect(d, ox - 2, oy - 16, ox - 1, oy - 15, OUTLINE)
        draw_rect(d, ox + 2, oy - 16, ox + 3, oy - 15, OUTLINE)
        # Radiant crest on chest
        draw_rect(d, ox - 2, oy - 10, ox + 2, oy - 8, acc_lt)

    img = apply_outline(img)

    # Extra animation VFX overlays (kept well inside 32x32 bounds)
    if anim == "skill":
        d2 = ImageDraw.Draw(img)
        glow_col = (eye[0], eye[1], eye[2], 220)
        r_ring = 9 + (fi % 3)
        d2.ellipse([ox - r_ring, oy - 14 - r_ring // 2, ox + r_ring, oy - 14 + r_ring // 2], outline=glow_col)
        for k in range(4):
            ang = phase + k * (math.pi / 2)
            px = int(ox + math.cos(ang) * 11)
            py = int(oy - 12 + math.sin(ang) * 7)
            if 1 <= px < 30 and 1 <= py < 30:
                draw_rect(d2, px, py, px + 1, py + 1, WHITE)
    elif anim == "hurt" and fi == 0:
        img = white_flash(img, 0.78)
    elif anim == "victory" and fi in (1, 2):
        d2 = ImageDraw.Draw(img)
        for sx, sy in ((ox - 9, 5), (ox + 9, 6), (ox, 2)):
            if 1 <= sx < 30 and 1 <= sy < 30:
                d2.point((sx, sy), fill=acc_lt)
                d2.point((sx + 1, sy), fill=WHITE)
    elif anim == "reload" and fi in (1, 2):
        d2 = ImageDraw.Draw(img)
        draw_rect(d2, ox + 5, oy - 14, ox + 7, oy - 12, acc_lt)

    return img


def generate_characters(manifest):
    heroes = [
        {"id": "vanguard", "primary": "#3B5998", "secondary": "#64748B", "accent": "#EF4444", "skin": "#F1C27D", "eye": "#38BDF8", "metal": "#CBD5E1", "head_style": "knight_helm", "cape": True},
        {"id": "deadeye", "primary": "#166534", "secondary": "#4D7C0F", "accent": "#F59E0B", "skin": "#F5CBA7", "eye": "#22D3EE", "metal": "#94A3B8", "head_style": "ranger_hood", "cape": True},
        {"id": "arcanist", "primary": "#3730A3", "secondary": "#1E1B4B", "accent": "#FBBF24", "skin": "#E2E8F0", "eye": "#22D3EE", "metal": "#A5B4FC", "head_style": "wizard_hat", "cape": True},
        {"id": "phantom", "primary": "#1F2937", "secondary": "#4C1D95", "accent": "#E11D48", "skin": "#CBD5E1", "eye": "#C084FC", "metal": "#6B7280", "head_style": "assassin_cowl", "cape": False},
        {"id": "artificer", "primary": "#9A3412", "secondary": "#78350F", "accent": "#FBBF24", "skin": "#F1C27D", "eye": "#38BDF8", "metal": "#94A3B8", "head_style": "engineer_goggles", "cape": False},
        {"id": "aegis", "primary": "#E2E8F0", "secondary": "#0284C7", "accent": "#F59E0B", "skin": "#FAD7A0", "eye": "#FEF08A", "metal": "#F8FAFC", "head_style": "paladin_circlet", "cape": True},
    ]
    anims = [
        ("idle", 4, 6),
        ("walk", 6, 10),
        ("attack", 4, 14),
        ("shoot", 3, 16),
        ("reload", 4, 8),
        ("skill", 6, 12),
        ("hurt", 2, 10),
        ("death", 6, 8),
        ("victory", 4, 8),
    ]
    for h in heroes:
        for anim, n, fps in anims:
            frames = [draw_chibi_frame(h, anim, i, n) for i in range(n)]
            save_sheet(f"characters/{h['id']}/{h['id']}_{anim}.png", frames, manifest, "character", h["id"], anim, fps)

    # Allied Pet: Aether Pup (16x16)
    for anim, n, fps in (("idle", 4, 6), ("walk", 4, 10), ("attack", 3, 12)):
        frames = []
        for i in range(n):
            im = Image.new("RGBA", (16, 16), TRANSPARENT)
            d = ImageDraw.Draw(im)
            by = 13 + (-1 if (anim == "walk" and i in (1, 3)) or (anim == "idle" and i == 2) else 0)
            lx = 1 if anim == "attack" and i == 1 else 0
            # Body
            draw_rect(d, 4 + lx, by - 5, 11 + lx, by - 1, hex_rgba("#38BDF8"))
            draw_rect(d, 5 + lx, by - 4, 10 + lx, by - 2, hex_rgba("#7DD3FC"))
            # Head & crystal ears
            draw_rect(d, 8 + lx, by - 8, 13 + lx, by - 4, hex_rgba("#E0F2FE"))
            draw_rect(d, 9 + lx, by - 10, 10 + lx, by - 8, hex_rgba("#22D3EE"))
            draw_rect(d, 11 + lx, by - 10, 12 + lx, by - 8, hex_rgba("#22D3EE"))
            draw_rect(d, 11 + lx, by - 6, 12 + lx, by - 6, OUTLINE)
            # Tail & legs
            tail_y = -1 if i % 2 == 0 else 0
            draw_rect(d, 2 + lx, by - 6 + tail_y, 3 + lx, by - 4 + tail_y, hex_rgba("#22D3EE"))
            draw_rect(d, 5 + lx, by - 1, 6 + lx, by, hex_rgba("#0284C7"))
            draw_rect(d, 9 + lx, by - 1, 10 + lx, by, hex_rgba("#0284C7"))
            frames.append(apply_outline(im))
        save_sheet(f"characters/pet/aether_pup_{anim}.png", frames, manifest, "pet", "aether_pup", anim, fps)


def draw_enemy_frame(spec: dict, anim: str, fi: int, total: int) -> Image.Image:
    sz = spec.get("size", 32)
    img = Image.new("RGBA", (sz, sz), TRANSPARENT)
    d = ImageDraw.Draw(img)

    c1 = hex_rgba(spec["c1"])
    c2 = hex_rgba(spec["c2"])
    eye = hex_rgba(spec["eye"])
    c1_dk = shade(c1, 0.72)
    c1_lt = shade(c1, 1.2)

    cx = sz // 2
    by = sz - 4
    phase = (fi / max(1, total)) * math.tau
    bob = -1 if anim in ("idle", "walk") and fi % 2 == 1 else 0
    if anim == "walk":
        bob = -2 if fi in (1, 4) else 0
    lean = 2 if anim == "attack" and fi in (1, 2) else (-2 if anim == "hurt" and fi == 0 else 0)
    ox = cx + lean
    oy = by + bob

    if anim == "death":
        if fi >= total - 2:
            a = 200 if fi == total - 2 else 90
            draw_rect(d, cx - 7, by - 5, cx + 7, by - 1, (c1[0], c1[1], c1[2], a))
            draw_rect(d, cx - 4, by - 7, cx + 4, by - 3, (c2[0], c2[1], c2[2], a))
            return apply_outline(img, (18, 16, 30, a))
        oy += fi * 2

    kind = spec["kind"]
    if kind == "skeleton":
        draw_rect(d, ox - 3, oy - 4, ox - 1, oy - 1, c1_dk)
        draw_rect(d, ox + 1, oy - 4, ox + 3, oy - 1, c1_dk)
        draw_rect(d, ox - 4, oy - 11, ox + 4, oy - 4, c2)
        draw_rect(d, ox - 2, oy - 10, ox + 2, oy - 6, c1)  # ribs
        draw_rect(d, ox - 5, oy - 19, ox + 5, oy - 11, c1)  # skull
        draw_rect(d, ox - 3, oy - 16, ox - 1, oy - 14, eye)
        draw_rect(d, ox + 1, oy - 16, ox + 3, oy - 14, eye)
        if spec["id"] == "bone_archer":
            draw_rect(d, ox - 6, oy - 20, ox + 6, oy - 17, c2)  # hood
            draw_rect(d, ox + 5, oy - 14, ox + 7, oy - 6, hex_rgba("#A16207"))  # bow
        else:
            draw_rect(d, ox + 5, oy - 12, ox + 8, oy - 8, hex_rgba("#94A3B8"))  # dagger
    elif kind == "cultist":
        draw_rect(d, ox - 6, oy - 12, ox + 6, oy - 1, c1)
        draw_rect(d, ox - 5, oy - 12, ox - 3, oy - 1, c1_dk)
        draw_rect(d, ox - 2, oy - 12, ox + 2, oy - 1, c2)
        draw_rect(d, ox - 5, oy - 20, ox + 5, oy - 12, c1)
        draw_rect(d, ox - 3, oy - 18, ox + 3, oy - 13, OUTLINE)
        draw_rect(d, ox - 2, oy - 16, ox - 1, oy - 15, eye)
        draw_rect(d, ox + 1, oy - 16, ox + 2, oy - 15, eye)
        if anim in ("attack", "special"):
            d.ellipse([ox + 5, oy - 14, ox + 10, oy - 9], fill=eye)
    elif kind == "slime":
        sq = 2 if fi % 2 == 1 else 0
        draw_rect(d, ox - 7 - sq, oy - 10 + sq, ox + 7 + sq, oy - 1, c1)
        draw_rect(d, ox - 5 - sq, oy - 13 + sq, ox + 5 + sq, oy - 9 + sq, c1_lt)
        draw_rect(d, ox - 3, oy - 8 + sq, ox - 1, oy - 6 + sq, eye)
        draw_rect(d, ox + 1, oy - 8 + sq, ox + 3, oy - 6 + sq, eye)
        # Volatile glowing core
        draw_rect(d, ox - 2, oy - 5 + sq, ox + 2, oy - 3 + sq, c2)
    elif kind == "corsair":
        draw_rect(d, ox - 4, oy - 4, ox - 2, oy - 1, c2)
        draw_rect(d, ox + 2, oy - 4, ox + 4, oy - 1, c2)
        draw_rect(d, ox - 6, oy - 13, ox + 6, oy - 4, c1)
        draw_rect(d, ox - 5, oy - 20, ox + 5, oy - 13, hex_rgba("#CBD5E1"))
        draw_rect(d, ox - 7, oy - 22, ox + 7, oy - 19, c2)  # pirate hat
        draw_rect(d, ox - 3, oy - 17, ox - 1, oy - 16, eye)
        draw_rect(d, ox + 1, oy - 17, ox + 3, oy - 16, eye)
        if spec["id"] == "deck_bomber":
            d.ellipse([ox + 4, oy - 15, ox + 10, oy - 9], fill=OUTLINE)
            draw_rect(d, ox + 7, oy - 17, ox + 8, oy - 15, eye)
        else:
            draw_rect(d, ox + 6, oy - 14, ox + 8, oy - 5, hex_rgba("#38BDF8"))  # shield edge
    elif kind == "turret":
        # Tripod base + rotating cannon head
        draw_rect(d, ox - 7, oy - 4, ox - 3, oy - 1, c2)
        draw_rect(d, ox + 3, oy - 4, ox + 7, oy - 1, c2)
        draw_rect(d, ox - 2, oy - 9, ox + 2, oy - 2, c2)
        draw_rect(d, ox - 6, oy - 17, ox + 6, oy - 9, c1)
        draw_rect(d, ox + 4, oy - 15, ox + 10, oy - 11, c1_dk)
        draw_rect(d, ox - 2, oy - 15, ox + 2, oy - 12, eye)
    elif kind == "floating_drone":
        fy = int(round(math.sin(phase) * 2))
        oy_f = oy - 5 + fy
        draw_rect(d, ox - 6, oy_f - 12, ox + 6, oy_f - 2, c1)
        draw_rect(d, ox - 8, oy_f - 9, ox - 6, oy_f - 5, c2)
        draw_rect(d, ox + 6, oy_f - 9, ox + 8, oy_f - 5, c2)
        draw_rect(d, ox - 3, oy_f - 9, ox + 3, oy_f - 5, OUTLINE)
        draw_rect(d, ox - 1, oy_f - 8, ox + 1, oy_f - 6, eye)
    elif kind == "colossus":
        # 48x48 heavy armored juggernaut
        draw_rect(d, ox - 10, oy - 8, ox - 4, oy - 1, c2)
        draw_rect(d, ox + 4, oy - 8, ox + 10, oy - 1, c2)
        draw_rect(d, ox - 14, oy - 26, ox + 14, oy - 8, c1)
        draw_rect(d, ox - 14, oy - 26, ox - 9, oy - 8, c1_dk)
        draw_rect(d, ox + 8, oy - 26, ox + 13, oy - 10, c1_lt)
        # Pauldrons & horns
        draw_rect(d, ox - 17, oy - 27, ox - 11, oy - 17, c2)
        draw_rect(d, ox + 11, oy - 27, ox + 17, oy - 17, c2)
        draw_rect(d, ox - 8, oy - 36, ox + 8, oy - 25, c1)
        draw_rect(d, ox - 11, oy - 39, ox - 8, oy - 33, WHITE)
        draw_rect(d, ox + 8, oy - 39, ox + 11, oy - 33, WHITE)
        draw_rect(d, ox - 5, oy - 32, ox + 5, oy - 29, OUTLINE)
        draw_rect(d, ox - 3, oy - 31, ox + 3, oy - 30, eye)
        # Reactor chest core
        draw_rect(d, ox - 4, oy - 20, ox + 4, oy - 14, eye)

    img = apply_outline(img)
    if anim == "hurt" and fi == 0:
        img = white_flash(img, 0.8)
    elif anim == "special":
        d2 = ImageDraw.Draw(img)
        d2.ellipse([ox - 10, oy - 20, ox + 10, oy], outline=(eye[0], eye[1], eye[2], 210))
    return img


def generate_enemies(manifest):
    enemies = [
        {"id": "skeleton_acolyte", "biome": "crypt", "kind": "skeleton", "c1": "#E2E8F0", "c2": "#4C1D95", "eye": "#EF4444"},
        {"id": "bone_archer", "biome": "crypt", "kind": "skeleton", "c1": "#CBD5E1", "c2": "#312E81", "eye": "#F97316"},
        {"id": "aether_cultist", "biome": "crypt", "kind": "cultist", "c1": "#581C87", "c2": "#A855F7", "eye": "#FF2A4B"},
        {"id": "volatile_slime", "biome": "crypt", "kind": "slime", "c1": "#84CC16", "c2": "#F97316", "eye": "#FEF08A"},
        {"id": "mech_corsair", "biome": "bay", "kind": "corsair", "c1": "#1E3A5F", "c2": "#7C2D12", "eye": "#F43F5E"},
        {"id": "deck_bomber", "biome": "bay", "kind": "corsair", "c1": "#334155", "c2": "#991B1B", "eye": "#FACC15"},
        {"id": "watch_turret", "biome": "bay", "kind": "turret", "c1": "#B45309", "c2": "#475569", "eye": "#FF2A4B"},
        {"id": "volt_siren", "biome": "bay", "kind": "floating_drone", "c1": "#0E7490", "c2": "#38BDF8", "eye": "#FEF08A"},
        {"id": "laser_sentinel", "biome": "citadel", "kind": "floating_drone", "c1": "#334155", "c2": "#64748B", "eye": "#FF1E42"},
        {"id": "core_summoner", "biome": "citadel", "kind": "cultist", "c1": "#1E293B", "c2": "#06B6D4", "eye": "#FF2A4B"},
        {"id": "iron_colossus", "biome": "citadel", "kind": "colossus", "c1": "#475569", "c2": "#991B1B", "eye": "#FF2A4B", "size": 48},
    ]
    anims = [("idle", 4, 6), ("walk", 6, 9), ("attack", 4, 12), ("hurt", 2, 10), ("death", 5, 10), ("special", 4, 10)]
    for e in enemies:
        for anim, n, fps in anims:
            frames = [draw_enemy_frame(e, anim, i, n) for i in range(n)]
            save_sheet(f"enemies/{e['biome']}/{e['id']}/{e['id']}_{anim}.png", frames, manifest, "enemy", e["id"], anim, fps)


def draw_boss_frame(boss_id: str, anim: str, fi: int, total: int) -> Image.Image:
    sz = 96 if boss_id == "archon_core" else 64
    img = Image.new("RGBA", (sz, sz), TRANSPARENT)
    d = ImageDraw.Draw(img)
    cx, cy = sz // 2, sz // 2 + 4
    phase = (fi / max(1, total)) * math.tau
    fy = int(round(math.sin(phase) * 3))
    shake = (-2 if fi % 2 == 0 else 2) if anim in ("telegraph", "phase_shift") else 0

    if anim == "death":
        a = max(30, 255 - fi * 30)
        r = max(4, (sz // 3) - fi * 3)
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(255, 80, 100, a))
        for k in range(6):
            ang = k * math.tau / 6 + fi * 0.4
            px = int(cx + math.cos(ang) * (r + fi * 4))
            py = int(cy + math.sin(ang) * (r + fi * 4))
            draw_rect(d, px - 2, py - 2, px + 2, py + 2, (255, 220, 120, a))
        return img

    ox, oy = cx + shake, cy + fy

    if boss_id == "crowned_specter":
        # Massive white-lavender floating phantom king with golden crown
        body = hex_rgba("#E9D5FF") if anim != "phase_shift" else hex_rgba("#C084FC")
        body_dk = shade(body, 0.78)
        crown = hex_rgba("#FBBF24")
        eye = hex_rgba("#FF1E42") if anim in ("attack", "phase_shift", "telegraph") else hex_rgba("#7C3AED")
        d.ellipse([ox - 17, oy - 22, ox + 17, oy + 12], fill=body)
        draw_rect(d, ox - 17, oy - 4, ox + 17, oy + 16, body)
        draw_rect(d, ox - 17, oy - 4, ox - 10, oy + 16, body_dk)
        # Tattered hem
        for k in range(-14, 15, 7):
            wave = int(round(math.sin(phase + k) * 2))
            draw_rect(d, ox + k, oy + 14, ox + k + 4, oy + 20 + wave, body_dk)
        # Crown
        draw_rect(d, ox - 10, oy - 26, ox + 10, oy - 20, crown)
        for px in (-9, -1, 7):
            draw_rect(d, ox + px, oy - 31, ox + px + 3, oy - 25, shade(crown, 1.15))
        draw_rect(d, ox - 2, oy - 24, ox + 2, oy - 21, hex_rgba("#FF2A4B"))
        # Eyes & mouth
        draw_rect(d, ox - 8, oy - 12, ox - 3, oy - 7, OUTLINE)
        draw_rect(d, ox + 3, oy - 12, ox + 8, oy - 7, OUTLINE)
        draw_rect(d, ox - 6, oy - 11, ox - 4, oy - 8, eye)
        draw_rect(d, ox + 4, oy - 11, ox + 6, oy - 8, eye)
        if anim in ("attack", "telegraph"):
            draw_rect(d, ox - 5, oy - 2, ox + 5, oy + 5, OUTLINE)
            draw_rect(d, ox - 3, oy, ox + 3, oy + 3, eye)
        img = apply_outline(img)
    elif boss_id == "iron_corsair":
        # Heavy armored mech pirate captain with shoulder cannon & energy shield
        hull = hex_rgba("#334155")
        trim = hex_rgba("#B45309")
        red = hex_rgba("#DC2626")
        glow = hex_rgba("#38BDF8") if anim != "phase_shift" else hex_rgba("#FF2A4B")
        # Legs / Armored Hull
        draw_rect(d, ox - 14, oy + 12, ox - 5, oy + 22, shade(hull, 0.7))
        draw_rect(d, ox + 5, oy + 12, ox + 14, oy + 22, shade(hull, 0.7))
        draw_rect(d, ox - 19, oy - 12, ox + 19, oy + 14, hull)
        draw_rect(d, ox - 19, oy - 12, ox - 12, oy + 14, shade(hull, 0.72))
        draw_rect(d, ox - 14, oy + 4, ox + 14, oy + 9, trim)
        # Shoulder Cannon
        draw_rect(d, ox + 14, oy - 18, ox + 25, oy - 6, shade(hull, 0.6))
        draw_rect(d, ox + 22, oy - 16, ox + 26, oy - 8, glow)
        # Head & Captain Tricorn Hat
        draw_rect(d, ox - 10, oy - 22, ox + 10, oy - 11, hex_rgba("#CBD5E1"))
        draw_rect(d, ox - 16, oy - 29, ox + 16, oy - 21, red)
        draw_rect(d, ox - 10, oy - 32, ox + 10, oy - 28, shade(red, 0.75))
        draw_rect(d, ox - 3, oy - 27, ox + 3, oy - 23, WHITE)  # skull emblem
        # Visor & Reactor Core
        draw_rect(d, ox - 6, oy - 18, ox + 6, oy - 15, OUTLINE)
        draw_rect(d, ox - 4, oy - 17, ox + 4, oy - 16, glow)
        d.ellipse([ox - 6, oy - 6, ox + 6, oy + 4], fill=glow)
        img = apply_outline(img)
    else:
        # Archon Core (96x96) — Rotating arcane reactor with orbiting prisms
        steel = hex_rgba("#1E293B")
        gold = hex_rgba("#F59E0B")
        core = hex_rgba("#FF2A4B") if anim in ("attack", "phase_shift", "telegraph") else hex_rgba("#22D3EE")
        # Outer rotating ring segments
        for k in range(8):
            ang = phase + k * (math.tau / 8)
            rx = int(ox + math.cos(ang) * 32)
            ry = int(oy + math.sin(ang) * 32)
            draw_rect(d, rx - 5, ry - 5, rx + 5, ry + 5, steel)
            draw_rect(d, rx - 3, ry - 3, rx + 3, ry + 3, gold if k % 2 == 0 else core)
        # Inner chassis octagon
        d.ellipse([ox - 22, oy - 22, ox + 22, oy + 22], fill=steel, outline=gold, width=2)
        d.ellipse([ox - 14, oy - 14, ox + 14, oy + 14], fill=shade(core, 0.6))
        d.ellipse([ox - 9, oy - 9, ox + 9, oy + 9], fill=core)
        d.ellipse([ox - 4, oy - 4, ox + 4, oy + 4], fill=WHITE)
        img = apply_outline(img)

    if anim == "telegraph":
        d2 = ImageDraw.Draw(img)
        d2.ellipse([ox - sz // 2 + 4, oy - sz // 2 + 4, ox + sz // 2 - 4, oy + sz // 2 - 4], outline=(255, 42, 75, 220), width=2)
    elif anim == "phase_shift" and fi % 2 == 0:
        img = white_flash(img, 0.55)
    return img


def generate_bosses(manifest):
    anims = [("idle", 4, 6), ("move", 4, 8), ("telegraph", 4, 10), ("attack", 6, 12), ("recover", 3, 6), ("phase_shift", 6, 10), ("death", 8, 8)]
    for b in ("crowned_specter", "iron_corsair", "archon_core"):
        for anim, n, fps in anims:
            frames = [draw_boss_frame(b, anim, i, n) for i in range(n)]
            save_sheet(f"bosses/{b}/{b}_{anim}.png", frames, manifest, "boss", b, anim, fps)


def draw_weapon_frame(wspec: dict, fi: int) -> Image.Image:
    is_tall = wspec["cat"] in ("melee", "magic")
    fw, fh = (32, 32) if is_tall else (32, 16)
    img = Image.new("RGBA", (fw, fh), TRANSPARENT)
    d = ImageDraw.Draw(img)

    c1 = hex_rgba(wspec["c1"])
    c2 = hex_rgba(wspec["c2"])
    glow = hex_rgba(wspec["glow"])
    c1_dk = shade(c1, 0.7)
    recoil = -2 if fi == 1 else (-1 if fi == 2 else 0)
    tilt = 1 if fi == 3 else 0

    cat = wspec["cat"]
    if cat == "pistols":
        draw_rect(d, 10 + recoil, 6 + tilt, 21 + recoil, 10 + tilt, c1)
        draw_rect(d, 10 + recoil, 10 + tilt, 13 + recoil, 14 + tilt, c2)
        draw_rect(d, 17 + recoil, 7 + tilt, 22 + recoil, 9 + tilt, glow)
    elif cat == "rifles":
        draw_rect(d, 5 + recoil, 6 + tilt, 11 + recoil, 10 + tilt, c2)
        draw_rect(d, 10 + recoil, 5 + tilt, 26 + recoil, 9 + tilt, c1)
        draw_rect(d, 15 + recoil, 9 + tilt, 18 + recoil, 13 + tilt, c1_dk)
        draw_rect(d, 22 + recoil, 6 + tilt, 27 + recoil, 7 + tilt, glow)
    elif cat == "machineguns":
        draw_rect(d, 4 + recoil, 5 + tilt, 26 + recoil, 11 + tilt, c1)
        draw_rect(d, 13 + recoil, 11 + tilt, 19 + recoil, 14 + tilt, c2)
        for by in (6, 8, 10):
            draw_rect(d, 18 + recoil, by + tilt, 28 + recoil, by + tilt, glow if fi == 1 else c1_dk)
    elif cat == "shotguns":
        draw_rect(d, 4 + recoil, 7 + tilt, 11 + recoil, 11 + tilt, c2)
        draw_rect(d, 10 + recoil, 5 + tilt, 26 + recoil, 10 + tilt, c1)
        draw_rect(d, 14 + recoil, 9 + tilt, 21 + recoil, 11 + tilt, glow)
    elif cat == "snipers":
        draw_rect(d, 3 + recoil, 7 + tilt, 10 + recoil, 11 + tilt, c2)
        draw_rect(d, 9 + recoil, 6 + tilt, 29 + recoil, 9 + tilt, c1)
        draw_rect(d, 13 + recoil, 3 + tilt, 20 + recoil, 5 + tilt, glow)  # scope
        draw_rect(d, 25 + recoil, 6 + tilt, 30 + recoil, 8 + tilt, glow)
    elif cat == "energy":
        draw_rect(d, 6 + recoil, 5 + tilt, 24 + recoil, 11 + tilt, c1)
        draw_rect(d, 11 + recoil, 6 + tilt, 20 + recoil, 10 + tilt, glow)
        draw_rect(d, 23 + recoil, 4 + tilt, 28 + recoil, 6 + tilt, c2)
        draw_rect(d, 23 + recoil, 10 + tilt, 28 + recoil, 12 + tilt, c2)
    elif cat == "explosives":
        draw_rect(d, 4 + recoil, 4 + tilt, 25 + recoil, 12 + tilt, c1)
        draw_rect(d, 23 + recoil, 3 + tilt, 28 + recoil, 13 + tilt, c2)
        draw_rect(d, 11 + recoil, 6 + tilt, 19 + recoil, 10 + tilt, glow)
    elif cat == "special":
        # Crossbow / Kunai fan
        draw_rect(d, 7 + recoil, 7 + tilt, 25 + recoil, 9 + tilt, c1)
        draw_rect(d, 18 + recoil, 2 + tilt, 21 + recoil, 14 + tilt, c2)
        draw_rect(d, 21 + recoil, 6 + tilt, 27 + recoil, 10 + tilt, glow)
    elif cat == "magic":
        # Staff / Grimoire in 32x32
        cy = 16
        draw_rect(d, 6 + recoil, cy - 1, 22 + recoil, cy + 1, c2)
        d.ellipse([20 + recoil, cy - 5, 29 + recoil, cy + 4], fill=c1)
        d.ellipse([22 + recoil, cy - 3, 27 + recoil, cy + 2], fill=glow)
    elif cat == "melee":
        cy = 16
        sw = -3 if fi == 1 else (3 if fi == 2 else 0)
        draw_rect(d, 6, cy - 2 + sw, 11, cy + 2 + sw, c2)  # hilt
        draw_rect(d, 11, cy - 5 + sw, 13, cy + 5 + sw, glow)  # guard
        if "hammer" in wspec["id"]:
            draw_rect(d, 13, cy - 2 + sw, 21, cy + 2 + sw, c2)
            draw_rect(d, 20, cy - 8 + sw, 29, cy + 8 + sw, c1)
            draw_rect(d, 22, cy - 6 + sw, 27, cy + 6 + sw, glow)
        else:
            draw_rect(d, 13, cy - 2 + sw, 28, cy + 2 + sw, c1)
            draw_rect(d, 14, cy - 1 + sw, 29, cy + sw, glow)

    img = apply_outline(img)
    if fi == 1 and cat not in ("melee",):
        d2 = ImageDraw.Draw(img)
        my = fh // 2
        d2.ellipse([fw - 6, my - 3, fw - 1, my + 3], fill=WHITE)
    return img


def generate_weapons(manifest):
    weapons = [
        ("aether_pistol", "pistols", "#64748B", "#334155", "#38BDF8"),
        ("crimson_revolver", "pistols", "#991B1B", "#78350F", "#FBBF24"),
        ("twin_sync_pistols", "pistols", "#475569", "#1E293B", "#22D3EE"),
        ("assault_carbine", "rifles", "#475569", "#3F3F46", "#F59E0B"),
        ("triple_pulse_rifle", "rifles", "#1D4ED8", "#1E293B", "#38BDF8"),
        ("tempest_smg", "machineguns", "#334155", "#1F2937", "#4ADE80"),
        ("vulcan_minigun", "machineguns", "#52525B", "#7C2D12", "#F97316"),
        ("double_shotgun", "shotguns", "#52525B", "#92400E", "#F59E0B"),
        ("cryo_shotgun", "shotguns", "#0369A1", "#1E3A5F", "#7DD3FC"),
        ("aurora_sniper", "snipers", "#334155", "#0F172A", "#38BDF8"),
        ("cobalt_railgun", "snipers", "#1E3A8A", "#0F172A", "#22D3EE"),
        ("plasma_blaster", "energy", "#4C1D95", "#1E1B4B", "#C084FC"),
        ("prismatic_beam", "energy", "#0F766E", "#134E4A", "#5EEAD4"),
        ("photon_cannon", "energy", "#B45309", "#451A03", "#FEF08A"),
        ("starlight_staff", "magic", "#3730A3", "#78350F", "#22D3EE"),
        ("flame_grimoire", "magic", "#991B1B", "#450A0A", "#FB923C"),
        ("storm_scepter", "magic", "#1D4ED8", "#334155", "#FDE047"),
        ("demolisher_gl", "explosives", "#3F6212", "#365314", "#F97316"),
        ("core_rocket", "explosives", "#7F1D1D", "#334155", "#FBBF24"),
        ("iron_saber", "melee", "#CBD5E1", "#78350F", "#F8FAFC"),
        ("wind_katana", "melee", "#67E8F9", "#1E293B", "#A7F3D0"),
        ("seismic_hammer", "melee", "#64748B", "#78350F", "#F59E0B"),
        ("shadow_kunai", "special", "#312E81", "#1E1B4B", "#C084FC"),
        ("crystal_crossbow", "special", "#0284C7", "#475569", "#67E8F9"),
    ]
    for wid, cat, c1, c2, glow in weapons:
        frames = [draw_weapon_frame({"id": wid, "cat": cat, "c1": c1, "c2": c2, "glow": glow}, i) for i in range(4)]
        save_sheet(f"weapons/{cat}/{wid}.png", frames, manifest, "weapon", wid, "sheet_4f", 16)


def generate_projectiles_and_effects(manifest):
    # Projectiles (16x16, 2 frames)
    projs = [
        ("bullet_gold", "#FBBF24", "#FEF9C3", "oval"),
        ("bullet_heavy", "#FB923C", "#FEF08A", "oval"),
        ("pellet_ice", "#38BDF8", "#E0F2FE", "diamond"),
        ("sniper_beam", "#22D3EE", "#FFFFFF", "needle"),
        ("plasma_orb", "#C084FC", "#F3E8FF", "orb"),
        ("star_orb", "#2DD4BF", "#CCFBF1", "star"),
        ("fireball", "#F97316", "#FEF08A", "orb"),
        ("lightning_bolt", "#FDE047", "#FFFFFF", "needle"),
        ("grenade", "#4ADE80", "#F97316", "bomb"),
        ("rocket", "#EF4444", "#FBBF24", "needle"),
        ("kunai", "#A855F7", "#E9D5FF", "needle"),
        ("crystal_bolt", "#38BDF8", "#FFFFFF", "needle"),
        ("enemy_orb_red", "#FF1E42", "#FFFFFF", "orb"),
        ("enemy_needle_red", "#FF2A4B", "#FFFFFF", "needle"),
        ("enemy_bomb", "#1E293B", "#FF2A4B", "bomb"),
    ]
    for pid, c1, c2, shape in projs:
        frames = []
        col1, col2 = hex_rgba(c1), hex_rgba(c2)
        for fi in range(2):
            im = Image.new("RGBA", (16, 16), TRANSPARENT)
            d = ImageDraw.Draw(im)
            pulse = 1 if fi == 1 else 0
            if shape == "oval":
                d.ellipse([3, 5, 13, 11], fill=col1)
                d.ellipse([6, 6, 11, 10], fill=col2)
            elif shape == "orb":
                d.ellipse([3 - pulse, 3 - pulse, 13 + pulse, 13 + pulse], fill=col1)
                d.ellipse([5, 5, 11, 11], fill=col2)
            elif shape == "needle":
                draw_rect(d, 2, 6, 14, 10, col1)
                draw_rect(d, 5, 7, 13, 9, col2)
            elif shape == "diamond":
                d.polygon([(8, 3), (13, 8), (8, 13), (3, 8)], fill=col1)
                d.polygon([(8, 5), (11, 8), (8, 11), (5, 8)], fill=col2)
            elif shape == "star":
                d.polygon([(8, 2), (10, 6), (14, 8), (10, 10), (8, 14), (6, 10), (2, 8), (6, 6)], fill=col1)
                d.ellipse([6, 6, 10, 10], fill=col2)
            elif shape == "bomb":
                d.ellipse([3, 4, 13, 14], fill=col1)
                draw_rect(d, 7, 2, 9, 4, col2 if fi == 0 else WHITE)
                d.ellipse([5, 6, 8, 9], fill=shade(col1, 1.4))
            frames.append(apply_outline(im))
        save_sheet(f"projectiles/{pid}.png", frames, manifest, "projectile", pid, "loop", 12)

    # VFX Animations
    # 1. Explosion (64x64, 7f)
    frames = []
    for i in range(7):
        im = Image.new("RGBA", (64, 64), TRANSPARENT)
        d = ImageDraw.Draw(im)
        r = int(8 + i * 4.2) if i < 5 else int(26 - (i - 4) * 3)
        a = 255 if i < 5 else (180 if i == 5 else 90)
        d.ellipse([32 - r, 32 - r, 32 + r, 32 + r], fill=(249, 115, 22, a))
        if i < 5:
            r2 = max(2, int(r * 0.65))
            d.ellipse([32 - r2, 32 - r2, 32 + r2, 32 + r2], fill=(254, 240, 138, a))
        if i >= 4:
            for k in range(6):
                ang = k * math.tau / 6 + i * 0.3
                sx = int(32 + math.cos(ang) * (r * 0.7))
                sy = int(32 + math.sin(ang) * (r * 0.7))
                d.ellipse([sx - 6, sy - 6, sx + 6, sy + 6], fill=(100, 116, 139, a))
        frames.append(im)
    save_sheet("effects/explosion.png", frames, manifest, "vfx", "explosion", "play", 16)

    # 2. Melee Slash (48x48, 4f)
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (48, 48), TRANSPARENT)
        d = ImageDraw.Draw(im)
        a = [240, 255, 190, 90][i]
        d.arc([6, 6, 42, 42], start=-70 + i * 10, end=70 + i * 10, fill=(255, 255, 255, a), width=6 - i)
        d.arc([9, 9, 39, 39], start=-65 + i * 10, end=65 + i * 10, fill=(103, 232, 249, a), width=4)
        frames.append(im)
    save_sheet("effects/melee_slash.png", frames, manifest, "vfx", "melee_slash", "play", 20)

    # 3. Radial rings (ice_nova, heal_pulse, shield_dome — 64x64)
    for name, col, nf in (
        ("ice_nova", (56, 189, 248), 6),
        ("heal_pulse", (74, 222, 128), 6),
        ("shield_dome", (56, 189, 248), 4),
    ):
        frames = []
        for i in range(nf):
            im = Image.new("RGBA", (64, 64), TRANSPARENT)
            d = ImageDraw.Draw(im)
            if name == "shield_dome":
                r = 28 + (i % 2)
                d.ellipse([32 - r, 32 - r, 32 + r, 32 + r], fill=(col[0], col[1], col[2], 55), outline=(col[0], col[1], col[2], 220), width=2)
                d.ellipse([32 - r + 4, 32 - r + 4, 32 + r - 4, 32 + r - 4], outline=(255, 255, 255, 140), width=1)
            else:
                r = 8 + i * 4
                a = max(40, 255 - i * 35)
                d.ellipse([32 - r, 32 - r, 32 + r, 32 + r], fill=(col[0], col[1], col[2], a // 3), outline=(col[0], col[1], col[2], a), width=3)
            frames.append(im)
        save_sheet(f"effects/{name}.png", frames, manifest, "vfx", name, "play", 12)

    # 4. 32x32 VFX (smoke, fire_pool, lightning_arc, magic_cast, teleport_fx, death_poof)
    for name, col, nf in (
        ("smoke", (148, 163, 184), 5),
        ("fire_pool", (249, 115, 22), 4),
        ("lightning_arc", (253, 224, 71), 4),
        ("magic_cast", (192, 132, 252), 5),
        ("teleport_fx", (168, 85, 247), 5),
        ("death_poof", (226, 232, 240), 5),
    ):
        frames = []
        for i in range(nf):
            im = Image.new("RGBA", (32, 32), TRANSPARENT)
            d = ImageDraw.Draw(im)
            a = max(50, 255 - i * 38)
            r = 5 + i * 2
            if name == "lightning_arc":
                pts = [(4, 16), (11, 10 + (i % 2) * 12), (20, 22 - (i % 2) * 12), (28, 16)]
                d.line(pts, fill=(col[0], col[1], col[2], 255), width=2)
                d.line(pts, fill=WHITE, width=1)
            elif name == "fire_pool":
                d.ellipse([4, 12, 28, 26], fill=(col[0], col[1], col[2], 180))
                d.ellipse([8, 14 - (i % 2) * 3, 24, 24], fill=(254, 240, 138, 220))
            else:
                d.ellipse([16 - r, 16 - r, 16 + r, 16 + r], fill=(col[0], col[1], col[2], a // 2), outline=(col[0], col[1], col[2], a), width=2)
            frames.append(im)
        save_sheet(f"effects/{name}.png", frames, manifest, "vfx", name, "play", 14)

    # 5. Muzzle Flash (16x16, 3f)
    frames = []
    for i in range(3):
        im = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(im)
        r = [6, 4, 2][i]
        d.ellipse([8 - r, 8 - r, 8 + r, 8 + r], fill=(251, 191, 36, 240))
        d.ellipse([8 - r // 2, 8 - r // 2, 8 + r // 2, 8 + r // 2], fill=WHITE)
        frames.append(im)
    save_sheet("effects/muzzle_flash.png", frames, manifest, "vfx", "muzzle_flash", "play", 24)

    # 6. Portal Loop (48x48, 6f) — glowing blue swirling portal like video 01:21
    frames = []
    for i in range(6):
        im = Image.new("RGBA", (48, 48), TRANSPARENT)
        d = ImageDraw.Draw(im)
        d.ellipse([4, 4, 44, 44], fill=(14, 165, 233, 180), outline=(125, 211, 252, 255), width=2)
        d.ellipse([10, 10, 38, 38], fill=(56, 189, 248, 220))
        d.ellipse([16, 16, 32, 32], fill=(224, 242, 254, 245))
        for k in range(4):
            ang = (i / 6.0) * math.tau + k * (math.pi / 2)
            px = int(24 + math.cos(ang) * 14)
            py = int(24 + math.sin(ang) * 14)
            draw_rect(d, px - 1, py - 1, px + 1, py + 1, WHITE)
        frames.append(im)
    save_sheet("effects/portal_loop.png", frames, manifest, "vfx", "portal", "loop", 10)

    # 7. Spawn Alert Pillar (32x64, 4f) — red vertical beam like video 00:05 & 00:38
    frames = []
    for i in range(4):
        im = Image.new("RGBA", (32, 64), TRANSPARENT)
        d = ImageDraw.Draw(im)
        w = [3, 6, 8, 4][i]
        a = [160, 230, 255, 130][i]
        draw_rect(d, 16 - w, 2, 16 + w, 60, (255, 30, 66, a))
        draw_rect(d, 16 - max(1, w // 2), 2, 16 + max(1, w // 2), 60, (255, 220, 220, a))
        d.ellipse([8, 52, 24, 62], outline=(255, 42, 75, a), width=2)
        frames.append(im)
    save_sheet("effects/spawn_alert.png", frames, manifest, "vfx", "spawn_alert", "play", 12)

    # 8. Summons (Auto Turret 32x32, Sentinel Drone 24x24, Stellar Orb 16x16)
    t_frames = []
    for i in range(4):
        im = Image.new("RGBA", (32, 32), TRANSPARENT)
        d = ImageDraw.Draw(im)
        draw_rect(d, 9, 24, 23, 28, hex_rgba("#475569"))
        draw_rect(d, 13, 18, 19, 25, hex_rgba("#64748B"))
        draw_rect(d, 9, 10, 23, 19, hex_rgba("#D97706"))
        draw_rect(d, 20, 12, 28, 16, hex_rgba("#94A3B8"))
        draw_rect(d, 13, 12, 17, 15, hex_rgba("#22D3EE") if i % 2 == 0 else WHITE)
        t_frames.append(apply_outline(im))
    save_sheet("effects/summon_turret.png", t_frames, manifest, "summon", "auto_turret", "idle", 8)

    d_frames = []
    for i in range(4):
        im = Image.new("RGBA", (24, 24), TRANSPARENT)
        d = ImageDraw.Draw(im)
        fy = -1 if i in (1, 2) else 0
        d.ellipse([5, 6 + fy, 19, 18 + fy], fill=hex_rgba("#0284C7"))
        d.ellipse([8, 9 + fy, 16, 15 + fy], fill=hex_rgba("#7DD3FC"))
        draw_rect(d, 11, 11 + fy, 13, 13 + fy, WHITE)
        d_frames.append(apply_outline(im))
    save_sheet("effects/summon_drone.png", d_frames, manifest, "summon", "sentinel_drone", "idle", 10)

    o_frames = []
    for i in range(4):
        im = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(im)
        r = 5 if i % 2 == 0 else 6
        d.polygon([(8, 8 - r), (10, 6), (8 + r, 8), (10, 10), (8, 8 + r), (6, 10), (8 - r, 8), (6, 6)], fill=hex_rgba("#2DD4BF"))
        d.ellipse([6, 6, 10, 10], fill=WHITE)
        o_frames.append(apply_outline(im))
    save_sheet("effects/stellar_orb.png", o_frames, manifest, "summon", "stellar_orb", "loop", 12)


def generate_tilesets_and_props(manifest):
    biomes = {
        "crypt": {"floor": "#2A2238", "floor2": "#342A45", "wall_top": "#161122", "wall_f": "#4A3B66", "accent": "#7C3AED", "torch": "#FB923C"},
        "bay": {"floor": "#223344", "floor2": "#2A4054", "wall_top": "#101B26", "wall_f": "#4B6278", "accent": "#38BDF8", "torch": "#FACC15"},
        "citadel": {"floor": "#1F2633", "floor2": "#273040", "wall_top": "#0E131B", "wall_f": "#425066", "accent": "#22D3EE", "torch": "#22D3EE"},
    }
    for bid, p in biomes.items():
        fl = hex_rgba(p["floor"])
        fl2 = hex_rgba(p["floor2"])
        wt = hex_rgba(p["wall_top"])
        wf = hex_rgba(p["wall_f"])
        ac = hex_rgba(p["accent"])
        tc = hex_rgba(p["torch"])

        # 6 floor tile variants (16x16 each)
        floors = []
        for i in range(6):
            im = Image.new("RGBA", (16, 16), fl)
            d = ImageDraw.Draw(im)
            d.rectangle([0, 0, 15, 15], outline=shade(fl, 0.84))
            if i % 2 == 1:
                draw_rect(d, 2, 2, 13, 13, fl2)
            if i == 2:
                d.line([(3, 4), (7, 8), (6, 12)], fill=shade(fl, 0.68))
            elif i == 3:
                draw_rect(d, 4, 4, 6, 6, shade(fl, 1.15))
                draw_rect(d, 10, 10, 12, 12, shade(fl, 0.78))
            elif i == 4:
                draw_rect(d, 2, 13, 5, 14, ac if bid == "citadel" else shade(fl2, 1.2))
            elif i == 5:
                d.rectangle([3, 3, 12, 12], outline=shade(fl2, 1.15))
            floors.append(im)
        save_sheet(f"tilesets/{bid}/floor_tiles.png", floors, manifest, "tileset", bid, "floor_variants", 1)

        # Wall top (16x16) and Wall front 2.5D (16x24)
        wtop = Image.new("RGBA", (16, 16), wt)
        d = ImageDraw.Draw(wtop)
        d.rectangle([0, 0, 15, 15], outline=shade(wf, 0.6))
        save_sheet(f"tilesets/{bid}/wall_top.png", [wtop], manifest, "tileset", bid, "wall_top", 1)

        wfr = Image.new("RGBA", (16, 24), wf)
        d = ImageDraw.Draw(wfr)
        draw_rect(d, 0, 0, 15, 6, wt)
        draw_rect(d, 0, 7, 15, 8, shade(wf, 1.25))
        draw_rect(d, 0, 15, 15, 16, shade(wf, 0.75))
        draw_rect(d, 7, 9, 8, 15, shade(wf, 0.75))
        draw_rect(d, 0, 22, 15, 23, shade(wf, 0.55))
        if bid == "citadel":
            draw_rect(d, 3, 12, 12, 13, ac)
        save_sheet(f"tilesets/{bid}/wall_front.png", [wfr], manifest, "tileset", bid, "wall_front", 1)

        # Retractable door gate (4f, 16x16)
        gframes = []
        for i in range(4):
            im = Image.new("RGBA", (16, 16), TRANSPARENT)
            d = ImageDraw.Draw(im)
            h = [1, 5, 10, 14][i]
            draw_rect(d, 1, 14, 14, 15, OUTLINE)
            for bx in (2, 7, 12):
                draw_rect(d, bx, 15 - h, bx + 2, 14, hex_rgba("#CBD5E1"))
                draw_rect(d, bx, 15 - h, bx + 2, 15 - h + 1, hex_rgba("#FF2A4B") if i == 3 else WHITE)
            gframes.append(im)
        save_sheet(f"tilesets/{bid}/door_gate.png", gframes, manifest, "tileset", bid, "door_gate", 12)

        # Crate (16x16), Explosive Barrel (16x20), Pillar (16x28), Spikes (3f 16x16), Torch (4f 16x16)
        crate = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(crate)
        cc = hex_rgba("#92400E") if bid == "crypt" else (hex_rgba("#475569") if bid == "citadel" else hex_rgba("#78350F"))
        draw_rect(d, 1, 2, 14, 14, cc)
        d.rectangle([1, 2, 14, 14], outline=shade(cc, 0.65))
        d.line([(2, 3), (13, 13)], fill=shade(cc, 1.25))
        d.line([(13, 3), (2, 13)], fill=shade(cc, 0.7))
        save_sheet(f"tilesets/{bid}/crate.png", [apply_outline(crate)], manifest, "tileset", bid, "crate", 1)

        barrel = Image.new("RGBA", (16, 20), TRANSPARENT)
        d = ImageDraw.Draw(barrel)
        draw_rect(d, 3, 3, 12, 17, hex_rgba("#DC2626"))
        draw_rect(d, 3, 6, 12, 7, hex_rgba("#FBBF24"))
        draw_rect(d, 3, 13, 12, 14, hex_rgba("#FBBF24"))
        draw_rect(d, 6, 9, 9, 11, WHITE)
        save_sheet(f"tilesets/{bid}/barrel_explosive.png", [apply_outline(barrel)], manifest, "tileset", bid, "barrel_explosive", 1)

        pillar = Image.new("RGBA", (16, 28), TRANSPARENT)
        d = ImageDraw.Draw(pillar)
        draw_rect(d, 2, 2, 13, 26, wf)
        draw_rect(d, 2, 2, 5, 26, shade(wf, 0.72))
        draw_rect(d, 1, 2, 14, 6, shade(wf, 1.2))
        draw_rect(d, 1, 23, 14, 26, shade(wf, 0.6))
        save_sheet(f"tilesets/{bid}/pillar.png", [apply_outline(pillar)], manifest, "tileset", bid, "pillar", 1)

        sp_frames = []
        for i in range(3):
            im = Image.new("RGBA", (16, 16), shade(fl, 0.85))
            d = ImageDraw.Draw(im)
            for sx, sy in ((4, 5), (11, 5), (4, 12), (11, 12)):
                if i == 0:
                    draw_rect(d, sx - 1, sy - 1, sx + 1, sy, OUTLINE)
                elif i == 1:
                    draw_rect(d, sx - 1, sy - 2, sx + 1, sy, hex_rgba("#94A3B8"))
                else:
                    d.polygon([(sx, sy - 5), (sx + 2, sy), (sx - 2, sy)], fill=hex_rgba("#E2E8F0"))
                    d.point((sx, sy - 5), fill=hex_rgba("#FF2A4B"))
            sp_frames.append(im)
        save_sheet(f"tilesets/{bid}/spikes.png", sp_frames, manifest, "tileset", bid, "spikes", 8)

        t_frames = []
        for i in range(4):
            im = Image.new("RGBA", (16, 16), TRANSPARENT)
            d = ImageDraw.Draw(im)
            draw_rect(d, 7, 8, 9, 14, hex_rgba("#78350F"))
            fh = 4 + (i % 2)
            d.ellipse([5, 8 - fh, 11, 10], fill=tc)
            d.ellipse([6, 9 - fh, 10, 9], fill=WHITE)
            t_frames.append(im)
        save_sheet(f"tilesets/{bid}/torch.png", t_frames, manifest, "tileset", bid, "torch", 10)

    # Common Interactables & Pickups
    for cname, c1, c2 in (
        ("chest_wood", "#92400E", "#F59E0B"),
        ("chest_blue", "#1D4ED8", "#38BDF8"),
        ("chest_gold", "#D97706", "#FEF08A"),
        ("chest_boss", "#7E22CE", "#FBBF24"),
    ):
        frames = []
        col1, col2 = hex_rgba(c1), hex_rgba(c2)
        for i in range(4):
            im = Image.new("RGBA", (24, 24), TRANSPARENT)
            d = ImageDraw.Draw(im)
            lid_lift = [0, 2, 5, 7][i]
            draw_rect(d, 4, 12, 19, 21, col1)
            draw_rect(d, 4, 7 - lid_lift // 2, 19, 12 - lid_lift // 2, shade(col1, 1.15))
            draw_rect(d, 10, 10, 13, 14, col2)
            if i >= 2:
                draw_rect(d, 6, 10, 17, 13, WHITE)
            frames.append(apply_outline(im))
        save_sheet(f"tilesets/common/{cname}.png", frames, manifest, "prop", cname, "open", 10)

    # Coin, Energy Orb, Crystal (4f each)
    for pname, sz, col, hi in (
        ("coin", 12, "#FBBF24", "#FEF9C3"),
        ("energy_orb", 12, "#38BDF8", "#E0F2FE"),
        ("crystal", 16, "#C084FC", "#F3E8FF"),
    ):
        frames = []
        for i in range(4):
            im = Image.new("RGBA", (sz, sz), TRANSPARENT)
            d = ImageDraw.Draw(im)
            w_rad = [4, 3, 2, 3][i]
            c = sz // 2
            if pname == "crystal":
                d.polygon([(c, 2), (c + w_rad + 1, c), (c, sz - 2), (c - w_rad - 1, c)], fill=hex_rgba(col))
                d.polygon([(c, 4), (c + max(1, w_rad - 1), c), (c, sz - 4), (c - max(1, w_rad - 1), c)], fill=hex_rgba(hi))
            else:
                d.ellipse([c - w_rad, c - 4, c + w_rad, c + 4], fill=hex_rgba(col))
                d.ellipse([c - max(1, w_rad - 1), c - 2, c + max(1, w_rad - 1), c + 2], fill=hex_rgba(hi))
            frames.append(apply_outline(im))
        save_sheet(f"tilesets/common/{pname}.png", frames, manifest, "pickup", pname, "spin", 10)

    # Potions, Pedestal, Forge, Statue, Fountain
    for pot, col in (("potion_hp", "#EF4444"), ("potion_energy", "#38BDF8")):
        im = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(im)
        draw_rect(d, 6, 2, 9, 5, hex_rgba("#CBD5E1"))
        d.ellipse([3, 5, 12, 14], fill=hex_rgba(col))
        draw_rect(d, 5, 7, 7, 9, WHITE)
        save_sheet(f"tilesets/common/{pot}.png", [apply_outline(im)], manifest, "pickup", pot, "static", 1)

    ped = Image.new("RGBA", (16, 16), TRANSPARENT)
    d = ImageDraw.Draw(ped)
    draw_rect(d, 2, 6, 13, 14, hex_rgba("#475569"))
    draw_rect(d, 1, 4, 14, 7, hex_rgba("#94A3B8"))
    save_sheet("tilesets/common/shop_pedestal.png", [apply_outline(ped)], manifest, "prop", "shop_pedestal", "static", 1)

    for prop_id, sz, c1, c2 in (
        ("forge_anvil", 24, "#475569", "#F97316"),
        ("statue", 24, "#94A3B8", "#38BDF8"),
        ("fountain", 32, "#64748B", "#22D3EE"),
    ):
        im = Image.new("RGBA", (sz, sz), TRANSPARENT)
        d = ImageDraw.Draw(im)
        c = sz // 2
        draw_rect(d, 4, sz - 8, sz - 5, sz - 2, hex_rgba(c1))
        draw_rect(d, 6, 5, sz - 7, sz - 7, shade(hex_rgba(c1), 1.15))
        d.ellipse([c - 4, 6, c + 4, 14], fill=hex_rgba(c2))
        save_sheet(f"tilesets/common/{prop_id}.png", [apply_outline(im)], manifest, "prop", prop_id, "static", 1)

    # NPCs (Merchant, Smith — 32x32, 4f)
    for npc_id, col, acc in (("npc_merchant", "#0F766E", "#FBBF24"), ("npc_smith", "#7C2D12", "#F97316")):
        frames = [
            draw_chibi_frame(
                {"primary": col, "secondary": "#334155", "accent": acc, "skin": "#F1C27D", "eye": "#FEF08A", "metal": "#94A3B8", "head_style": "engineer_goggles", "cape": True},
                "idle", i, 4
            )
            for i in range(4)
        ]
        save_sheet(f"tilesets/common/{npc_id}.png", frames, manifest, "npc", npc_id, "idle", 6)


def generate_ui_and_icon(manifest):
    # App Icon 64x64
    ico = Image.new("RGBA", (64, 64), hex_rgba("#12101E"))
    d = ImageDraw.Draw(ico)
    d.rectangle([2, 2, 61, 61], outline=hex_rgba("#38BDF8"), width=3)
    d.polygon([(32, 8), (52, 24), (44, 54), (20, 54), (12, 24)], fill=hex_rgba("#1E1B4B"), outline=hex_rgba("#FBBF24"), width=2)
    # Glowing crystal blade
    d.polygon([(32, 12), (37, 22), (35, 44), (29, 44), (27, 22)], fill=hex_rgba("#22D3EE"))
    draw_rect(d, 22, 42, 42, 46, hex_rgba("#FBBF24"))
    draw_rect(d, 30, 46, 34, 52, hex_rgba("#92400E"))
    ico.save(ROOT / "icon.png")

    # Crosshair 16x16
    ch = Image.new("RGBA", (16, 16), TRANSPARENT)
    d = ImageDraw.Draw(ch)
    d.ellipse([3, 3, 12, 12], outline=hex_rgba("#22D3EE"), width=1)
    for pt in ((8, 1, 8, 4), (8, 11, 8, 14), (1, 8, 4, 8), (11, 8, 14, 8)):
        d.line([(pt[0], pt[1]), (pt[2], pt[3])], fill=WHITE)
    d.point((8, 8), fill=hex_rgba("#FF2A4B"))
    save_sheet("ui/crosshair.png", [ch], manifest, "ui", "crosshair", "static", 1)

    # Status Icons (16x16)
    for name, col, glyph in (
        ("icon_hp", "#EF4444", "heart"),
        ("icon_armor", "#94A3B8", "shield"),
        ("icon_energy", "#38BDF8", "bolt"),
        ("icon_coin", "#FBBF24", "circle"),
        ("icon_crystal", "#C084FC", "diamond"),
        ("icon_downed", "#F43F5E", "skull"),
    ):
        im = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(im)
        c = hex_rgba(col)
        if glyph == "heart":
            d.ellipse([2, 3, 8, 9], fill=c)
            d.ellipse([8, 3, 14, 9], fill=c)
            d.polygon([(2, 7), (14, 7), (8, 14)], fill=c)
        elif glyph == "shield":
            d.polygon([(3, 2), (13, 2), (13, 9), (8, 14), (3, 9)], fill=c)
        elif glyph == "bolt":
            d.polygon([(9, 1), (4, 8), (8, 8), (6, 15), (12, 7), (8, 7)], fill=c)
        elif glyph == "circle":
            d.ellipse([3, 3, 13, 13], fill=c)
            d.ellipse([6, 6, 10, 10], fill=WHITE)
        elif glyph == "diamond":
            d.polygon([(8, 1), (14, 8), (8, 15), (2, 8)], fill=c)
        else:
            d.ellipse([3, 2, 13, 11], fill=c)
            draw_rect(d, 5, 11, 11, 14, c)
            draw_rect(d, 5, 5, 6, 7, OUTLINE)
            draw_rect(d, 10, 5, 11, 7, OUTLINE)
        save_sheet(f"ui/{name}.png", [apply_outline(im)], manifest, "ui", name, "static", 1)

    # 16 Hexagonal Buff Icons (24x24)
    buffs = [
        ("iron_vitality", "#EF4444"), ("reinforced_plates", "#94A3B8"), ("lightning_step", "#38BDF8"),
        ("high_impact", "#F97316"), ("quick_trigger", "#F59E0B"), ("eagle_eye", "#FACC15"),
        ("arcane_flow", "#0EA5E9"), ("focused_mind", "#818CF8"), ("deflecting_blade", "#2DD4BF"),
        ("ricochet_rounds", "#A78BFA"), ("elemental_mastery", "#EC4899"), ("trap_immunity", "#64748B"),
        ("blast_shield", "#FB923C"), ("third_holster", "#C084FC"), ("aether_siphon", "#4ADE80"),
        ("critical_overload", "#FDE047"),
    ]
    for bid, col in buffs:
        im = Image.new("RGBA", (24, 24), TRANSPARENT)
        d = ImageDraw.Draw(im)
        pts = [(12, 1), (22, 6), (22, 18), (12, 23), (2, 18), (2, 6)]
        d.polygon(pts, fill=hex_rgba("#1E1B4B"), outline=hex_rgba(col), width=2)
        d.ellipse([7, 7, 17, 17], fill=hex_rgba(col))
        d.ellipse([10, 10, 14, 14], fill=WHITE)
        save_sheet(f"ui/icons_buffs/{bid}.png", [im], manifest, "ui_buff", bid, "icon", 1)

    # 12 Skill Icons (24x24)
    skills = [
        ("seismic_rush", "#EF4444"), ("volcanic_rupture", "#F97316"),
        ("piercing_barrage", "#22D3EE"), ("orbital_snipe", "#38BDF8"),
        ("frost_nova", "#7DD3FC"), ("stellar_orbs", "#2DD4BF"),
        ("shadow_veil", "#C084FC"), ("dimensional_blink", "#A855F7"),
        ("auto_turret", "#F59E0B"), ("sentinel_drone", "#38BDF8"),
        ("sanctuary_dome", "#60A5FA"), ("vital_sanctuary", "#4ADE80"),
    ]
    for sid, col in skills:
        im = Image.new("RGBA", (24, 24), TRANSPARENT)
        d = ImageDraw.Draw(im)
        d.rounded_rectangle([1, 1, 22, 22], radius=4, fill=hex_rgba("#151326"), outline=hex_rgba(col), width=2)
        d.polygon([(12, 4), (19, 12), (12, 20), (5, 12)], fill=hex_rgba(col))
        d.ellipse([9, 9, 15, 15], fill=WHITE)
        save_sheet(f"ui/icons_skills/{sid}.png", [im], manifest, "ui_skill", sid, "icon", 1)


def main():
    manifest = []
    generate_characters(manifest)
    generate_enemies(manifest)
    generate_bosses(manifest)
    generate_weapons(manifest)
    generate_projectiles_and_effects(manifest)
    generate_tilesets_and_props(manifest)
    generate_ui_and_icon(manifest)

    manifest_path = ASSETS / "asset_manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Generated {len(manifest)} pixel-art spritesheets & icons into {ASSETS}")


if __name__ == "__main__":
    main()

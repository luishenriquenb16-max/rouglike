#!/usr/bin/env python3
"""
Hand-crafted 9-slice Pixel-Art UI Frames, Beveled Stat Bars, Sculpted Status Icons,
Unique 16 Buff Icons, Unique 12 Skill Icons, Main Menu Archway Backdrop, and Pixel Bitmap Font.
"""

from pathlib import Path
from PIL import Image, ImageDraw
from .canvas import PixelCanvas, hex_rgba, ramp, mix_col, save_sheet, OUTLINE_DARK, TRANSPARENT, WHITE, CREAM, ROOT, ASSETS


def _make_9slice_plaque(
    w: int,
    h: int,
    bg_hex: str,
    frame_hex: str,
    corner_hex: str,
    inner_line_hex: str = "#2A2342",
    rivets: bool = True,
) -> Image.Image:
    """Creates a Soul Knight-inspired beveled pixel-art 9-slice plaque with notched corners & rivets."""
    c = PixelCanvas(w, h)
    bg = ramp(bg_hex)
    fr = ramp(frame_hex)
    co = ramp(corner_hex)
    inl = hex_rgba(inner_line_hex)

    # Outer notched silhouette (1px cut corners for crisp pixel-art look)
    c.rect(1, 0, w - 2, h - 1, OUTLINE_DARK)
    c.rect(0, 1, w - 1, h - 2, OUTLINE_DARK)

    # Frame body (2px border)
    c.rect(1, 1, w - 2, h - 2, fr["mid"])
    c.hline(2, w - 3, 1, fr["lt"])
    c.vline(1, 2, h - 3, fr["lt"])
    c.hline(2, w - 3, h - 2, fr["dk"])
    c.vline(w - 2, 2, h - 3, fr["dk"])

    # Inner dark recess + subtle dithered top band
    c.rect(3, 3, w - 4, h - 4, bg["mid"])
    c.hline(3, w - 4, 3, bg["dk"])
    c.vline(3, 3, h - 4, bg["dk"])
    c.hline(4, w - 5, 4, inl)
    c.hline(4, w - 5, h - 4, bg["dk2"])

    # Gold/Bronze corner clasps (4x4 L-brackets)
    for cx, cy, sx, sy in ((1, 1, 1, 1), (w - 2, 1, -1, 1), (1, h - 2, 1, -1), (w - 2, h - 2, -1, -1)):
        for d in range(4):
            c.px(cx + sx * d, cy, co["lt"] if sy > 0 else co["mid"])
            c.px(cx, cy + sy * d, co["lt"] if sx > 0 else co["mid"])
        c.px(cx + sx, cy + sy, co["spec"])
        if rivets:
            c.px(cx + sx * 2, cy + sy * 2, co["dk"])

    return c.img


def _make_bar_tex(w: int, h: int, fill_hex: str, is_bg: bool = False) -> Image.Image:
    c = PixelCanvas(w, h)
    r = ramp(fill_hex)
    if is_bg:
        c.rect(0, 0, w - 1, h - 1, OUTLINE_DARK)
        c.rect(1, 1, w - 2, h - 2, r["dk2"])
        c.hline(1, w - 2, 1, (8, 6, 16, 255))
        c.hline(1, w - 2, h - 2, r["mid"])
    else:
        c.rect(0, 0, w - 1, h - 1, OUTLINE_DARK)
        c.rect(1, 1, w - 2, h - 2, r["mid"])
        c.hline(1, w - 2, 1, r["lt"])
        if h >= 7:
            c.hline(2, w - 3, 2, r["spec"])
        c.hline(1, w - 2, h - 2, r["dk"])
    return c.img


# Hand-authored 16x16 sculpted status glyphs
STATUS_ICONS = {
    "icon_hp": (
        "#EF4444",
        [
            "................",
            "..OOOO....OOOO..",
            ".O3443O..O3443O.",
            "O34WW43OO34WW43O",
            "O34W44333344432O",
            "O23443333333321O",
            "O23333333333221O",
            ".O233333333221O.",
            "..O2333333221O..",
            "...O23333221O...",
            "....O233221O....",
            ".....O2221O.....",
            "......O21O......",
            ".......OO.......",
            "................",
            "................",
        ],
    ),
    "icon_armor": (
        "#94A3B8",
        [
            "................",
            "...OOOOOOOOOO...",
            "..O4443333322O..",
            ".O4WW43AA33221O.",
            ".O4W43AAAA3221O.",
            ".O333AA44AA221O.",
            ".O333AA44AA221O.",
            ".O2333AAAA3211O.",
            "..O2333AA3221O..",
            "..O2233332211O..",
            "...O22332211O...",
            "....O222211O....",
            ".....O2211O.....",
            "......OOOO......",
            "................",
            "................",
        ],
    ),
    "icon_energy": (
        "#38BDF8",
        [
            ".......OOOO.....",
            "......O4WW3O....",
            ".....O44W33O....",
            "....O44332O.....",
            "...O44332O......",
            "..O44W33OOOOOO..",
            "..O333344WW43O..",
            "...OOOOO4433O...",
            "......O4432O....",
            ".....O4W32O.....",
            "....O4332O......",
            "...O4321O.......",
            "...O321O........",
            "...OOOO.........",
            "................",
            "................",
        ],
    ),
    "icon_coin": (
        "#FBBF24",
        [
            "................",
            "....OOOOOOOO....",
            "..OO44433322OO..",
            ".O44WW33332211O.",
            ".O4W33OOOO3221O.",
            "O4433O4421O3221O",
            "O4333O4321O3321O",
            "O3333O4321O3321O",
            "O3333O4321O3321O",
            "O2333O3221O3211O",
            ".O2333OOOO3211O.",
            ".O223333322111O.",
            "..OO22222211OO..",
            "....OOOOOOOO....",
            "................",
            "................",
        ],
    ),
    "icon_crystal": (
        "#C084FC",
        [
            ".......OO.......",
            "......O43O......",
            ".....O4W43O.....",
            "....O4WW432O....",
            "...O44W43321O...",
            "..O4433332211O..",
            ".O4W4333332211O.",
            ".O344333322211O.",
            "..O3433332211O..",
            "...O33332211O...",
            "....O332211O....",
            ".....O2211O.....",
            "......O21O......",
            ".......OO.......",
            "................",
            "................",
        ],
    ),
    "icon_downed": (
        "#F43F5E",
        [
            "....OOOOOOOO....",
            "..OO44333322OO..",
            ".O44W433333221O.",
            ".O433333333321O.",
            "O33OO333333OO21O",
            "O3OOOO3333OOOO1O",
            "O3OOOO3OO3OOOO1O",
            "O23333OOOO33321O",
            ".O223333333321O.",
            "..OO23O22O32OO..",
            "...O21O21O21O...",
            "...OOOOOOOOOO...",
            "................",
            "................",
            "................",
            "................",
        ],
    ),
}


def _draw_unique_buff_icon(bid: str, col_hex: str) -> Image.Image:
    """Draws a bespoke 24x24 hexagonal buff emblem with an unmistakable pixel glyph."""
    c = PixelCanvas(24, 24)
    r = ramp(col_hex)
    bg = ramp("#1B1630")
    gold = ramp("#F59E0B")

    # Sculpted hexagon frame
    for y in range(1, 23):
        dy = abs(y - 11.5)
        half = int(round(11.0 - max(0.0, dy - 5.0) * 1.5))
        x0, x1 = 12 - half, 11 + half
        c.hline(x0, x1, y, OUTLINE_DARK)
        if 2 <= y <= 21 and x1 - x0 >= 2:
            c.hline(x0 + 1, x1 - 1, y, r["lt"] if y < 10 else r["dk"])
        if 3 <= y <= 20 and x1 - x0 >= 4:
            c.hline(x0 + 2, x1 - 2, y, bg["mid"] if y > 6 else bg["dk"])

    # Unique central 12x12 pixel glyph per buff!
    cx, cy = 12, 12
    if bid == "iron_vitality":
        # Heart + cross
        c.oval(9, 10, 3, 3, r["lt"])
        c.oval(14, 10, 3, 3, r["mid"])
        for i in range(6):
            c.hline(7 + i, 16 - i, 11 + i, r["mid"] if i < 3 else r["dk"])
        c.hline(10, 13, 11, WHITE)
        c.vline(11, 9, 13, WHITE)
    elif bid == "reinforced_plates":
        # Layered steel shield
        for i in range(9):
            w = 5 if i < 5 else 5 - (i - 4)
            c.hline(cx - w, cx + w - 1, 7 + i, r["lt"] if i < 3 else r["mid"])
        c.box_outline(9, 8, 14, 13, WHITE)
    elif bid == "lightning_step":
        # Winged boot
        c.rect(8, 13, 15, 16, r["mid"])
        c.rect(9, 9, 12, 13, r["lt"])
        c.line(13, 8, 17, 6, WHITE)
        c.line(13, 10, 17, 9, r["spec"])
    elif bid == "high_impact":
        # Starburst fist/impact
        c.line(6, 12, 18, 12, r["lt"])
        c.line(12, 6, 12, 18, r["lt"])
        c.line(8, 8, 16, 16, r["spec"])
        c.line(16, 8, 8, 16, r["spec"])
        c.oval(12, 12, 3, 3, WHITE)
    elif bid == "quick_trigger":
        # Triple speed chevrons
        for ox in (7, 11, 15):
            c.line(ox, 8, ox + 3, 12, WHITE if ox == 15 else r["lt"])
            c.line(ox + 3, 12, ox, 16, WHITE if ox == 15 else r["mid"])
    elif bid == "eagle_eye":
        # Precision crosshair + pupil
        c.ring(12, 12, 5, 5, r["lt"])
        c.hline(5, 8, 12, WHITE)
        c.hline(16, 19, 12, WHITE)
        c.vline(12, 5, 8, WHITE)
        c.vline(12, 16, 19, WHITE)
        c.rect(11, 11, 12, 12, hex_rgba("#EF4444"))
    elif bid == "arcane_flow":
        # Swirling mana vortex
        c.ring(12, 12, 5, 5, r["lt"])
        c.oval(12, 12, 2.5, 2.5, WHITE)
        c.px(12, 6, WHITE)
        c.px(17, 12, WHITE)
        c.px(12, 17, WHITE)
    elif bid == "focused_mind":
        # Hourglass cooldown glyph
        c.hline(8, 16, 7, gold["lt"])
        c.hline(8, 16, 17, gold["lt"])
        c.line(9, 8, 15, 16, r["lt"])
        c.line(15, 8, 9, 16, r["lt"])
        c.rect(11, 11, 13, 13, WHITE)
    elif bid == "deflecting_blade":
        # Sword cutting incoming bullet
        c.line(7, 17, 16, 8, WHITE)
        c.line(8, 17, 17, 8, r["lt"])
        c.line(8, 13, 11, 16, gold["lt"])
        c.line(15, 13, 18, 15, hex_rgba("#FF2A4B"))
    elif bid == "ricochet_rounds":
        # Bouncing trajectory off wall
        c.vline(7, 7, 17, hex_rgba("#94A3B8"))
        c.line(16, 7, 8, 12, r["lt"])
        c.line(8, 12, 17, 17, WHITE)
        c.rect(16, 16, 18, 18, gold["lt"])
    elif bid == "elemental_mastery":
        # Tri-element prism (Fire, Ice, Bolt)
        c.oval(12, 8, 2.2, 2.2, hex_rgba("#F97316"))
        c.oval(9, 14, 2.2, 2.2, hex_rgba("#38BDF8"))
        c.oval(15, 14, 2.2, 2.2, hex_rgba("#FDE047"))
        c.px(12, 12, WHITE)
    elif bid == "trap_immunity":
        # Shielded boot over spikes
        c.line(7, 17, 9, 14, hex_rgba("#94A3B8"))
        c.line(11, 17, 12, 14, hex_rgba("#94A3B8"))
        c.line(15, 17, 16, 14, hex_rgba("#94A3B8"))
        c.rect(8, 9, 16, 12, r["lt"])
        c.hline(9, 15, 9, WHITE)
    elif bid == "blast_shield":
        # Bomb explosion blocked by dome
        c.ring(12, 13, 5, 5, WHITE)
        c.oval(12, 13, 3, 3, r["mid"])
        c.px(12, 12, gold["spec"])
    elif bid == "third_holster":
        # Three weapon bars + plus
        for yy in (8, 12, 16):
            c.rect(7, yy, 14, yy + 1, r["lt"] if yy == 12 else WHITE)
        c.hline(15, 18, 12, gold["lt"])
        c.vline(16, 10, 14, gold["lt"])
    elif bid == "aether_siphon":
        # Leech droplet + green spark
        for i in range(6):
            c.hline(12 - i // 2, 12 + i // 2, 7 + i, r["lt"])
        c.oval(12, 14, 3.2, 3.0, r["mid"])
        c.px(11, 13, WHITE)
    else:  # critical_overload
        # Lightning bolt through crit star
        c.line(14, 6, 9, 12, WHITE)
        c.line(9, 12, 14, 12, r["lt"])
        c.line(14, 12, 10, 18, WHITE)
        c.px(7, 9, r["spec"])
        c.px(17, 15, r["spec"])

    return c.img


def _draw_unique_skill_icon(sid: str, col_hex: str) -> Image.Image:
    """Draws a bespoke 24x24 skill medallion with distinct silhouette per active skill."""
    c = PixelCanvas(24, 24)
    r = ramp(col_hex)
    bg = ramp("#141024")
    gold = ramp("#FBBF24")

    # Beveled square-notched medallion
    c.rect(2, 1, 21, 22, OUTLINE_DARK)
    c.rect(1, 2, 22, 21, OUTLINE_DARK)
    c.rect(2, 2, 21, 21, r["mid"])
    c.hline(3, 20, 2, r["lt"])
    c.vline(2, 3, 20, r["lt"])
    c.rect(4, 4, 19, 19, bg["mid"])
    c.px(2, 2, gold["lt"])
    c.px(21, 2, gold["lt"])
    c.px(2, 21, gold["mid"])
    c.px(21, 21, gold["mid"])

    if sid == "seismic_rush":
        # Charging knight shield + speed lines
        c.hline(5, 10, 9, r["lt"])
        c.hline(5, 9, 12, WHITE)
        c.hline(5, 10, 15, r["lt"])
        for i in range(5):
            c.vline(12 + i, 7 + i, 17 - i, WHITE if i >= 3 else r["mid"])
    elif sid == "volcanic_rupture":
        # Erupting magma plume + cracked ground
        c.hline(5, 18, 17, r["dk"])
        c.line(8, 17, 12, 7, r["lt"])
        c.line(16, 17, 12, 7, r["lt"])
        c.oval(12, 12, 3, 4, r["mid"])
        c.oval(12, 13, 1.5, 2.5, WHITE)
        c.px(8, 8, gold["spec"])
        c.px(16, 9, gold["spec"])
    elif sid == "piercing_barrage":
        # 5-arrow fan volley
        for dy in (-4, -2, 0, 2, 4):
            c.line(6, 12, 17, 12 + dy, WHITE if dy == 0 else r["lt"])
            c.px(18, 12 + dy, gold["spec"])
    elif sid == "orbital_snipe":
        # Vertical orbital beam + sniper reticle
        c.rect(11, 5, 13, 18, r["lt"])
        c.vline(12, 5, 18, WHITE)
        c.ring(12, 12, 5, 5, gold["lt"])
    elif sid == "frost_nova":
        # 8-point ice snowflake crystal
        c.line(6, 12, 18, 12, WHITE)
        c.line(12, 6, 12, 18, WHITE)
        c.line(8, 8, 16, 16, r["lt"])
        c.line(16, 8, 8, 16, r["lt"])
        c.ring(12, 12, 3, 3, r["spec"])
    elif sid == "stellar_orbs":
        # 3 orbiting stars around arcane core
        c.ring(12, 12, 5, 5, r["dk"])
        for sx, sy in ((12, 6), (7, 15), (17, 15)):
            c.oval(sx, sy, 2.0, 2.0, r["lt"])
            c.px(sx, sy, WHITE)
    elif sid == "shadow_veil":
        # Cloaked hood + crescent moon
        c.oval(12, 12, 5, 5, r["mid"])
        c.oval(14, 11, 4, 4, bg["mid"])
        c.px(14, 13, WHITE)
        c.px(16, 13, WHITE)
    elif sid == "dimensional_blink":
        # Rift slash portal
        c.line(6, 18, 18, 6, WHITE)
        c.line(7, 18, 18, 7, r["lt"])
        c.ring(12, 12, 4.5, 2.5, r["spec"])
    elif sid == "auto_turret":
        # Mini sentry cannon
        c.rect(8, 15, 15, 17, hex_rgba("#94A3B8"))
        c.rect(10, 12, 13, 15, hex_rgba("#64748B"))
        c.rect(8, 8, 14, 12, r["mid"])
        c.rect(14, 9, 18, 11, WHITE)
        c.px(10, 9, hex_rgba("#22D3EE"))
    elif sid == "sentinel_drone":
        # Winged cyber-drone
        c.oval(12, 12, 4, 3, r["mid"])
        c.hline(5, 8, 10, r["lt"])
        c.hline(16, 19, 10, r["lt"])
        c.rect(11, 11, 13, 13, WHITE)
    elif sid == "sanctuary_dome":
        # Protective energy dome over shield
        c.ring(12, 14, 6, 6, r["lt"])
        c.rect(6, 15, 18, 18, bg["mid"])
        c.hline(6, 18, 15, WHITE)
        c.oval(12, 12, 2.2, 2.2, gold["lt"])
    else:  # vital_sanctuary
        # Radiant healing rune + cross
        c.ring(12, 12, 6, 6, r["mid"])
        c.rect(11, 8, 13, 16, WHITE)
        c.rect(8, 11, 16, 13, WHITE)
        c.rect(11, 11, 13, 13, r["lt"])

    return c.img


def _generate_main_menu_backdrop(manifest: list) -> None:
    """Creates an atmospheric 480x270 pixel-art Torchlit Dungeon Citadel Archway backdrop."""
    c = PixelCanvas(480, 270, hex_rgba("#0B0814"))
    stone = ramp("#2B2140")
    pillar = ramp("#3D3059")
    floor_r = ramp("#241C36")
    gold = ramp("#D97706")

    # Distant starry/aether rift sky in center arch
    for i, (rx, ry, col) in enumerate((
        (240, 92, (28, 22, 56, 255)),
        (240, 92, (42, 31, 82, 255)),
        (240, 92, (56, 42, 108, 255)),
    )):
        c.oval(rx, ry, 190 - i * 48, 95 - i * 22, col)

    # Subtle stone brick courses on side walls
    for y in range(0, 196, 16):
        c.hline(0, 92, y, stone["dk2"])
        c.hline(388, 479, y, stone["dk2"])
        offset = 8 if (y // 16) % 2 == 1 else 0
        for bx in range(offset, 92, 24):
            c.rect(bx + 1, y + 1, min(91, bx + 22), y + 14, stone["dk"])
            c.hline(bx + 1, min(91, bx + 22), y + 1, stone["mid"])
        for bx in range(388 + offset, 479, 24):
            c.rect(bx + 1, y + 1, min(478, bx + 22), y + 14, stone["dk"])
            c.hline(bx + 1, min(478, bx + 22), y + 1, stone["mid"])

    # Grand gothic stone pillars framing left & right (x=76..106 and x=374..404)
    for px0 in (74, 374):
        c.rect(px0, 0, px0 + 30, 198, OUTLINE_DARK)
        c.rect(px0 + 1, 0, px0 + 29, 197, pillar["mid"])
        c.rect(px0 + 2, 0, px0 + 8, 197, pillar["lt"])
        c.rect(px0 + 22, 0, px0 + 28, 197, pillar["dk"])
        # Gold rune bands on pillars
        for by in (34, 96, 158):
            c.rect(px0, by, px0 + 30, by + 5, gold["mid"])
            c.hline(px0 + 1, px0 + 29, by + 1, gold["lt"])
        # Stepped pillar base
        c.rect(px0 - 4, 188, px0 + 34, 198, pillar["dk"])
        c.hline(px0 - 3, px0 + 33, 189, pillar["lt"])

    # 2.5D Dungeon Flagstone Floor (y=196..269)
    c.rect(0, 196, 479, 269, floor_r["mid"])
    c.hline(0, 479, 196, OUTLINE_DARK)
    c.hline(0, 479, 197, pillar["lt"])
    c.hline(0, 479, 198, floor_r["dk2"])
    for ty in range(200, 270, 16):
        c.hline(0, 479, ty, floor_r["dk2"])
        shift = 12 if ((ty - 200) // 16) % 2 == 1 else 0
        for tx in range(-shift, 480, 24):
            c.vline(tx, ty, min(269, ty + 15), floor_r["dk2"])
            c.hline(tx + 1, tx + 22, ty + 1, floor_r["lt"])

    # Royal crimson-and-gold runner carpet in center of floor
    crimson = ramp("#7F1D1D")
    c.rect(44, 204, 435, 232, crimson["dk"])
    c.rect(46, 206, 433, 230, crimson["mid"])
    c.hline(45, 434, 205, gold["lt"])
    c.hline(45, 434, 231, gold["mid"])

    # Floating Aether motes in background arch
    for mx, my, mc in (
        (132, 44, "#38BDF8"), (348, 52, "#38BDF8"), (164, 118, "#C084FC"),
        (322, 126, "#C084FC"), (124, 152, "#FBBF24"), (358, 148, "#FBBF24"),
    ):
        c.px(mx, my, WHITE)
        c.px(mx + 1, my, hex_rgba(mc))
        c.px(mx, my + 1, hex_rgba(mc))

    save_sheet("ui/menu_backdrop.png", [c.img], manifest, "ui", "main_menu", "backdrop", 1, "CitadelArch", "MainMenu")


def generate_ui_assets(manifest: list) -> None:
    # 1. App Icon 64x64 (Soul Knight caliber crystal broadsword over dungeon crest)
    ico = PixelCanvas(64, 64, hex_rgba("#110D1E"))
    gold = ramp("#F59E0B")
    cyan = ramp("#22D3EE")
    royal = ramp("#312E81")
    ico.rect(2, 2, 61, 61, gold["mid"])
    ico.rect(4, 4, 59, 59, royal["dk2"])
    # Heraldic shield
    for y in range(8, 56):
        hw = 22 if y < 32 else max(2, 22 - int((y - 31) * 0.9))
        ico.hline(32 - hw, 31 + hw, y, gold["lt"] if y < 12 else royal["mid"])
        if hw > 3:
            ico.hline(34 - hw, 29 + hw, y, royal["dk"] if y > 28 else royal["lt"])
    # Sculpted Aether Greatsword
    for y in range(10, 44):
        bw = 2 if y < 15 else 4
        ico.hline(32 - bw, 31 + bw, y, cyan["lt"])
        ico.vline(31, y, y, WHITE)
        ico.vline(32 + bw - 1, y, y, cyan["dk"])
    ico.rect(20, 42, 43, 45, gold["lt"])
    ico.hline(20, 43, 45, gold["dk"])
    ico.rect(29, 46, 34, 53, hex_rgba("#78350F"))
    ico.rect(28, 53, 35, 56, gold["spec"])
    ico.img.save(ROOT / "icon.png")

    # 2. 9-slice UI Plaques, Buttons, Weapon Slots & Progress Bars
    ui_plaques = [
        ("ui/panel_hud.png", 24, 24, "#19142B", "#524373", "#F59E0B", "#2D244A", True),
        ("ui/panel_window.png", 32, 32, "#151125", "#475569", "#FBBF24", "#282142", True),
        ("ui/panel_card.png", 24, 24, "#1B1630", "#38BDF8", "#FBBF24", "#2E2650", False),
        ("ui/slot_normal.png", 20, 20, "#141022", "#475569", "#64748B", "#221C38", False),
        ("ui/slot_active.png", 20, 20, "#1E1938", "#FBBF24", "#FEF08A", "#352C5E", False),
        ("ui/btn_normal.png", 24, 20, "#231C3D", "#64748B", "#F59E0B", "#372D5E", False),
        ("ui/btn_hover.png", 24, 20, "#2F2654", "#38BDF8", "#FEF08A", "#4A3C80", False),
        ("ui/btn_pressed.png", 24, 20, "#161126", "#FBBF24", "#F59E0B", "#221B3A", False),
        ("ui/btn_disabled.png", 24, 20, "#14121D", "#334155", "#475569", "#1E1B2B", False),
    ]
    for path, w, h, bg, fr, co, inl, riv in ui_plaques:
        im = _make_9slice_plaque(w, h, bg, fr, co, inl, riv)
        save_sheet(path, [im], manifest, "ui", Path(path).stem, "9slice", 1, "UIPlaque", "PixelTheme")

    for bname, col, is_bg in (
        ("bar_bg", "#282140", True),
        ("bar_hp", "#EF4444", False),
        ("bar_armor", "#94A3B8", False),
        ("bar_energy", "#0EA5E9", False),
        ("bar_boss", "#E11D48", False),
    ):
        save_sheet(f"ui/{bname}.png", [_make_bar_tex(16, 10, col, is_bg)], manifest, "ui", bname, "bar", 1, "UIBar", "GameplayHUD")

    # 3. Crisp Tactical Pixel Crosshair (16x16)
    ch = PixelCanvas(16, 16)
    ch_c = hex_rgba("#38BDF8")
    for x, y in ((7, 1), (8, 1), (7, 2), (8, 2), (7, 13), (8, 13), (7, 14), (8, 14),
                 (1, 7), (1, 8), (2, 7), (2, 8), (13, 7), (13, 8), (14, 7), (14, 8)):
        ch.px(x, y, WHITE)
    for x, y in ((4, 3), (3, 4), (11, 3), (12, 4), (4, 12), (3, 11), (11, 12), (12, 11)):
        ch.px(x, y, ch_c)
    ch.selective_outline()
    ch.rect(7, 7, 8, 8, hex_rgba("#FF2A4B"))
    save_sheet("ui/crosshair.png", [ch.img], manifest, "ui", "crosshair", "static", 1, "Crosshair", "GameplayHUD")

    # 4. Sculpted Status Icons (16x16)
    gold_r = ramp("#FBBF24")
    for iname, (bhex, rows) in STATUS_ICONS.items():
        ic = PixelCanvas(16, 16)
        r = ramp(bhex)
        cmap = {
            "O": OUTLINE_DARK,
            "1": r["dk2"],
            "2": r["dk"],
            "3": r["mid"],
            "4": r["lt"],
            "W": WHITE,
            "A": gold_r["lt"],
        }
        ic.stamp(0, 0, rows, cmap)
        save_sheet(f"ui/{iname}.png", [ic.img], manifest, "ui", iname, "static", 1, bhex, "GameplayHUD")

    # 5. 16 Unique Hexagonal Buff Icons (24x24)
    buffs = [
        ("iron_vitality", "#EF4444"), ("reinforced_plates", "#94A3B8"), ("lightning_step", "#38BDF8"),
        ("high_impact", "#F97316"), ("quick_trigger", "#F59E0B"), ("eagle_eye", "#FACC15"),
        ("arcane_flow", "#0EA5E9"), ("focused_mind", "#818CF8"), ("deflecting_blade", "#2DD4BF"),
        ("ricochet_rounds", "#A78BFA"), ("elemental_mastery", "#EC4899"), ("trap_immunity", "#64748B"),
        ("blast_shield", "#FB923C"), ("third_holster", "#C084FC"), ("aether_siphon", "#4ADE80"),
        ("critical_overload", "#FDE047"),
    ]
    for bid, col in buffs:
        save_sheet(f"ui/icons_buffs/{bid}.png", [_draw_unique_buff_icon(bid, col)], manifest, "ui_buff", bid, "icon", 1, col, "BuffUI")

    # 6. 12 Unique Skill Medallion Icons (24x24)
    skills = [
        ("seismic_rush", "#EF4444"), ("volcanic_rupture", "#F97316"),
        ("piercing_barrage", "#22D3EE"), ("orbital_snipe", "#38BDF8"),
        ("frost_nova", "#7DD3FC"), ("stellar_orbs", "#2DD4BF"),
        ("shadow_veil", "#C084FC"), ("dimensional_blink", "#A855F7"),
        ("auto_turret", "#F59E0B"), ("sentinel_drone", "#38BDF8"),
        ("sanctuary_dome", "#60A5FA"), ("vital_sanctuary", "#4ADE80"),
    ]
    for sid, col in skills:
        save_sheet(f"ui/icons_skills/{sid}.png", [_draw_unique_skill_icon(sid, col)], manifest, "ui_skill", sid, "icon", 1, col, "SkillUI")

    # 7. Atmospheric Main Menu Backdrop
    _generate_main_menu_backdrop(manifest)

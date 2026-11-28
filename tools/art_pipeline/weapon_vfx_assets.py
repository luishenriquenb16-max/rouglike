#!/usr/bin/env python3
"""
56 Individually Sculpted Hi-Bit Pixel-Art Weapons (64x32 firearms/specials, 64x64 melee/magic)
rendered at 0.5x world scale in Godot (canvas_items stretch mode) for 4x finer pixel density,
rich metallic/wood/crystal shading, mechanical components, distinct silhouettes, and 4-frame animations.
+ 56 Dedicated 48x48 Inventory Icons + Preserved Projectiles, Explosions, VFX, and Summons.
"""

import math
from PIL import Image, ImageDraw
from .canvas import PixelCanvas, hex_rgba, ramp, mix_col, save_sheet, OUTLINE_DARK, TRANSPARENT, WHITE


WEAPON_LIST = [
    # --- PISTOLS & REVOLVERS (8) ---
    ("aether_pistol", "pistols", "#64748B", "#334155", "#38BDF8"),
    ("crimson_revolver", "pistols", "#B91C1C", "#78350F", "#FBBF24"),
    ("viper_burst_pistol", "pistols", "#15803D", "#1E293B", "#4ADE80"),
    ("twin_sync_pistols", "pistols", "#475569", "#0F172A", "#22D3EE"),
    ("ricochet_magnum", "pistols", "#CBD5E1", "#92400E", "#FBBF24"),
    ("marksman_handcannon", "pistols", "#1E3A8A", "#475569", "#38BDF8"),
    ("frostbite_duelist", "pistols", "#0284C7", "#E2E8F0", "#7DD3FC"),
    ("seraph_judgement", "pistols", "#F59E0B", "#FEF3C7", "#FEF08A"),

    # --- RIFLES & PRECISION (9) ---
    ("assault_carbine", "rifles", "#475569", "#78350F", "#F59E0B"),
    ("needle_smg", "rifles", "#64748B", "#0F172A", "#94A3B8"),
    ("arcane_pulse_carbine", "rifles", "#0F766E", "#1E1B4B", "#2DD4BF"),
    ("triple_pulse_rifle", "rifles", "#1D4ED8", "#1E293B", "#38BDF8"),
    ("hellfire_rifle", "rifles", "#991B1B", "#451A03", "#F97316"),
    ("aurora_sniper", "snipers", "#334155", "#0F172A", "#38BDF8"),
    ("cobalt_railgun", "snipers", "#1E40AF", "#0F172A", "#22D3EE"),
    ("gauss_lancer", "snipers", "#3B82F6", "#1E293B", "#93C5FD"),
    ("void_sniper", "snipers", "#581C87", "#0F172A", "#C084FC"),

    # --- SHOTGUNS (6) ---
    ("double_shotgun", "shotguns", "#64748B", "#92400E", "#F59E0B"),
    ("thunder_blunderbuss", "shotguns", "#B45309", "#451A03", "#FDE047"),
    ("cryo_shotgun", "shotguns", "#0284C7", "#1E3A8A", "#7DD3FC"),
    ("prism_shatter_shotgun", "shotguns", "#0D9488", "#334155", "#5EEAD4"),
    ("plague_spreader", "shotguns", "#3F6212", "#1E293B", "#4ADE80"),
    ("magma_slug_shotgun", "shotguns", "#DC2626", "#451A03", "#FB923C"),

    # --- HEAVY & ENERGY (12) ---
    ("tempest_smg", "machineguns", "#334155", "#1E293B", "#4ADE80"),
    ("siege_autocannon", "machineguns", "#475569", "#78350F", "#FBBF24"),
    ("vulcan_minigun", "machineguns", "#52525B", "#B45309", "#F97316"),
    ("plasma_blaster", "energy", "#6D28D9", "#1E1B4B", "#E879F9"),
    ("prismatic_beam", "energy", "#0D9488", "#134E4A", "#5EEAD4"),
    ("tesla_arc_cannon", "energy", "#1D4ED8", "#B45309", "#FDE047"),
    ("photon_cannon", "energy", "#D97706", "#451A03", "#FEF08A"),
    ("omega_sun_buster", "energy", "#F59E0B", "#991B1B", "#FEF08A"),
    ("demolisher_gl", "explosives", "#4D7C0F", "#365314", "#F97316"),
    ("sticky_cluster_launcher", "explosives", "#C2410C", "#1E293B", "#FBBF24"),
    ("core_rocket", "explosives", "#991B1B", "#334155", "#FBBF24"),
    ("gravity_mortar", "explosives", "#4C1D95", "#0F172A", "#C084FC"),

    # --- MAGIC (8) ---
    ("venom_wand", "magic", "#15803D", "#78350F", "#4ADE80"),
    ("starlight_staff", "magic", "#4338CA", "#92400E", "#2DD4BF"),
    ("flame_grimoire", "magic", "#B91C1C", "#78350F", "#FB923C"),
    ("astral_tempest_orb", "magic", "#0D9488", "#1E1B4B", "#5EEAD4"),
    ("storm_scepter", "magic", "#1D4ED8", "#475569", "#FDE047"),
    ("necromancer_skull_tome", "magic", "#581C87", "#E2E8F0", "#C084FC"),
    ("sanctified_rod", "magic", "#F59E0B", "#E2E8F0", "#FEF08A"),
    ("chaos_archmage_staff", "magic", "#BE123C", "#1E1B4B", "#FF3B6B"),

    # --- MELEE (8) ---
    ("iron_saber", "melee", "#E2E8F0", "#92400E", "#FBBF24"),
    ("wind_katana", "melee", "#67E8F9", "#1E293B", "#A7F3D0"),
    ("twin_fang_daggers", "melee", "#4ADE80", "#1E293B", "#86EFAC"),
    ("seismic_hammer", "melee", "#64748B", "#78350F", "#F59E0B"),
    ("valkyrie_spear", "melee", "#FBBF24", "#991B1B", "#FEF08A"),
    ("executioner_greataxe", "melee", "#CBD5E1", "#7F1D1D", "#EF4444"),
    ("chain_flame_whip", "melee", "#F97316", "#451A03", "#FEF08A"),
    ("soul_reaper_scythe", "melee", "#A855F7", "#1E1B4B", "#E9D5FF"),

    # --- SPECIAL & EXPERIMENTAL (5) ---
    ("shadow_kunai", "special", "#4338CA", "#1E1B4B", "#C084FC"),
    ("chakram_disc", "special", "#0284C7", "#E2E8F0", "#67E8F9"),
    ("arcanist_mine_layer", "special", "#0F766E", "#334155", "#2DD4BF"),
    ("crystal_crossbow", "special", "#0284C7", "#78350F", "#67E8F9"),
    ("supernova_ring_caster", "special", "#E11D48", "#F59E0B", "#FEF08A"),
]


# ==================== HI-BIT PIXEL-ART PRIMITIVES ====================

def _shaded_bar(c: PixelCanvas, x0: int, y0: int, x1: int, y1: int, m: dict, spec: bool = True, sheen: bool = False) -> None:
    """Draws a sculpted metallic/armored bar with 5-tone vertical shading and optional metallic sheen."""
    h = y1 - y0 + 1
    c.rect(x0, y0, x1, y1, m["mid"])
    if h >= 2:
        c.hline(x0, x1, y0, m["lt"])
        c.hline(x0, x1, y1, m["dk"])
    if h >= 4:
        if spec:
            c.hline(x0 + 1, max(x0 + 1, x1 - 1), y0, m["spec"])
        c.hline(x0, x1, y0 + 1, m["lt"])
        c.hline(x0, x1, y1, m["dk2"])
        c.hline(x0, x1, y1 - 1, m["dk"])
    if h >= 6 and spec:
        c.hline(x0 + 2, max(x0 + 2, x1 - 2), y0 + 1, m["spec"])
    # Crisp dark end-bevel shadow
    c.vline(x0, y0 + 1, max(y0 + 1, y1 - 1), m["dk"])
    if sheen and x1 - x0 >= 8 and h >= 3:
        mx = (x0 + x1) // 2
        for dy in range(h):
            sx = mx - dy
            if x0 < sx < x1:
                c.px(sx, y0 + dy, WHITE if dy <= 1 else m["spec"])


def _wood_stock(c: PixelCanvas, x0: int, y0: int, x1: int, y1: int, m: dict, pad_col: tuple | None = None) -> None:
    """Draws a contoured wooden/polymer rifle stock with grain and buttpad."""
    h = y1 - y0 + 1
    for x in range(x0, x1 + 1):
        t = (x - x0) / max(1, (x1 - x0))
        top_y = y0 + int(round(t * max(0, h - 5) * 0.35))
        bot_y = y1 - int(round(t * max(0, h - 4) * 0.45))
        if bot_y <= top_y:
            bot_y = top_y + 1
        c.vline(x, top_y, bot_y, m["mid"])
        c.px(x, top_y, m["lt"])
        c.px(x, bot_y, m["dk2"])
        if bot_y - top_y >= 3:
            c.px(x, bot_y - 1, m["dk"])
            # Subtle wood grain streaks
            if (x + top_y) % 4 == 0:
                c.px(x, (top_y + bot_y) // 2, m["dk"])
            elif (x + top_y) % 5 == 0:
                c.px(x, top_y + 1, m["lt"])
    # Buttpad on back edge
    pcol = pad_col if pad_col is not None else m["dk2"]
    c.rect(x0, y0, x0 + 1, y1, pcol)
    c.px(x0, y0, m["dk"])


def _ergo_grip(c: PixelCanvas, x: int, y: int, w: int, h: int, m: dict, guard_m: dict, slant: float = 0.45) -> None:
    """Draws an angled ergonomic grip with textured side panel, pommel cap, trigger guard & trigger."""
    for i in range(h):
        ox = -int(round(i * slant))
        gx0 = x + ox
        gx1 = x + w - 1 + ox
        c.hline(gx0, gx1, y + i, m["mid"])
        c.px(gx0, y + i, m["lt"])
        c.px(gx1, y + i, m["dk"])
        # Textured grip panel
        if 1 <= i <= h - 3 and w >= 5:
            c.hline(gx0 + 1, gx1 - 1, y + i, m["dk"] if i % 2 == 0 else m["mid"])
    # Pommel baseplate
    ox_end = -int(round((h - 1) * slant))
    c.hline(x + ox_end - 1, x + w + ox_end, y + h - 1, guard_m["dk"])
    c.hline(x + ox_end, x + w - 1 + ox_end, y + h - 1, guard_m["mid"])
    # Hollow trigger guard + curved trigger
    tg_x0 = x + w
    tg_x1 = x + w + 5
    tg_y1 = y + min(4, h - 2)
    c.hline(tg_x0 - 1, tg_x1, tg_y1, guard_m["dk"])
    c.vline(tg_x1, y, tg_y1, guard_m["mid"])
    c.px(tg_x1, y, guard_m["lt"])
    # Trigger blade
    c.px(tg_x0 + 2, y + 1, guard_m["lt"])
    c.px(tg_x0 + 1, y + 2, guard_m["mid"])


def _cylinder(c: PixelCanvas, x0: int, y0: int, w: int, h: int, m: dict) -> None:
    """Draws a fluted revolver cylinder with visible chambers and specular bands."""
    _shaded_bar(c, x0, y0, x0 + w - 1, y0 + h - 1, m, spec=True)
    # Fluted chamber grooves
    for fy in (y0 + 2, y0 + h // 2, y0 + h - 3):
        if y0 < fy < y0 + h - 1:
            c.hline(x0 + 1, x0 + w - 2, fy, m["dk2"])
            if fy - 1 > y0:
                c.hline(x0 + 1, x0 + w - 2, fy - 1, m["spec"])
    c.vline(x0, y0, y0 + h - 1, m["dk2"])
    c.vline(x0 + w - 1, y0, y0 + h - 1, m["dk2"])


def _scope(c: PixelCanvas, x0: int, y0: int, x1: int, y1: int, m: dict, lens_m: dict) -> None:
    """Draws a mounted optical scope with twin rings, contoured tube, and gleaming lens."""
    # Mounting rings
    c.vline(x0 + 3, y1 + 1, y1 + 2, m["dk2"])
    c.vline(x1 - 3, y1 + 1, y1 + 2, m["dk2"])
    c.px(x0 + 4, y1 + 1, m["mid"])
    c.px(x1 - 4, y1 + 1, m["mid"])
    # Main optical tube
    _shaded_bar(c, x0 + 2, y0 + 1, x1 - 2, y1, m, spec=True)
    # Eyepiece & objective bell
    _shaded_bar(c, x0, y0, x0 + 2, y1, m, spec=False)
    _shaded_bar(c, x1 - 3, y0, x1, y1 + 1, m, spec=True)
    # Glowing lens & specular glint
    c.vline(x1, y0 + 1, y1, lens_m["mid"])
    c.px(x1, y0 + 1, WHITE)
    c.px(x1 - 1, y0 + 1, lens_m["spec"])


def _magazine(c: PixelCanvas, x0: int, y0: int, w: int, h: int, m: dict, curve: float = 0.28) -> None:
    """Draws a ribbed magazine (curved or straight) with baseplate."""
    for i in range(h):
        ox = int(round((i * i) * curve * 0.08))
        c.hline(x0 + ox, x0 + w - 1 + ox, y0 + i, m["mid"])
        c.px(x0 + ox, y0 + i, m["lt"])
        c.px(x0 + w - 1 + ox, y0 + i, m["dk2"])
        if i % 3 == 1 and w >= 4:
            c.hline(x0 + 1 + ox, x0 + w - 2 + ox, y0 + i, m["dk"])
    ox_e = int(round(((h - 1) ** 2) * curve * 0.08))
    c.hline(x0 + ox_e - 1, x0 + w + ox_e, y0 + h - 1, m["dk2"])


def _energy_core(c: PixelCanvas, cx: float, cy: float, rx: float, ry: float, gl: dict, pulse: bool = False) -> None:
    """Draws a luminous multi-layered energy orb/core."""
    r_add = 0.6 if pulse else 0.0
    c.oval(cx, cy, rx + r_add, ry + r_add, gl["dk"])
    c.oval(cx, cy, max(1.0, rx * 0.78 + r_add * 0.6), max(1.0, ry * 0.78 + r_add * 0.6), gl["mid"])
    c.oval(cx - rx * 0.12, cy - ry * 0.12, max(0.8, rx * 0.52), max(0.8, ry * 0.52), gl["spec"])
    c.oval(cx - rx * 0.22, cy - ry * 0.22, max(0.6, rx * 0.28), max(0.6, ry * 0.28), WHITE)


def _faceted_gem(c: PixelCanvas, cx: int, cy: int, rx: int, ry: int, gl: dict) -> None:
    """Draws a crisp diamond/faceted crystal gem with distinct lit and shadow faces."""
    for dy in range(-ry, ry + 1):
        hw = int(round(rx * (1.0 - abs(dy) / max(1, ry + 0.3))))
        if hw < 0:
            continue
        for dx in range(-hw, hw + 1):
            if dx < 0 and dy <= 0:
                col = gl["spec"]
            elif dy < 0:
                col = gl["lt"]
            elif dx > 0 and dy > 0:
                col = gl["dk"]
            else:
                col = gl["mid"]
            c.px(cx + dx, cy + dy, col)
    c.px(cx - max(1, rx // 3), cy - max(1, ry // 3), WHITE)
    c.px(cx, cy - max(1, ry // 2), WHITE)


def _muzzle_brake(c: PixelCanvas, x0: int, y0: int, x1: int, y1: int, m: dict, glow: tuple | None = None) -> None:
    _shaded_bar(c, x0, y0, x1, y1, m, spec=True)
    for vx in range(x0 + 1, x1, 2):
        c.vline(vx, y0 + 1, y1 - 1, glow if glow is not None else m["dk2"])


def _rivets(c: PixelCanvas, pts: list[tuple[int, int]], hi: tuple, dk: tuple) -> None:
    for rx, ry in pts:
        c.px(rx, ry, hi)
        c.px(rx, ry + 1, dk)


def _draw_weapon_frame(wid: str, cat: str, c1_h: str, c2_h: str, gl_h: str, fi: int) -> Image.Image:
    is_tall = cat in ("melee", "magic")
    fw, fh = (64, 64) if is_tall else (64, 32)
    c = PixelCanvas(fw, fh)

    m1 = ramp(c1_h)
    m2 = ramp(c2_h)
    gl = ramp(gl_h)
    steel = ramp("#94A3B8")
    dark_steel = ramp("#334155")
    gold = ramp("#FBBF24")
    brass = ramp("#D97706")
    wood = ramp("#78350F")

    rec = -4 if fi == 1 else (-2 if fi == 2 else 0)
    kick_y = -2 if fi == 1 else (-1 if fi == 2 else 0)
    slide_back = -3 if fi == 1 else (-1 if fi == 2 else 0)

    # ==================== PISTOLS & REVOLVERS (64x32) ====================
    if wid == "aether_pistol":
        _ergo_grip(c, 16 + rec, 17 + kick_y, 6, 10, m2, dark_steel)
        # Lower frame & rail
        _shaded_bar(c, 15 + rec, 14 + kick_y, 44 + rec, 17 + kick_y, dark_steel, spec=False)
        # Blowback upper slide with serrations & Aether glow rail
        _shaded_bar(c, 14 + rec + slide_back, 8 + kick_y, 45 + rec + slide_back, 14 + kick_y, m1, spec=True, sheen=True)
        for sx in (17, 19, 21):
            c.vline(sx + rec + slide_back, 9 + kick_y, 13 + kick_y, m1["dk2"])
        # Ejection port
        c.rect(25 + rec + slide_back, 9 + kick_y, 30 + rec + slide_back, 11 + kick_y, dark_steel["dk2"])
        # Glowing Aether conduit along slide
        c.rect(24 + rec, 12 + kick_y, 40 + rec, 13 + kick_y, gl["dk"])
        c.hline(25 + rec, 39 + rec, 12 + kick_y, gl["spec"])
        c.px(30 + rec, 12 + kick_y, WHITE)
        # Sights & muzzle
        c.rect(16 + rec + slide_back, 6 + kick_y, 18 + rec + slide_back, 7 + kick_y, m1["lt"])
        c.rect(42 + rec + slide_back, 6 + kick_y, 44 + rec + slide_back, 7 + kick_y, gl["spec"])
        _shaded_bar(c, 45 + rec, 10 + kick_y, 48 + rec, 13 + kick_y, steel)

    elif wid == "crimson_revolver":
        _ergo_grip(c, 13 + rec, 17 + kick_y, 6, 10, m2, gold, slant=0.55)
        # Ornate crimson frame + brass hammer
        _shaded_bar(c, 17 + rec, 11 + kick_y, 33 + rec, 18 + kick_y, m1, spec=True)
        c.line(17 + rec, 11 + kick_y, 14 + rec, 7 + kick_y, gold["lt"])
        c.px(14 + rec, 7 + kick_y, WHITE)
        # Fluted golden cylinder
        _cylinder(c, 21 + rec, 10 + kick_y, 11, 8, gold)
        # Heavy ventilated crimson barrel + underlug
        _shaded_bar(c, 32 + rec, 9 + kick_y, 53 + rec, 14 + kick_y, m1, spec=True, sheen=True)
        _shaded_bar(c, 32 + rec, 14 + kick_y, 50 + rec, 16 + kick_y, dark_steel, spec=False)
        for vx in (36, 40, 44, 48):
            c.rect(vx + rec, 10 + kick_y, vx + 1 + rec, 11 + kick_y, gold["spec"])
        c.rect(50 + rec, 7 + kick_y, 52 + rec, 8 + kick_y, gold["spec"])

    elif wid == "viper_burst_pistol":
        _ergo_grip(c, 16 + rec, 17 + kick_y, 6, 10, m2, dark_steel)
        _shaded_bar(c, 15 + rec, 8 + kick_y, 44 + rec, 15 + kick_y, m1, spec=True, sheen=True)
        # Ribbed slide vents
        for sx in (18, 21, 24):
            c.vline(sx + rec, 9 + kick_y, 13 + kick_y, m1["dk2"])
        # Pressurized glowing glass venom ampoule underbarrel
        c.rect(25 + rec, 15 + kick_y, 41 + rec, 21 + kick_y, dark_steel["dk"])
        c.rect(27 + rec, 16 + kick_y, 39 + rec, 20 + kick_y, gl["mid"])
        c.hline(28 + rec, 38 + rec, 17 + kick_y, gl["spec"])
        c.hline(29 + rec, 35 + rec, 17 + kick_y, WHITE)
        # Bubbles in venom tube
        c.px(32 + rec, 19 + kick_y, gl["lt"])
        c.px(37 + rec, 18 + kick_y, WHITE)
        # Needle-fang suppressor barrel
        _shaded_bar(c, 44 + rec, 10 + kick_y, 55 + rec, 13 + kick_y, steel, spec=True)
        c.hline(52 + rec, 56 + rec, 11 + kick_y, WHITE)
        c.px(42 + rec, 7 + kick_y, gl["spec"])

    elif wid == "twin_sync_pistols":
        # Sculpted dual synchronized high-tech pistols (upper slightly forward, lower slightly back)
        for idx, (dx, dy, body_m) in enumerate(((4, -6, m1), (-2, 5, steel))):
            bx = 16 + rec + dx
            by = 12 + kick_y + dy
            _ergo_grip(c, bx, by + 5, 5, 7, m2, dark_steel, slant=0.4)
            _shaded_bar(c, bx - 1, by, bx + 26, by + 5, body_m, spec=True, sheen=(idx == 0))
            c.hline(bx + 7, bx + 22, by + 2, gl["spec"])
            c.px(bx + 12, by + 2, WHITE)
            c.px(bx + 24, by - 1, gl["lt"])
            _shaded_bar(c, bx + 26, by + 1, bx + 29, by + 4, dark_steel)

    elif wid == "ricochet_magnum":
        _ergo_grip(c, 12 + rec, 17 + kick_y, 6, 10, m2, brass, slant=0.52)
        _shaded_bar(c, 16 + rec, 11 + kick_y, 31 + rec, 17 + kick_y, m1, spec=True)
        _cylinder(c, 19 + rec, 10 + kick_y, 11, 8, gold)
        # Long mirror-chrome heavy barrel with bright specular strip
        _shaded_bar(c, 30 + rec, 8 + kick_y, 52 + rec, 15 + kick_y, m1, spec=True, sheen=True)
        c.hline(31 + rec, 51 + rec, 9 + kick_y, WHITE)
        # Angled golden deflection compensator
        for k in range(6):
            c.vline(52 + k + rec, 8 + k // 2 + kick_y, 15 - k // 3 + kick_y, gold["lt"] if k < 4 else gold["spec"])
        c.line(52 + rec, 8 + kick_y, 57 + rec, 12 + kick_y, WHITE)
        c.px(16 + rec, 8 + kick_y, gold["spec"])

    elif wid == "marksman_handcannon":
        _ergo_grip(c, 13 + rec, 18 + kick_y, 6, 10, m2, steel, slant=0.48)
        _shaded_bar(c, 15 + rec, 11 + kick_y, 54 + rec, 17 + kick_y, m1, spec=True, sheen=True)
        _shaded_bar(c, 19 + rec, 17 + kick_y, 44 + rec, 19 + kick_y, steel, spec=False)
        # Mounted precision scope on top rail
        _scope(c, 22 + rec, 4 + kick_y, 40 + rec, 8 + kick_y, steel, gl)
        _muzzle_brake(c, 54 + rec, 10 + kick_y, 58 + rec, 16 + kick_y, steel, gl["spec"])
        _rivets(c, [(21 + rec, 13 + kick_y), (32 + rec, 13 + kick_y), (45 + rec, 13 + kick_y)], WHITE, m1["dk2"])

    elif wid == "frostbite_duelist":
        _ergo_grip(c, 14 + rec, 17 + kick_y, 6, 10, m2, m1, slant=0.5)
        _shaded_bar(c, 18 + rec, 9 + kick_y, 44 + rec, 17 + kick_y, m1, spec=True, sheen=True)
        # Silver filigree & frost core
        c.hline(20 + rec, 42 + rec, 10 + kick_y, WHITE)
        _faceted_gem(c, 28 + rec, 13 + kick_y, 4, 3, gl)
        # Triple crystalline icicle emitter prongs
        for py_o, plen in ((8, 12), (13, 15), (18, 11)):
            c.hline(44 + rec, 44 + plen + rec, py_o + kick_y, gl["lt"])
            c.hline(45 + rec, 43 + plen + rec, py_o - 1 + kick_y, WHITE if py_o == 13 else gl["spec"])
            c.hline(44 + rec, 42 + plen + rec, py_o + 1 + kick_y, m1["dk"])

    elif wid == "seraph_judgement":
        _ergo_grip(c, 13 + rec, 17 + kick_y, 6, 10, ramp("#E2E8F0"), gold, slant=0.5)
        _shaded_bar(c, 17 + rec, 10 + kick_y, 52 + rec, 17 + kick_y, m1, spec=True, sheen=True)
        # Ivory inlay & radiant halo chamber
        _cylinder(c, 21 + rec, 10 + kick_y, 10, 7, ramp("#FEF3C7"))
        c.hline(32 + rec, 50 + rec, 13 + kick_y, WHITE)
        c.hline(33 + rec, 49 + rec, 14 + kick_y, gl["spec"])
        # Sculpted angelic wing crest swept back above receiver
        for w_i in range(4):
            c.line(22 + w_i * 2 + rec, 10 + kick_y, 13 + w_i * 2 + rec, 3 + w_i + kick_y, WHITE if w_i < 2 else gl["spec"])
        _muzzle_brake(c, 52 + rec, 9 + kick_y, 56 + rec, 17 + kick_y, gold, WHITE)

    # ==================== RIFLES & SNIPERS (64x32) ====================
    elif wid == "assault_carbine":
        _wood_stock(c, 4 + rec, 13 + kick_y, 16 + rec, 22 + kick_y, m2)
        _ergo_grip(c, 17 + rec, 18 + kick_y, 5, 9, dark_steel, steel)
        # Upper & lower receiver
        _shaded_bar(c, 16 + rec, 10 + kick_y, 44 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        c.hline(17 + rec, 43 + rec, 14 + kick_y, m1["dk2"])  # receiver seam
        # Curved ribbed magazine
        _magazine(c, 29 + rec, 18 + kick_y, 6, 10, dark_steel, curve=0.35)
        # Vented handguard
        for vx in (35, 38, 41):
            c.vline(vx + rec, 11 + kick_y, 13 + kick_y, m1["dk2"])
        # Holographic sight
        _shaded_bar(c, 22 + rec, 6 + kick_y, 32 + rec, 9 + kick_y, dark_steel)
        c.rect(25 + rec, 7 + kick_y, 29 + rec, 8 + kick_y, gl["mid"])
        c.px(28 + rec, 7 + kick_y, WHITE)
        # Barrel & flash hider
        _shaded_bar(c, 44 + rec, 11 + kick_y, 57 + rec, 15 + kick_y, steel, spec=True)
        _muzzle_brake(c, 56 + rec, 10 + kick_y, 60 + rec, 16 + kick_y, dark_steel)

    elif wid == "needle_smg":
        # Compact bullpup dart SMG with forward vertical grip & long needle suppressor
        _shaded_bar(c, 11 + rec, 10 + kick_y, 39 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        _ergo_grip(c, 15 + rec, 18 + kick_y, 5, 9, m2, steel)
        # Forward tactical grip
        _shaded_bar(c, 31 + rec, 18 + kick_y, 35 + rec, 26 + kick_y, m2, spec=False)
        # Top picatinny rail & reflex dot
        c.hline(14 + rec, 37 + rec, 9 + kick_y, steel["lt"])
        c.rect(22 + rec, 7 + kick_y, 27 + rec, 9 + kick_y, dark_steel["mid"])
        c.px(26 + rec, 8 + kick_y, gl["spec"])
        # Long razor needle suppressor
        _shaded_bar(c, 39 + rec, 12 + kick_y, 59 + rec, 15 + kick_y, steel, spec=True)
        c.hline(40 + rec, 58 + rec, 12 + kick_y, WHITE)
        _rivets(c, [(16 + rec, 12 + kick_y), (28 + rec, 12 + kick_y), (36 + rec, 12 + kick_y)], WHITE, m1["dk2"])

    elif wid == "arcane_pulse_carbine":
        _wood_stock(c, 5 + rec, 12 + kick_y, 18 + rec, 22 + kick_y, m2)
        _ergo_grip(c, 19 + rec, 18 + kick_y, 5, 9, m2, m1)
        _shaded_bar(c, 18 + rec, 9 + kick_y, 50 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        # Recessed floating arcane crystal core inside receiver
        c.rect(27 + rec, 10 + kick_y, 37 + rec, 17 + kick_y, m2["dk2"])
        _energy_core(c, 32 + rec, 13.5 + kick_y, 4.2, 3.2, gl, pulse=(fi == 1))
        # Twin rune-etched barrel rails
        _shaded_bar(c, 50 + rec, 10 + kick_y, 59 + rec, 12 + kick_y, gl)
        _shaded_bar(c, 50 + rec, 15 + kick_y, 59 + rec, 17 + kick_y, m1)
        c.hline(50 + rec, 58 + rec, 13 + kick_y, WHITE if fi == 1 else gl["spec"])

    elif wid == "triple_pulse_rifle":
        _wood_stock(c, 5 + rec, 12 + kick_y, 19 + rec, 21 + kick_y, m1)
        _ergo_grip(c, 18 + rec, 18 + kick_y, 5, 9, m2, steel)
        _shaded_bar(c, 18 + rec, 9 + kick_y, 49 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        # 3-burst charge LEDs on side
        for idx, lx in enumerate((25, 29, 33)):
            lit = (fi == 0 or idx <= fi)
            c.rect(lx + rec, 12 + kick_y, lx + 2 + rec, 14 + kick_y, WHITE if (fi == 1 and lit) else (gl["spec"] if lit else dark_steel["dk"]))
        _scope(c, 22 + rec, 5 + kick_y, 35 + rec, 8 + kick_y, dark_steel, gl)
        _shaded_bar(c, 49 + rec, 11 + kick_y, 59 + rec, 16 + kick_y, steel, spec=True)
        c.hline(40 + rec, 58 + rec, 13 + kick_y, gl["spec"])

    elif wid == "hellfire_rifle":
        _wood_stock(c, 5 + rec, 13 + kick_y, 17 + rec, 22 + kick_y, m2)
        _ergo_grip(c, 18 + rec, 18 + kick_y, 5, 9, m2, m1)
        _shaded_bar(c, 17 + rec, 9 + kick_y, 50 + rec, 19 + kick_y, m1, spec=True, sheen=True)
        # Jagged volcanic heat vents glowing molten orange
        for vx in (23, 28, 33, 38, 43):
            c.rect(vx + rec, 11 + kick_y, vx + 2 + rec, 16 + kick_y, gl["mid"])
            c.vline(vx + 1 + rec, 12 + kick_y, 15 + kick_y, WHITE if fi == 1 else gl["spec"])
        _magazine(c, 29 + rec, 19 + kick_y, 7, 9, gl, curve=0.25)
        # Heavy jagged muzzle crown
        _muzzle_brake(c, 50 + rec, 9 + kick_y, 59 + rec, 18 + kick_y, m1, gl["spec"])

    elif wid == "aurora_sniper":
        _wood_stock(c, 2 + rec, 13 + kick_y, 16 + rec, 22 + kick_y, m2)
        _ergo_grip(c, 16 + rec, 18 + kick_y, 5, 9, dark_steel, steel)
        _shaded_bar(c, 15 + rec, 11 + kick_y, 41 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        _magazine(c, 27 + rec, 18 + kick_y, 6, 7, dark_steel, curve=0.0)
        # Long precision fluted barrel + compensator
        _shaded_bar(c, 41 + rec, 12 + kick_y, 59 + rec, 15 + kick_y, steel, spec=True)
        c.hline(42 + rec, 58 + rec, 12 + kick_y, WHITE)
        _muzzle_brake(c, 58 + rec, 11 + kick_y, 61 + rec, 16 + kick_y, dark_steel)
        # Long sniper optic
        _scope(c, 19 + rec, 4 + kick_y, 40 + rec, 9 + kick_y, steel, gl)
        # Folded bipod under forend
        c.hline(34 + rec, 46 + rec, 18 + kick_y, dark_steel["lt"])

    elif wid == "cobalt_railgun":
        _wood_stock(c, 4 + rec, 12, 18 + rec, 22, m2)
        _ergo_grip(c, 18 + rec, 18, 5, 9, m2, steel)
        _shaded_bar(c, 17 + rec, 10, 32 + rec, 20, m2, spec=True)
        # Twin parallel magnetic accelerator rails with glowing plasma channel between them
        _shaded_bar(c, 28 + rec, 7, 59 + rec, 12, m1, spec=True, sheen=True)
        _shaded_bar(c, 28 + rec, 18, 59 + rec, 23, m1, spec=True)
        # Central electromagnetic plasma rail
        c.rect(31 + rec, 13, 58 + rec, 17, gl["dk"])
        c.hline(32 + rec, 58 + rec, 15, WHITE if fi % 2 == 1 else gl["spec"])
        for cx_r in (36, 44, 52):
            c.vline(cx_r + rec, 12, 18, gl["lt"])

    elif wid == "gauss_lancer":
        _wood_stock(c, 3 + rec, 13, 17 + rec, 22, m2)
        _ergo_grip(c, 17 + rec, 18, 5, 9, dark_steel, steel)
        _shaded_bar(c, 16 + rec, 11, 59 + rec, 18, m1, spec=True, sheen=True)
        # 4 glowing magnetic induction coil rings
        for rx_c in (27, 35, 43, 51):
            _shaded_bar(c, rx_c + rec, 7, rx_c + 3 + rec, 22, gl if fi % 2 == 1 else steel, spec=True)
            c.vline(rx_c + 1 + rec, 8, 21, WHITE if fi == 1 else gl["spec"])
        c.hline(20 + rec, 59 + rec, 14, WHITE)

    elif wid == "void_sniper":
        _wood_stock(c, 2 + rec, 13 + kick_y, 16 + rec, 22 + kick_y, m2)
        _ergo_grip(c, 16 + rec, 18 + kick_y, 5, 9, m2, m1)
        _shaded_bar(c, 15 + rec, 11 + kick_y, 44 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        # Sleek dark void barrel with glowing violet veins
        _shaded_bar(c, 44 + rec, 12 + kick_y, 60 + rec, 15 + kick_y, m2, spec=True)
        c.hline(44 + rec, 60 + rec, 13 + kick_y, gl["spec"])
        # Crescent eclipse ring scope + glowing abyssal eye
        c.ring(29 + rec, 7 + kick_y, 4.5, 4.0, gl["spec"], 1.5)
        c.oval(29 + rec, 7 + kick_y, 2.2, 2.2, OUTLINE_DARK)
        c.px(29 + rec, 7 + kick_y, WHITE)
        _energy_core(c, 29 + rec, 14.5 + kick_y, 2.5, 2.0, gl, pulse=(fi == 1))

    # ==================== SHOTGUNS (64x32) ====================
    elif wid == "double_shotgun":
        _wood_stock(c, 4 + rec, 15 + kick_y, 20 + rec, 24 + kick_y, m2)
        # Brass break-action hinge receiver
        _shaded_bar(c, 19 + rec, 12 + kick_y, 27 + rec, 19 + kick_y, brass, spec=True)
        # Twin stacked steel barrels
        _shaded_bar(c, 26 + rec, 9 + kick_y, 56 + rec, 13 + kick_y, m1, spec=True, sheen=True)
        _shaded_bar(c, 26 + rec, 14 + kick_y, 56 + rec, 17 + kick_y, steel, spec=False)
        # Carved wooden pump forend
        _shaded_bar(c, 29 + rec, 17 + kick_y, 44 + rec, 21 + kick_y, m2, spec=True)
        for rx in (32, 35, 38, 41):
            c.vline(rx + rec, 18 + kick_y, 20 + kick_y, m2["dk2"])
        c.px(55 + rec, 8 + kick_y, gold["spec"])

    elif wid == "thunder_blunderbuss":
        _wood_stock(c, 4 + rec, 15 + kick_y, 20 + rec, 25 + kick_y, m2)
        _shaded_bar(c, 19 + rec, 11 + kick_y, 44 + rec, 19 + kick_y, m1, spec=True, sheen=True)
        # Reinforced iron bands
        for bx in (25, 34, 42):
            c.rect(bx + rec, 11 + kick_y, bx + 2 + rec, 19 + kick_y, dark_steel["mid"])
            c.px(bx + 1 + rec, 12 + kick_y, WHITE)
        # Wide flared brass trumpet muzzle bell
        for bx in range(44, 57):
            flare = int((bx - 43) * 0.55)
            y_t = max(3, 11 - flare + kick_y)
            y_b = min(28, 19 + flare + kick_y)
            c.vline(bx + rec, y_t, y_b, gold["mid"] if bx < 54 else gl["spec"])
            c.px(bx + rec, y_t, WHITE if bx >= 52 else gold["spec"])
            c.px(bx + rec, y_b, m1["dk2"])

    elif wid == "cryo_shotgun":
        _wood_stock(c, 6 + rec, 14 + kick_y, 20 + rec, 23 + kick_y, m2)
        _shaded_bar(c, 19 + rec, 10 + kick_y, 52 + rec, 20 + kick_y, m1, spec=True, sheen=True)
        # Cryo coolant tube glowing ice-cyan
        c.rect(24 + rec, 14 + kick_y, 48 + rec, 17 + kick_y, gl["mid"])
        c.hline(25 + rec, 47 + rec, 15 + kick_y, WHITE)
        # Jagged frost crystal dorsal spikes
        for cx_f in (25, 33, 41):
            c.line(cx_f + rec, 10 + kick_y, cx_f + 4 + rec, 4 + kick_y, WHITE)
            c.line(cx_f + 1 + rec, 10 + kick_y, cx_f + 5 + rec, 5 + kick_y, gl["lt"])
            c.line(cx_f + 2 + rec, 10 + kick_y, cx_f + 4 + rec, 7 + kick_y, m1["mid"])

    elif wid == "prism_shatter_shotgun":
        _wood_stock(c, 6 + rec, 14 + kick_y, 20 + rec, 23 + kick_y, m2)
        _shaded_bar(c, 19 + rec, 8 + kick_y, 49 + rec, 22 + kick_y, m1, spec=True, sheen=True)
        # Tri-bore crystalline emitter channels
        for py_b in (10, 14, 18):
            _shaded_bar(c, 26 + rec, py_b + kick_y, 55 + rec, py_b + 2 + kick_y, gl, spec=True)
            c.hline(30 + rec, 54 + rec, py_b + kick_y, WHITE)

    elif wid == "plague_spreader":
        _wood_stock(c, 6 + rec, 15 + kick_y, 20 + rec, 24 + kick_y, m2)
        _shaded_bar(c, 19 + rec, 12 + kick_y, 52 + rec, 22 + kick_y, m1, spec=True)
        # Bulbous glass bio-acid spore canister mounted on top
        c.oval(33 + rec, 9 + kick_y, 9.0, 5.5, dark_steel["dk"])
        c.oval(33 + rec, 9 + kick_y, 7.5, 4.2, gl["mid"])
        c.oval(31 + rec, 7 + kick_y, 3.5, 1.8, gl["spec"])
        c.hline(29 + rec, 34 + rec, 6 + kick_y, WHITE)
        # Spore nozzle
        _muzzle_brake(c, 52 + rec, 11 + kick_y, 57 + rec, 23 + kick_y, dark_steel, gl["spec"])

    elif wid == "magma_slug_shotgun":
        _wood_stock(c, 5 + rec, 14 + kick_y, 18 + rec, 24 + kick_y, m2)
        _shaded_bar(c, 17 + rec, 8 + kick_y, 54 + rec, 22 + kick_y, m1, spec=True, sheen=True)
        # Volcanic furnace grate glowing with molten magma
        c.rect(23 + rec, 11 + kick_y, 47 + rec, 19 + kick_y, gl["mid"])
        c.rect(25 + rec, 13 + kick_y, 45 + rec, 17 + kick_y, gl["spec"])
        c.hline(27 + rec, 43 + rec, 15 + kick_y, WHITE)
        for gx in (28, 34, 40):
            c.vline(gx + rec, 11 + kick_y, 19 + kick_y, m2["dk2"])
        _muzzle_brake(c, 54 + rec, 9 + kick_y, 58 + rec, 21 + kick_y, dark_steel, gl["spec"])

    # ==================== HEAVY & ENERGY (64x32) ====================
    elif wid == "tempest_smg":
        _shaded_bar(c, 13 + rec, 9 + kick_y, 42 + rec, 18 + kick_y, m1, spec=True, sheen=True)
        _ergo_grip(c, 16 + rec, 18 + kick_y, 5, 9, m2, steel)
        # Extended neon-accented high-capacity magazine
        _magazine(c, 30 + rec, 18 + kick_y, 6, 11, gl, curve=0.18)
        # Barrel shroud with cooling holes
        _shaded_bar(c, 42 + rec, 11 + kick_y, 52 + rec, 16 + kick_y, steel, spec=True)
        for hx in (44, 47, 50):
            c.px(hx + rec, 13 + kick_y, dark_steel["dk2"])
        c.hline(17 + rec, 39 + rec, 12 + kick_y, gl["spec"])

    elif wid == "siege_autocannon":
        # Heavy armored chassis + box ammo drum + brass shell belt + massive muzzle brake
        _shaded_bar(c, 4 + rec, 10 + kick_y, 38 + rec, 21 + kick_y, m1, spec=True, sheen=True)
        # Carry handle
        c.hline(12 + rec, 28 + rec, 6 + kick_y, steel["lt"])
        c.vline(12 + rec, 6 + kick_y, 10 + kick_y, steel["mid"])
        c.vline(28 + rec, 6 + kick_y, 10 + kick_y, steel["mid"])
        # Box ammo magazine with brass feed
        _shaded_bar(c, 20 + rec, 21 + kick_y, 33 + rec, 29 + kick_y, m2, spec=False)
        for bx in (22, 25, 28, 31):
            c.vline(bx + rec, 21 + kick_y, 24 + kick_y, gold["spec"])
        # Heavy reinforced barrel + slotted brake
        _shaded_bar(c, 38 + rec, 12 + kick_y, 54 + rec, 18 + kick_y, steel, spec=True)
        _muzzle_brake(c, 54 + rec, 9 + kick_y, 60 + rec, 21 + kick_y, gold, dark_steel["dk2"])

    elif wid == "vulcan_minigun":
        # Heavy rotary housing + chainsaw top handle + under-drum + 6 rotating barrels
        _shaded_bar(c, 6 + rec, 9, 28 + rec, 23, m1, spec=True, sheen=True)
        # Top chainsaw carry handle
        c.hline(10 + rec, 26 + rec, 4, steel["lt"])
        c.hline(10 + rec, 26 + rec, 5, steel["dk"])
        c.vline(10 + rec, 4, 9, steel["mid"])
        c.vline(26 + rec, 4, 9, steel["mid"])
        # Underbarrel ammo drum
        _shaded_bar(c, 14 + rec, 23, 27 + rec, 29, m2, spec=False)
        # 4 visible rotary barrels cycling highlight on fire frames
        for idx, by in enumerate((10, 14, 18, 21)):
            lit = ((idx + fi) % 3 == 0)
            b_m = gl if (fi == 1 and lit) else (steel if lit else dark_steel)
            _shaded_bar(c, 28 + rec, by, 58 + rec, by + 2, b_m, spec=lit)
        # Barrel stabilizer clamps
        for cx_c in (39, 51):
            _shaded_bar(c, cx_c + rec, 9, cx_c + 3 + rec, 24, brass, spec=True)

    elif wid == "plasma_blaster":
        _ergo_grip(c, 14 + rec, 18, 5, 9, m2, m1)
        _shaded_bar(c, 12 + rec, 10, 46 + rec, 21, m1, spec=True, sheen=True)
        # Large glowing violet plasma containment orb
        c.oval(30 + rec, 15.5, 8.5, 6.2, m2["dk2"])
        _energy_core(c, 30 + rec, 15.5, 7.0, 5.0, gl, pulse=(fi % 2 == 1))
        # Twin containment emitter forks
        _shaded_bar(c, 45 + rec, 9, 56 + rec, 13, m1, spec=True)
        _shaded_bar(c, 45 + rec, 18, 56 + rec, 22, m1, spec=True)
        c.hline(46 + rec, 55 + rec, 15, gl["spec"] if fi % 2 == 1 else gl["mid"])

    elif wid == "prismatic_beam":
        _ergo_grip(c, 13 + rec, 18, 5, 9, m2, m1)
        _shaded_bar(c, 10 + rec, 10, 41 + rec, 20, m1, spec=True, sheen=True)
        c.hline(14 + rec, 38 + rec, 15, gl["spec"])
        # Large faceted crystal focusing prism at muzzle
        _faceted_gem(c, 49 + rec, 15, 9, 9, gl)

    elif wid == "tesla_arc_cannon":
        _ergo_grip(c, 13 + rec, 18, 5, 9, dark_steel, brass)
        _shaded_bar(c, 9 + rec, 9, 42 + rec, 22, m1, spec=True, sheen=True)
        # 4 copper-wound Tesla induction coils
        for cx_t in (16, 23, 30, 37):
            _shaded_bar(c, cx_t + rec, 7, cx_t + 3 + rec, 24, brass, spec=True)
        # Twin arc emitter prongs + crackling lightning sphere
        _shaded_bar(c, 42 + rec, 7, 56 + rec, 10, gl, spec=True)
        _shaded_bar(c, 42 + rec, 21, 56 + rec, 24, gl, spec=True)
        _energy_core(c, 50 + rec, 15.5, 4.5, 4.5, gl, pulse=(fi % 2 == 0))

    elif wid == "photon_cannon":
        _shaded_bar(c, 6 + rec, 7, 49 + rec, 24, m1, spec=True, sheen=True)
        # Recessed golden photon core channel
        c.rect(14 + rec, 11, 46 + rec, 20, m2["dk2"])
        c.rect(16 + rec, 12, 45 + rec, 19, gl["mid"])
        c.hline(17 + rec, 48 + rec, 15, WHITE)
        c.hline(17 + rec, 48 + rec, 16, gl["spec"])
        # Heavy focusing collar
        _shaded_bar(c, 48 + rec, 5, 57 + rec, 26, m2, spec=True)
        c.vline(52 + rec, 6, 25, gold["spec"])

    elif wid == "omega_sun_buster":
        # Mythic golden-crimson solar cannon cradling a miniature blazing sun!
        _shaded_bar(c, 4 + rec, 7, 40 + rec, 24, m2, spec=True, sheen=True)
        _shaded_bar(c, 8 + rec, 9, 38 + rec, 13, m1, spec=True)
        # Swept golden solar wings framing the mini-sun
        for k in range(3):
            c.line(37 + rec, 7 + k, 56 + rec, 2 + k, gold["spec"] if k == 0 else gold["mid"])
            c.line(37 + rec, 24 - k, 56 + rec, 29 - k, gold["lt"] if k == 0 else gold["dk"])
        _energy_core(c, 49 + rec, 15.5, 8.2, 8.2, gl, pulse=(fi % 2 == 1))

    elif wid == "demolisher_gl":
        _wood_stock(c, 5 + rec, 14 + kick_y, 18 + rec, 23 + kick_y, m2)
        _ergo_grip(c, 18 + rec, 18 + kick_y, 5, 9, dark_steel, m1)
        # Revolving 6-shot grenade drum cylinder
        _cylinder(c, 21 + rec, 8 + kick_y, 16, 15, m1)
        # Wide heavy grenade launcher barrel
        _shaded_bar(c, 37 + rec, 10 + kick_y, 56 + rec, 21 + kick_y, steel, spec=True, sheen=True)
        c.rect(40 + rec, 11 + kick_y, 53 + rec, 12 + kick_y, gl["spec"])

    elif wid == "sticky_cluster_launcher":
        _shaded_bar(c, 8 + rec, 13 + kick_y, 49 + rec, 24 + kick_y, m1, spec=True, sheen=True)
        # Industrial hazard stripes
        for sx in (14, 22, 30, 38):
            c.line(sx + rec, 14 + kick_y, sx + 3 + rec, 23 + kick_y, dark_steel["dk2"])
        # Top sticky-bomb hopper with glowing bomb visible
        _shaded_bar(c, 22 + rec, 5 + kick_y, 38 + rec, 13 + kick_y, dark_steel, spec=True)
        _energy_core(c, 30 + rec, 8 + kick_y, 4.5, 3.2, gl, pulse=(fi % 2 == 1))
        _muzzle_brake(c, 49 + rec, 11 + kick_y, 57 + rec, 26 + kick_y, gold, dark_steel["dk2"])

    elif wid == "core_rocket":
        # Heavy shoulder-fired rocket launcher with exhaust cone & glowing warhead sight
        _shaded_bar(c, 4 + rec, 8 + kick_y, 52 + rec, 23 + kick_y, m1, spec=True, sheen=True)
        _shaded_bar(c, 2 + rec, 6 + kick_y, 7 + rec, 25 + kick_y, dark_steel, spec=False)  # back exhaust bell
        _shaded_bar(c, 50 + rec, 6 + kick_y, 58 + rec, 25 + kick_y, gold, spec=True)        # front blast collar
        _energy_core(c, 30 + rec, 15.5 + kick_y, 6.0, 4.5, gl, pulse=(fi == 1))
        _ergo_grip(c, 22 + rec, 23 + kick_y, 5, 6, dark_steel, steel)

    elif wid == "gravity_mortar":
        # Legendary Singularity Mortar cradling a dark purple event-horizon black hole
        _shaded_bar(c, 6 + rec, 8, 42 + rec, 24, m1, spec=True, sheen=True)
        c.hline(10 + rec, 39 + rec, 11, gl["spec"])
        c.hline(10 + rec, 39 + rec, 20, gl["mid"])
        # Glowing accretion halo + pitch-black singularity sphere
        c.ring(49 + rec, 16, 9.2, 9.2, gl["spec"], 2.2)
        c.ring(49 + rec, 16, 7.2, 7.2, gl["mid"], 1.5)
        c.oval(49 + rec, 16, 5.6, 5.6, OUTLINE_DARK)
        c.px(47 + rec, 14, WHITE)
        c.px(52 + rec, 18, gl["spec"])

    # ==================== MAGIC (64x64) ====================
    elif wid == "venom_wand":
        cy = 32
        # Gnarled wooden wand shaft with leather wrap
        for i in range(38):
            wx = 10 + i + rec
            wy = cy + 8 - int(round(i * 0.42))
            c.rect(wx, wy - 1, wx + 1, wy + 2, m2["mid"])
            c.px(wx, wy - 1, m2["lt"])
            c.px(wx, wy + 2, m2["dk2"])
            if 10 <= i <= 18 and i % 3 == 0:
                c.vline(wx, wy - 1, wy + 2, m1["dk"])
        # Glowing emerald venom orb in wooden prongs
        _energy_core(c, 50 + rec, cy - 9, 6.5, 6.5, gl, pulse=(fi % 2 == 1))
        c.ring(50 + rec, cy - 9, 7.2, 7.2, m1["lt"], 1.4)

    elif wid == "starlight_staff":
        cy = 32
        _shaded_bar(c, 6 + rec, cy - 2, 41 + rec, cy + 2, m2, spec=True)
        # Golden grip ferrule & crescent moon finial
        _shaded_bar(c, 16 + rec, cy - 3, 24 + rec, cy + 3, gold, spec=True)
        c.ring(47 + rec, cy, 10.5, 10.5, gold["mid"], 3.0)
        c.ring(47 + rec, cy, 9.5, 9.5, gold["spec"], 1.2)
        # Floating starlight crystal in center
        _faceted_gem(c, 48 + rec, cy, 5, 5, gl)
        if fi % 2 == 1:
            c.px(48 + rec, cy - 7, WHITE)
            c.px(48 + rec, cy + 7, WHITE)

    elif wid == "flame_grimoire":
        cy = 32
        # Leather-bound open grimoire with gilded brass corners & inked cream pages
        _shaded_bar(c, 14 + rec, cy - 13, 42 + rec, cy + 13, m1, spec=True)
        c.box_outline(14 + rec, cy - 13, 42 + rec, cy + 13, gold["mid"])
        c.rect(18 + rec, cy - 10, 38 + rec, cy + 10, hex_rgba("#FEF3C7"))
        c.vline(28 + rec, cy - 11, cy + 11, m2["dk"])
        # Inked rune lines on pages
        for ly in range(cy - 7, cy + 8, 3):
            c.hline(20 + rec, 26 + rec, ly, m2["mid"])
            c.hline(30 + rec, 36 + rec, ly, m2["mid"])
        # Hovering living fireball above open tome
        fy_off = -2 if fi % 2 == 1 else 0
        _energy_core(c, 47 + rec, cy + fy_off, 7.0, 7.0, gl, pulse=(fi == 1))

    elif wid == "astral_tempest_orb":
        cy = 32 + (-2 if fi % 2 == 1 else 0)
        # Tilted twin golden astrolabe gyroscope rings + luminous arcane core
        c.ring(36 + rec, cy, 15.5, 8.0, gold["mid"], 2.4)
        c.ring(36 + rec, cy, 8.0, 15.5, gold["lt"], 2.0)
        _energy_core(c, 36 + rec, cy, 9.5, 9.5, gl, pulse=(fi == 1))

    elif wid == "storm_scepter":
        cy = 32
        _shaded_bar(c, 8 + rec, cy - 2, 41 + rec, cy + 2, m2, spec=True)
        _shaded_bar(c, 37 + rec, cy - 4, 42 + rec, cy + 4, gold, spec=True)
        # Twin lightning tuning-fork prongs
        for k in range(3):
            c.line(41 + rec, cy - 2 - k, 55 + rec, cy - 10 - k, m1["lt"] if k == 0 else m1["mid"])
            c.line(41 + rec, cy + 2 + k, 55 + rec, cy + 10 + k, m1["mid"] if k == 0 else m1["dk"])
        _energy_core(c, 49 + rec, cy, 5.2, 5.2, gl, pulse=(fi % 2 == 0))
        # Crackling spark between tips
        c.line(54 + rec, cy - 9, 51 + rec + (fi % 2) * 3, cy, WHITE)
        c.line(51 + rec + (fi % 2) * 3, cy, 54 + rec, cy + 9, gl["spec"])

    elif wid == "necromancer_skull_tome":
        cy = 32
        _shaded_bar(c, 14 + rec, cy - 14, 42 + rec, cy + 14, m1, spec=True)
        c.box_outline(14 + rec, cy - 14, 42 + rec, cy + 14, gl["lt"])
        # Embossed pixel skull on cover
        c.oval(28 + rec, cy - 2, 6.5, 5.8, WHITE)
        c.rect(24 + rec, cy + 3, 32 + rec, cy + 6, ramp("#E2E8F0")["mid"])
        c.oval(25 + rec, cy - 2, 1.8, 1.8, OUTLINE_DARK)
        c.oval(31 + rec, cy - 2, 1.8, 1.8, OUTLINE_DARK)
        c.px(28 + rec, cy + 1, OUTLINE_DARK)
        # Orbiting spectral soul wisp
        _energy_core(c, 49 + rec, cy + (-4 if fi % 2 == 0 else 4), 5.0, 5.0, gl, pulse=(fi == 1))

    elif wid == "sanctified_rod":
        cy = 32
        _shaded_bar(c, 8 + rec, cy - 2, 46 + rec, cy + 2, m1, spec=True, sheen=True)
        # Radiant Sun-Cross finial
        _shaded_bar(c, 40 + rec, cy - 12, 44 + rec, cy + 12, m1, spec=True)
        c.ring(44 + rec, cy, 10.0, 10.0, gl["spec"], 2.2)
        _energy_core(c, 44 + rec, cy, 5.5, 5.5, gl, pulse=(fi % 2 == 1))

    elif wid == "chaos_archmage_staff":
        cy = 32
        _shaded_bar(c, 6 + rec, cy - 2, 40 + rec, cy + 2, m1, spec=True, sheen=True)
        _shaded_bar(c, 35 + rec, cy - 4, 40 + rec, cy + 4, gold, spec=True)
        # Golden trident branches holding Fire, Ice & Lightning faceted gems
        for k in range(2):
            c.line(39 + rec, cy - k, 50 + rec, cy - 12 - k, gold["lt"])
            c.line(39 + rec, cy + k, 50 + rec, cy + 12 + k, gold["mid"])
        _faceted_gem(c, 53 + rec, cy - 12, 5, 5, ramp("#F97316"))
        _faceted_gem(c, 56 + rec, cy, 6, 5, ramp("#38BDF8"))
        _faceted_gem(c, 53 + rec, cy + 12, 5, 5, ramp("#FDE047"))

    # ==================== MELEE (64x64) ====================
    elif wid == "iron_saber":
        sw = -6 if fi == 1 else (6 if fi == 2 else 0)
        cy = 32 + sw
        # Pommel, diamond-wrapped grip, sculpted golden crossguard
        c.oval(10, cy, 3.0, 3.0, gold["lt"])
        _shaded_bar(c, 12, cy - 2, 22, cy + 2, m2, spec=False)
        for gx in (14, 17, 20):
            c.vline(gx, cy - 2, cy + 2, m2["dk2"])
        _shaded_bar(c, 22, cy - 10, 26, cy + 10, gold, spec=True)
        # Broad tapered steel blade with fuller groove & razor white top edge
        _shaded_bar(c, 26, cy - 4, 53, cy + 4, m1, spec=True, sheen=True)
        c.hline(26, 55, cy - 4, WHITE)
        c.hline(27, 50, cy, steel["dk"])  # fuller groove
        # Tapered point
        for k in range(6):
            c.vline(53 + k, cy - 4 + k // 2, cy + 4 - k // 2, WHITE if k >= 3 else m1["lt"])

    elif wid == "wind_katana":
        sw = -7 if fi == 1 else (6 if fi == 2 else 0)
        cy = 32 + sw
        _shaded_bar(c, 8, cy - 2, 22, cy + 2, m2, spec=False)
        for gx in (10, 13, 16, 19):
            c.px(gx, cy, gl["spec"])
        _shaded_bar(c, 22, cy - 6, 24, cy + 6, gold, spec=True)
        # Sleek curved katana blade with razor white edge & cyan wind sheen
        for bx in range(24, 60):
            curve = -int(((bx - 24) ** 1.45) * 0.045)
            c.px(bx, cy + curve - 1, WHITE)
            c.px(bx, cy + curve, m1["spec"] if bx > 46 else m1["lt"])
            c.px(bx, cy + curve + 1, m1["mid"])
            c.px(bx, cy + curve + 2, m1["dk"])

    elif wid == "twin_fang_daggers":
        sw = 4 if fi == 1 else (-4 if fi == 2 else 0)
        for dy, ddir in ((-9, 1), (9, -1)):
            y0 = 32 + dy + sw * ddir
            _shaded_bar(c, 12, y0 - 2, 22, y0 + 2, m2, spec=False)
            _shaded_bar(c, 22, y0 - 5, 24, y0 + 5, gold, spec=True)
            for bx in range(24, 52):
                t = (bx - 24) / 28.0
                by = y0 - int(round(ddir * t * 4.5))
                c.px(bx, by - 2, WHITE)
                c.px(bx, by - 1, m1["spec"])
                c.px(bx, by, m1["mid"])
                c.px(bx, by + 1, m1["dk"])

    elif wid == "seismic_hammer":
        sw = -7 if fi == 1 else (7 if fi == 2 else 0)
        cy = 32 + sw
        _shaded_bar(c, 8, cy - 2, 42, cy + 2, m2, spec=True)
        # Massive beveled steel warhammer head with glowing seismic magma core
        _shaded_bar(c, 38, cy - 16, 56, cy + 16, m1, spec=True, sheen=True)
        c.box_outline(39, cy - 15, 55, cy + 15, m1["dk2"])
        _shaded_bar(c, 43, cy - 6, 51, cy + 6, gl, spec=True)
        c.rect(45, cy - 3, 49, cy + 3, WHITE)
        _rivets(c, [(40, cy - 13), (53, cy - 13), (40, cy + 12), (53, cy + 12)], WHITE, m1["dk2"])

    elif wid == "valkyrie_spear":
        thrust = 6 if fi == 1 else (2 if fi == 2 else 0)
        cy = 32
        _shaded_bar(c, 4 + thrust, cy - 2, 42 + thrust, cy + 2, m2, spec=True)
        # Swept golden valkyrie wings at spear collar
        for k in range(3):
            c.line(39 + thrust, cy - 2 - k, 32 + thrust, cy - 11 - k, m1["spec"] if k == 0 else m1["mid"])
            c.line(39 + thrust, cy + 2 + k, 32 + thrust, cy + 11 + k, m1["lt"] if k == 0 else m1["dk"])
        # Long faceted lance blade
        for lx in range(42, 60):
            hw = max(0, int((60 - lx) * 0.34))
            tx = min(61, lx + thrust)
            c.vline(tx, cy - hw, cy + hw, gl["mid"])
            c.px(tx, cy - hw, WHITE)
            if hw >= 2:
                c.px(tx, cy, WHITE)

    elif wid == "executioner_greataxe":
        sw = -7 if fi == 1 else (7 if fi == 2 else 0)
        cy = 32 + sw
        _shaded_bar(c, 6, cy - 2, 48, cy + 2, m2, spec=True)
        # Massive double-bladed crescent executioner axehead
        for ax in range(32, 55):
            flare = 6 + int(abs(ax - 43) * 0.95)
            c.vline(ax, cy - flare, cy + flare, m1["lt"] if ax > 47 else m1["mid"])
            c.px(ax, cy - flare, WHITE)
            c.px(ax, cy + flare, m1["dk2"])
        c.vline(54, cy - 16, cy + 16, WHITE)
        _faceted_gem(c, 43, cy, 4, 4, gl)

    elif wid == "chain_flame_whip":
        cy = 32
        _shaded_bar(c, 8, cy - 2, 20, cy + 2, m2, spec=True)
        _shaded_bar(c, 19, cy - 4, 22, cy + 4, gold, spec=True)
        # Articulated glowing forged chain links undulating with fire
        for sx in range(22, 58, 3):
            wy = cy + int(round(math.sin((sx - 22) * 0.25 + fi * 1.4) * 8.5))
            c.ring(sx, wy, 2.6, 2.2, WHITE if sx > 48 else m1["lt"], 1.2)
            c.px(sx, wy - 3, gl["spec"])

    elif wid == "soul_reaper_scythe":
        sw = -6 if fi == 1 else (6 if fi == 2 else 0)
        cy = 34 + sw
        # Curved dark polearm shaft
        for i in range(42):
            sx = 8 + i
            sy = cy + 9 - int(round(i * 0.42))
            c.rect(sx, sy - 1, sx + 1, sy + 2, m2["mid"])
            c.px(sx, sy - 1, m2["lt"])
        # Towering ghostly crescent reaper blade
        for bx in range(32, 59):
            by_s = cy - 11 + int(((bx - 35) ** 2) * 0.055)
            thick = max(3, 8 - (bx - 32) // 5)
            c.vline(bx, by_s, by_s + thick, m1["mid"])
            c.vline(bx, by_s, by_s + 1, WHITE)
            c.px(bx, by_s + thick, m1["dk2"])
        _energy_core(c, 43, cy - 9, 4.0, 4.0, gl, pulse=(fi == 1))

    # ==================== SPECIAL & EXPERIMENTAL (64x32) ====================
    elif wid == "shadow_kunai":
        for dy in (-7, 0, 7):
            c.ring(13 + rec, 16 + dy, 3.0, 3.0, m1["lt"], 1.2)
            _shaded_bar(c, 16 + rec, 15 + dy, 26 + rec, 17 + dy, ramp("#E11D48"), spec=False)
            for kx in range(26, 51):
                hw = max(0, int((51 - kx) * 0.14))
                c.vline(kx + rec, 16 + dy - hw, 16 + dy + hw, m1["mid"] if dy != 0 else gl["lt"])
                c.px(kx + rec, 16 + dy - hw, WHITE if dy == 0 else gl["spec"])

    elif wid == "chakram_disc":
        c.ring(32 + rec, 16, 12.5, 12.5, m2["lt"], 3.2)
        c.ring(32 + rec, 16, 9.2, 9.2, gl["spec"], 2.0)
        c.ring(32 + rec, 16, 13.0, 13.0, WHITE, 1.0)
        for k in range(6):
            ang = (fi * 0.35) + k * (math.tau / 6.0)
            tx = int(32 + rec + math.cos(ang) * 14)
            ty = int(16 + math.sin(ang) * 14)
            c.rect(tx - 1, max(1, min(30, ty - 1)), tx + 1, max(1, min(30, ty + 1)), WHITE)

    elif wid == "arcanist_mine_layer":
        _shaded_bar(c, 10 + rec, 9, 41 + rec, 22, m2, spec=True, sheen=True)
        _ergo_grip(c, 16 + rec, 22, 5, 7, dark_steel, steel)
        # Glowing hexagonal rune mine loaded in front cradle
        c.oval(48 + rec, 15.5, 8.2, 8.2, m1["mid"])
        c.ring(48 + rec, 15.5, 8.2, 8.2, m1["spec"], 1.5)
        _energy_core(c, 48 + rec, 15.5, 4.5, 4.5, gl, pulse=(fi % 2 == 0))

    elif wid == "crystal_crossbow":
        _shaded_bar(c, 10 + rec, 13, 49 + rec, 18, m2, spec=True)
        # Curved crystalline crossbow limbs
        for k in range(3):
            c.line(38 + rec, 13 - k, 28 + rec, 2 + k, m1["spec"] if k == 0 else m1["mid"])
            c.line(38 + rec, 18 + k, 28 + rec, 29 - k, m1["lt"] if k == 0 else m1["dk"])
        # Taut white bowstring & glowing ice bolt
        c.vline(28 + rec, 3, 28, WHITE)
        _shaded_bar(c, 29 + rec, 14, 58 + rec, 17, gl, spec=True)
        c.hline(32 + rec, 59 + rec, 15, WHITE)

    else:  # supernova_ring_caster
        # Mythic 8-pointed golden-crimson astral astrolabe emitter
        c.ring(32 + rec, 16, 12.8, 12.8, gold["mid"], 2.8)
        c.ring(32 + rec, 16, 10.5, 10.5, gold["spec"], 1.2)
        _energy_core(c, 32 + rec, 16, 6.8, 6.8, gl, pulse=(fi % 2 == 1))
        for k in range(8):
            ang = k * (math.tau / 8.0) + fi * 0.2
            px = int(32 + rec + math.cos(ang) * 14)
            py = int(16 + math.sin(ang) * 14)
            c.rect(px - 1, max(1, min(30, py - 1)), px + 1, max(1, min(30, py + 1)), gl["spec"] if k % 2 == 0 else WHITE)

    c.selective_outline()
    if fi == 1 and cat not in ("melee",):
        my = fh // 2
        c.oval(fw - 5, my, 4.5, 4.5, gl["spec"])
        c.oval(fw - 5, my, 2.4, 2.4, WHITE)
    return c.img


def _draw_weapon_icon(wid: str, cat: str, c1_h: str, c2_h: str, gl_h: str) -> Image.Image:
    """Creates a crisp 48x48 hi-bit inventory/UI icon centered with subtle dark drop-shadow."""
    icon = Image.new("RGBA", (48, 48), TRANSPARENT)
    frame0 = _draw_weapon_frame(wid, cat, c1_h, c2_h, gl_h, 0)
    bbox = frame0.getbbox()
    if bbox is None:
        return icon
    cropped = frame0.crop(bbox)
    cw, ch = cropped.size
    if cw > 44 or ch > 44:
        scale = min(44.0 / cw, 44.0 / ch)
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        cropped = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    dx = (48 - cropped.width) // 2
    dy = (48 - cropped.height) // 2
    # Subtle 1px drop shadow for UI readability
    shadow = Image.new("RGBA", cropped.size, TRANSPARENT)
    s_px = shadow.load()
    c_px = cropped.load()
    for y in range(cropped.height):
        for x in range(cropped.width):
            if c_px[x, y][3] > 120:
                s_px[x, y] = (10, 7, 20, 150)
    icon.alpha_composite(shadow, (min(47, dx + 1), min(47, dy + 2)))
    icon.alpha_composite(cropped, (dx, dy))
    return icon


def generate_weapons_and_vfx(manifest: list, only_weapons: set[str] | None = None, include_vfx: bool = True) -> None:
    for wid, cat, c1, c2, glow in WEAPON_LIST:
        if only_weapons is not None and wid not in only_weapons:
            continue
        frames = [_draw_weapon_frame(wid, cat, c1, c2, glow, i) for i in range(4)]
        save_sheet(f"weapons/{cat}/{wid}.png", frames, manifest, "weapon", wid, "sheet_4f", 16, cat, "PlayerController")
        icon_img = _draw_weapon_icon(wid, cat, c1, c2, glow)
        save_sheet(f"ui/icons_weapons/{wid}.png", [icon_img], manifest, "ui_icon", wid, "icon", 1, cat, "InventoryUI")

    if not include_vfx:
        return

    # PRESERVED + NEW PROJECTILES (21 total distinct projectile sheets!)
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
        ("venom_dart", "#22C55E", "#DCFCE7", "diamond"),
        ("holy_bolt", "#FACC15", "#FFFFFF", "star"),
        ("shadow_bolt", "#9333EA", "#F3E8FF", "orb"),
        ("skull_wisp", "#C084FC", "#FFFFFF", "skull"),
        ("chakram_disc_proj", "#38BDF8", "#FFFFFF", "ring"),
        ("rune_mine", "#14B8A6", "#FEF08A", "mine"),
        ("enemy_orb_red", "#FF1E42", "#FFFFFF", "orb"),
        ("enemy_needle_red", "#FF2A4B", "#FFFFFF", "needle"),
        ("enemy_bomb", "#1E293B", "#FF2A4B", "bomb"),
    ]
    for pid, c1, c2, shape in projs:
        frames = []
        col1, col2 = hex_rgba(c1), hex_rgba(c2)
        for fi in range(2):
            c = PixelCanvas(16, 16)
            d = ImageDraw.Draw(c.img)
            pulse = 1 if fi == 1 else 0
            if shape == "oval":
                d.ellipse([3, 5, 13, 11], fill=col1)
                d.ellipse([6, 6, 11, 10], fill=col2)
            elif shape == "orb":
                d.ellipse([3 - pulse, 3 - pulse, 13 + pulse, 13 + pulse], fill=col1)
                d.ellipse([5, 5, 11, 11], fill=col2)
            elif shape == "needle":
                c.rect(2, 6, 14, 10, col1)
                c.rect(5, 7, 13, 9, col2)
            elif shape == "diamond":
                d.polygon([(8, 3), (13, 8), (8, 13), (3, 8)], fill=col1)
                d.polygon([(8, 5), (11, 8), (8, 11), (5, 8)], fill=col2)
            elif shape == "star":
                d.polygon([(8, 2), (10, 6), (14, 8), (10, 10), (8, 14), (6, 10), (2, 8), (6, 6)], fill=col1)
                d.ellipse([6, 6, 10, 10], fill=col2)
            elif shape == "skull":
                c.oval(8, 7 - pulse, 4.5, 4.0, col2)
                c.rect(6, 10 - pulse, 10, 12 - pulse, col1)
                c.px(6, 7 - pulse, OUTLINE_DARK)
                c.px(10, 7 - pulse, OUTLINE_DARK)
            elif shape == "ring":
                c.ring(8, 8, 5.2, 5.2, col2, 1.8)
                c.ring(8, 8, 3.5, 3.5, col1, 1.2)
            elif shape == "mine":
                c.oval(8, 9, 5.2, 4.2, hex_rgba("#334155"))
                c.oval(8, 8, 2.8, 2.2, col2 if fi == 1 else col1)
            elif shape == "bomb":
                d.ellipse([3, 4, 13, 14], fill=col1)
                c.rect(7, 2, 9, 4, col2 if fi == 0 else WHITE)
                d.ellipse([5, 6, 8, 9], fill=WHITE)
            c.selective_outline()
            frames.append(c.img)
        save_sheet(f"projectiles/{pid}.png", frames, manifest, "projectile", pid, "loop", 12, c1, "Projectile")

    # PRESERVED PRAISED EXPLOSIONS & VFX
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
    save_sheet("effects/explosion.png", frames, manifest, "vfx", "explosion", "play", 16, "WarmBlast", "VfxSpawner")

    frames = []
    for i in range(4):
        im = Image.new("RGBA", (48, 48), TRANSPARENT)
        d = ImageDraw.Draw(im)
        a = [240, 255, 190, 90][i]
        d.arc([6, 6, 42, 42], start=-70 + i * 10, end=70 + i * 10, fill=(255, 255, 255, a), width=6 - i)
        d.arc([9, 9, 39, 39], start=-65 + i * 10, end=65 + i * 10, fill=(103, 232, 249, a), width=4)
        frames.append(im)
    save_sheet("effects/melee_slash.png", frames, manifest, "vfx", "melee_slash", "play", 20, "SlashCyan", "MeleeSlash")

    for name, col, nf in (("ice_nova", (56, 189, 248), 6), ("heal_pulse", (74, 222, 128), 6), ("shield_dome", (56, 189, 248), 4)):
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
        save_sheet(f"effects/{name}.png", frames, manifest, "vfx", name, "play", 12, name, "VfxSpawner")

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
        save_sheet(f"effects/{name}.png", frames, manifest, "vfx", name, "play", 14, name, "VfxSpawner")

    frames = []
    for i in range(3):
        im = Image.new("RGBA", (16, 16), TRANSPARENT)
        d = ImageDraw.Draw(im)
        r = [6, 4, 2][i]
        d.ellipse([8 - r, 8 - r, 8 + r, 8 + r], fill=(251, 191, 36, 240))
        d.ellipse([8 - r // 2, 8 - r // 2, 8 + r // 2, 8 + r // 2], fill=WHITE)
        frames.append(im)
    save_sheet("effects/muzzle_flash.png", frames, manifest, "vfx", "muzzle_flash", "play", 24, "FlashGold", "VfxSpawner")

    frames = []
    for i in range(6):
        c = PixelCanvas(48, 48)
        c.oval(24, 24, 20, 20, (14, 116, 144, 175))
        c.ring(24, 24, 20, 20, hex_rgba("#38BDF8"), 2.2)
        c.oval(24, 24, 14, 14, (56, 189, 248, 220))
        c.oval(24, 24, 8 + (i % 2), 8 + (i % 2), (224, 242, 254, 250))
        for k in range(6):
            ang = (i / 6.0) * math.tau + k * (math.tau / 6.0)
            px = int(24 + math.cos(ang) * 15)
            py = int(24 + math.sin(ang) * 15)
            c.rect(px - 1, py - 1, px + 1, py + 1, WHITE)
        frames.append(c.img)
    save_sheet("effects/portal_loop.png", frames, manifest, "vfx", "portal", "loop", 10, "AetherPortal", "PortalEntity")

    frames = []
    for i in range(4):
        im = Image.new("RGBA", (32, 64), TRANSPARENT)
        d = ImageDraw.Draw(im)
        w = [3, 6, 8, 4][i]
        a = [160, 230, 255, 130][i]
        d.rectangle([16 - w, 2, 16 + w, 60], fill=(255, 30, 66, a))
        d.rectangle([16 - max(1, w // 2), 2, 16 + max(1, w // 2), 60], fill=(255, 220, 220, a))
        d.ellipse([8, 52, 24, 62], outline=(255, 42, 75, a), width=2)
        frames.append(im)
    save_sheet("effects/spawn_alert.png", frames, manifest, "vfx", "spawn_alert", "play", 12, "SpawnRed", "VfxSpawner")

    st = ramp("#64748B")
    br = ramp("#D97706")
    cy = ramp("#22D3EE")
    t_frames = []
    for i in range(4):
        c = PixelCanvas(32, 32)
        c.oval(16, 27, 8, 2, (10, 8, 18, 120))
        c.rect(8, 24, 24, 27, st["dk"])
        c.rect(13, 18, 19, 24, st["mid"])
        c.oval(15, 14, 6.5, 4.5, br["mid"])
        c.hline(11, 19, 11, br["lt"])
        c.rect(20, 12, 28, 15, st["lt"])
        c.hline(20, 28, 12, WHITE)
        c.rect(13, 13, 16, 15, WHITE if i % 2 == 0 else cy["spec"])
        c.selective_outline()
        t_frames.append(c.img)
    save_sheet("effects/summon_turret.png", t_frames, manifest, "summon", "auto_turret", "idle", 8, "Turret", "SummonEntities")

    d_frames = []
    for i in range(4):
        c = PixelCanvas(24, 24)
        fy = -1 if i in (1, 2) else 0
        c.hline(2, 7, 10 + fy, cy["lt"])
        c.hline(17, 22, 10 + fy, cy["lt"])
        c.oval(12, 12 + fy, 5.5, 4.2, ramp("#0284C7")["mid"])
        c.oval(12, 11 + fy, 3.2, 2.2, cy["spec"])
        c.px(12, 11 + fy, WHITE)
        c.selective_outline()
        d_frames.append(c.img)
    save_sheet("effects/summon_drone.png", d_frames, manifest, "summon", "sentinel_drone", "idle", 10, "Drone", "SummonEntities")

    o_frames = []
    for i in range(4):
        c = PixelCanvas(16, 16)
        r = 5 if i % 2 == 0 else 6
        c.line(8 - r, 8, 8 + r, 8, cy["spec"])
        c.line(8, 8 - r, 8, 8 + r, cy["spec"])
        c.oval(8, 8, 3.0, 3.0, hex_rgba("#2DD4BF"))
        c.oval(8, 8, 1.5, 1.5, WHITE)
        c.selective_outline()
        o_frames.append(c.img)
    save_sheet("effects/stellar_orb.png", o_frames, manifest, "summon", "stellar_orb", "loop", 12, "StarOrb", "SummonEntities")

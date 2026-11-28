#!/usr/bin/env python3
"""
Hand-crafted Pixel-Art Enemies (20 unique designs across 5 distinct Worlds)
and 5 Towering Multi-Phase Showpiece Bosses (64x64 and 96x96).
"""

import math
from .canvas import PixelCanvas, hex_rgba, ramp, save_sheet, OUTLINE_DARK, WHITE


ENEMY_LIST = [
    # World 1: Ancient Forest
    ("thorn_imp", "forest", 32),
    ("ruin_archer", "forest", 32),
    ("spore_shaman", "forest", 32),
    ("moss_golem", "forest", 32),
    # World 2: Shadow Caverns & Crypt
    ("skeleton_acolyte", "crypt", 32),
    ("bone_archer", "crypt", 32),
    ("aether_cultist", "crypt", 32),
    ("volatile_slime", "crypt", 32),
    # World 3: Mechanical Fortress
    ("mech_corsair", "bay", 32),
    ("deck_bomber", "bay", 32),
    ("watch_turret", "bay", 32),
    ("volt_siren", "bay", 32),
    # World 4: Arcane Temple
    ("laser_sentinel", "citadel", 32),
    ("core_summoner", "citadel", 32),
    ("arcane_weaver", "citadel", 32),
    ("iron_colossus", "citadel", 48),
    # World 5: The Abyss
    ("void_stalker", "abyss", 32),
    ("abyssal_pyromancer", "abyss", 32),
    ("null_eye", "abyss", 32),
    ("dread_juggernaut", "abyss", 48),
]

BOSS_LIST = [
    ("ancient_treant", 64),
    ("crowned_specter", 64),
    ("iron_corsair", 64),
    ("archon_core", 96),
    ("abyssal_sovereign", 96),
]


def draw_enemy_frame(eid: str, biome: str, sz: int, anim: str, fi: int, total: int) -> PixelCanvas:
    c = PixelCanvas(sz, sz)
    phase = (fi / max(1, total)) * math.tau
    cx = sz // 2
    by = sz - 4

    bob = -1 if (anim == "idle" and fi in (1, 2)) else (-2 if (anim == "walk" and fi in (1, 4)) else 0)
    lean = 2 if (anim == "attack" and fi in (1, 2)) else (-2 if anim == "hurt" and fi == 0 else 0)
    stride = int(round(math.sin(phase) * 2)) if anim == "walk" else 0

    if anim == "death" and fi >= total - 2:
        alpha = 215 if fi == total - 2 else 110
        c.oval(cx, by - 2, sz * 0.28, 2.2, (18, 14, 30, alpha // 2))
        bcols = {"forest": (74, 222, 128, alpha), "crypt": (203, 213, 225, alpha), "bay": (100, 116, 139, alpha), "citadel": (56, 189, 248, alpha), "abyss": (255, 59, 107, alpha)}
        col = bcols.get(biome, (203, 213, 225, alpha))
        c.rect(cx - 6, by - 5, cx + 5, by - 2, col)
        c.rect(cx - 3, by - 7, cx + 3, by - 4, (255, 255, 255, alpha // 2))
        c.selective_outline((17, 13, 28, alpha))
        return c

    collapse = (fi * 2) if anim == "death" else 0
    ox = cx + lean
    oy = by + bob + collapse

    # ==================== WORLD 1: FOREST ====================
    if eid == "thorn_imp":
        bark = ramp("#78350F")
        leaf = ramp("#16A34A")
        eye = hex_rgba("#FDE047")
        c.rect(ox - 3 + stride, oy - 3, ox - 2 + stride, oy - 1, bark["dk"])
        c.rect(ox + 2 - stride, oy - 3, ox + 3 - stride, oy - 1, bark["dk"])
        c.oval(ox, oy - 8, 5.2, 5.0, bark["mid"])
        # Leafy mane & horned wooden mask
        c.line(ox - 5, oy - 13, ox - 8, oy - 17, leaf["lt"])
        c.line(ox + 5, oy - 13, ox + 8, oy - 17, leaf["lt"])
        c.oval(ox, oy - 13, 4.8, 4.0, leaf["mid"])
        c.rect(ox - 3, oy - 13, ox - 2, oy - 12, eye)
        c.rect(ox + 2, oy - 13, ox + 3, oy - 12, eye)
        c.line(ox + 5, oy - 9, ox + 10, oy - 12, WHITE)

    elif eid == "ruin_archer":
        cloak = ramp("#15803D")
        wood = ramp("#92400E")
        st = ramp("#CBD5E1")
        c.rect(ox - 3 + stride, oy - 3, ox - 2 + stride, oy - 1, wood["dk"])
        c.rect(ox + 2 - stride, oy - 3, ox + 3 - stride, oy - 1, wood["dk"])
        c.rect(ox - 5, oy - 12, ox + 4, oy - 4, cloak["mid"])
        c.oval(ox, oy - 16, 4.5, 4.2, cloak["lt"])
        c.rect(ox - 2, oy - 16, ox + 3, oy - 15, OUTLINE_DARK)
        c.px(ox - 1, oy - 16, hex_rgba("#4ADE80"))
        c.px(ox + 2, oy - 16, hex_rgba("#4ADE80"))
        c.line(ox + 6, oy - 17, ox + 9, oy - 11, wood["lt"])
        c.line(ox + 9, oy - 11, ox + 6, oy - 5, wood["lt"])
        c.vline(ox + 6, oy - 16, oy - 6, st["lt"])

    elif eid == "spore_shaman":
        robe = ramp("#3F6212")
        cap = ramp("#9333EA")
        glow = ramp("#4ADE80")
        for ry in range(11):
            hw = 3 + ry // 3
            c.hline(ox - hw, ox + hw, oy - 12 + ry, robe["mid"])
        # Giant spotted mushroom cap!
        c.oval(ox, oy - 17, 7.5, 4.2, cap["mid"])
        c.hline(ox - 5, ox + 5, oy - 19, cap["lt"])
        c.px(ox - 4, oy - 18, WHITE)
        c.px(ox + 3, oy - 17, WHITE)
        c.px(ox - 1, oy - 13, glow["spec"])
        c.px(ox + 2, oy - 13, glow["spec"])
        c.vline(ox + 7, oy - 16, oy - 3, ramp("#92400E")["lt"])
        c.oval(ox + 7, oy - 18, 2.4, 2.4, glow["spec"])

    elif eid == "moss_golem":
        st = ramp("#64748B")
        moss = ramp("#22C55E")
        c.rect(ox - 6 + stride, oy - 4, ox - 3 + stride, oy - 1, st["dk"])
        c.rect(ox + 3 - stride, oy - 4, ox + 6 - stride, oy - 1, st["dk"])
        c.rect(ox - 8, oy - 16, ox + 8, oy - 4, st["mid"])
        c.rect(ox - 8, oy - 17, ox + 8, oy - 13, moss["mid"])
        c.hline(ox - 7, ox + 7, oy - 17, moss["lt"])
        c.oval(ox, oy - 10, 3.0, 3.0, moss["spec"])
        c.px(ox, oy - 10, WHITE)

    # ==================== WORLD 2: CRYPT ====================
    elif eid == "skeleton_acolyte":
        bone = ramp("#E2E8F0")
        cloth = ramp("#6D28D9")
        eye = hex_rgba("#EF4444")
        steel = ramp("#94A3B8")
        c.rect(ox - 3 + stride, oy - 4, ox - 2 + stride, oy - 1, bone["dk"])
        c.rect(ox + 2 - stride, oy - 4, ox + 3 - stride, oy - 1, bone["dk"])
        c.rect(ox - 4, oy - 6, ox + 4, oy - 4, cloth["mid"])
        c.rect(ox - 4, oy - 11, ox + 4, oy - 7, bone["mid"])
        c.stamp(ox - 5, oy - 20, [
            "..BBBBBB...",
            ".BWWWWWWB..",
            "BWWWWWWWWB.",
            "BWDDWWDDWB.",
            "BWDEWWDEWB.",
            ".BWWDDWWB..",
            "..BBbBbB...",
            "...bbbb....",
        ], {"B": bone["mid"], "W": bone["lt"], "b": bone["dk"], "D": OUTLINE_DARK, "E": eye})
        sy = oy - 13 + (-3 if anim == "attack" and fi == 1 else (2 if anim == "attack" and fi == 2 else 0))
        c.line(ox + 5, sy + 4, ox + 10, sy - 2, steel["lt"])
        c.line(ox + 6, sy + 4, ox + 11, sy - 1, WHITE)

    elif eid == "bone_archer":
        bone = ramp("#CBD5E1")
        hood = ramp("#312E81")
        wood = ramp("#B45309")
        eye = hex_rgba("#FB923C")
        c.rect(ox - 7, oy - 15, ox - 5, oy - 8, wood["dk"])
        c.rect(ox - 3 + stride, oy - 3, ox - 2 + stride, oy - 1, bone["dk"])
        c.rect(ox + 2 - stride, oy - 3, ox + 3 - stride, oy - 1, bone["dk"])
        c.rect(ox - 4, oy - 11, ox + 4, oy - 4, hood["mid"])
        c.stamp(ox - 6, oy - 20, [
            "...hhhhhh...",
            "..hHHHHHHh..",
            ".hHHBBBBHHh.",
            ".hHBDDWDDHh.",
            ".JJBDEWDEBh.",
            "..JJBBBBBJ..",
            "...JJbBbJ...",
        ], {"H": hood["lt"], "h": hood["mid"], "J": hood["dk"], "B": bone["lt"], "b": bone["dk"], "W": WHITE, "D": OUTLINE_DARK, "E": eye})
        c.line(ox + 6, oy - 16, ox + 9, oy - 11, wood["lt"])
        c.line(ox + 9, oy - 11, ox + 6, oy - 6, wood["lt"])
        c.vline(ox + 6, oy - 15, oy - 7, WHITE)

    elif eid == "aether_cultist":
        robe = ramp("#581C87")
        gold = ramp("#FBBF24")
        orb = ramp("#EC4899")
        for ry in range(12):
            hw = 3 + ry // 3
            c.hline(ox - hw, ox + hw, oy - 12 + ry, robe["mid"] if ry < 9 else robe["dk"])
        c.vline(ox, oy - 12, oy - 2, gold["lt"])
        c.stamp(ox - 5, oy - 22, [
            "....hh.....",
            "...hHHh....",
            "..hHHGHh...",
            ".hHHGGGHh..",
            ".JDDDDDDHh.",
            ".JDEWWEEDJ.",
            "..JDDDDDJ..",
            "..GGGGGGG..",
        ], {"H": robe["lt"], "h": robe["mid"], "J": robe["dk"], "G": gold["lt"], "D": OUTLINE_DARK, "E": hex_rgba("#FF2A4B"), "W": WHITE})
        oy_orb = oy - 11 + (-1 if fi % 2 == 0 else 1)
        c.oval(ox + 7, oy_orb, 2.6, 2.6, orb["lt"])
        c.px(ox + 7, oy_orb, WHITE)

    elif eid == "volatile_slime":
        slime = ramp("#84CC16")
        core = ramp("#F97316")
        sq_x = 2 if fi % 2 == 1 else (-1 if anim == "walk" and fi in (1, 4) else 0)
        sq_y = -2 if sq_x < 0 else (1 if sq_x > 0 else 0)
        c.oval(ox, oy - 6 + sq_y, 7.5 + sq_x, 5.5 - sq_y, slime["mid"])
        c.oval(ox - 1, oy - 8 + sq_y, 5.0 + sq_x * 0.5, 3.2, slime["lt"])
        c.oval(ox + 1, oy - 5 + sq_y, 2.8, 2.2, core["mid"])
        c.px(ox + 1, oy - 5 + sq_y, WHITE)
        c.rect(ox - 3, oy - 8 + sq_y, ox - 2, oy - 7 + sq_y, OUTLINE_DARK)
        c.rect(ox + 3, oy - 8 + sq_y, ox + 4, oy - 7 + sq_y, OUTLINE_DARK)

    # ==================== WORLD 3: MECHANICAL FORTRESS ====================
    elif eid == "mech_corsair":
        coat = ramp("#1E3A8A")
        brass = ramp("#D97706")
        steel = ramp("#CBD5E1")
        hat = ramp("#7F1D1D")
        c.rect(ox - 4 + stride, oy - 3, ox - 2 + stride, oy - 1, brass["dk"])
        c.rect(ox + 2 - stride, oy - 3, ox + 4 - stride, oy - 1, brass["dk"])
        c.rect(ox - 5, oy - 12, ox + 5, oy - 4, coat["mid"])
        c.rect(ox - 4, oy - 18, ox + 4, oy - 12, steel["mid"])
        c.px(ox + 1, oy - 16, hex_rgba("#FF2A4B"))
        c.stamp(ox - 7, oy - 22, [
            "....hhhhhh....",
            "..hhHHHHHHhh..",
            "hHHHHHWWWHHHHh",
            ".BBBBBBBBBBBB.",
        ], {"H": hat["lt"], "h": hat["mid"], "W": WHITE, "B": brass["lt"]})
        c.rect(ox + 5, oy - 13, ox + 8, oy - 4, ramp("#0284C7")["lt"])
        c.vline(ox + 7, oy - 12, oy - 5, WHITE)

    elif eid == "deck_bomber":
        vest = ramp("#334155")
        band = ramp("#DC2626")
        brass = ramp("#F59E0B")
        c.rect(ox - 3 + stride, oy - 3, ox - 2 + stride, oy - 1, vest["dk"])
        c.rect(ox + 2 - stride, oy - 3, ox + 3 - stride, oy - 1, vest["dk"])
        c.rect(ox - 5, oy - 11, ox + 5, oy - 4, vest["mid"])
        c.line(ox - 4, oy - 11, ox + 4, oy - 5, brass["lt"])
        c.rect(ox - 4, oy - 18, ox + 4, oy - 12, hex_rgba("#94A3B8"))
        c.rect(ox - 5, oy - 20, ox + 4, oy - 17, band["mid"])
        c.rect(ox - 2, oy - 16, ox - 1, oy - 15, brass["spec"])
        c.rect(ox + 2, oy - 16, ox + 3, oy - 15, brass["spec"])
        by_b = oy - 16 if anim == "attack" else oy - 11
        c.oval(ox + 7, by_b, 3.2, 3.2, OUTLINE_DARK)
        c.px(ox + 8, by_b - 4, WHITE if fi % 2 == 0 else hex_rgba("#FF2A4B"))

    elif eid == "watch_turret":
        brass = ramp("#D97706")
        steel = ramp("#475569")
        c.rect(ox - 8, oy - 3, ox - 4, oy - 1, steel["dk"])
        c.rect(ox + 4, oy - 3, ox + 8, oy - 1, steel["dk"])
        c.rect(ox - 4, oy - 6, ox + 4, oy - 2, steel["mid"])
        rec = -2 if (anim == "attack" and fi == 1) else 0
        c.oval(ox, oy - 11, 6.2, 5.2, brass["mid"])
        c.rect(ox + 4 + rec, oy - 13, ox + 11 + rec, oy - 10, steel["lt"])
        c.rect(ox - 1, oy - 12, ox + 2, oy - 10, hex_rgba("#FF2A4B"))

    elif eid == "volt_siren":
        teal = ramp("#0891B2")
        cyan = ramp("#38BDF8")
        gold = ramp("#FDE047")
        fy = oy - 4 + int(round(math.sin(phase) * 2))
        wing_y = -1 if fi % 2 == 0 else 1
        c.line(ox - 9, fy - 14 + wing_y, ox - 4, fy - 9, cyan["lt"])
        c.line(ox + 9, fy - 14 + wing_y, ox + 4, fy - 9, cyan["lt"])
        c.oval(ox, fy - 9, 4.2, 5.5, teal["mid"])
        c.oval(ox, fy - 15, 4.0, 3.8, ramp("#E2E8F0")["lt"])
        c.hline(ox - 3, ox + 3, fy - 18, gold["lt"])
        c.px(ox - 1, fy - 15, gold["spec"])
        c.px(ox + 2, fy - 15, gold["spec"])

    # ==================== WORLD 4: ARCANE TEMPLE ====================
    elif eid == "laser_sentinel":
        st = ramp("#334155")
        ruby = ramp("#FF1E42")
        gold = ramp("#F59E0B")
        fy = oy - 5 + int(round(math.sin(phase) * 2))
        spread = 2 if anim == "attack" else 0
        for sx, sy in ((-8 - spread, -14), (8 + spread, -14), (-7 - spread, -4), (7 + spread, -4)):
            c.rect(ox + sx, fy + sy, ox + sx + 2, fy + sy + 3, st["lt"])
            c.px(ox + sx + 1, fy + sy + 1, gold["lt"])
        c.oval(ox, fy - 9, 5.5, 5.5, st["mid"])
        c.ring(ox, fy - 9, 5.5, 5.5, gold["mid"])
        c.oval(ox + 1, fy - 9, 2.8, 2.8, ruby["mid"])
        c.px(ox + 1, fy - 10, WHITE)

    elif eid == "core_summoner":
        st = ramp("#1E293B")
        cy = ramp("#06B6D4")
        gold = ramp("#FBBF24")
        c.ring(ox, oy - 19, 6.5, 2.2, cy["lt"])
        for ry in range(13):
            hw = 3 + ry // 3
            c.hline(ox - hw, ox + hw, oy - 13 + ry, st["mid"])
        c.oval(ox, oy - 17, 4.2, 4.2, st["lt"])
        c.px(ox - 1, oy - 17, hex_rgba("#FF2A4B"))
        c.px(ox + 1, oy - 17, hex_rgba("#FF2A4B"))
        c.vline(ox + 7, oy - 18, oy - 3, gold["lt"])

    elif eid == "arcane_weaver":
        # Floating Astral Archon Magister with twin Fire & Frost orbiting sigils!
        robe = ramp("#1E3A8A")
        gold = ramp("#FBBF24")
        cy = ramp("#2DD4BF")
        fy = oy - 3 + int(round(math.sin(phase) * 1.5))
        for ry in range(12):
            hw = 3 + ry // 3
            c.hline(ox - hw, ox + hw, fy - 13 + ry, robe["mid"])
        c.vline(ox, fy - 13, fy - 2, gold["lt"])
        c.oval(ox, fy - 17, 4.2, 4.2, robe["lt"])
        c.px(ox - 1, fy - 17, cy["spec"])
        c.px(ox + 2, fy - 17, cy["spec"])
        c.oval(ox - 8, fy - 13, 2.0, 2.0, hex_rgba("#38BDF8"))
        c.oval(ox + 8, fy - 13, 2.0, 2.0, hex_rgba("#FDE047"))

    elif eid == "iron_colossus":
        st = ramp("#475569")
        crim = ramp("#991B1B")
        core = ramp("#FF2A4B")
        gold = ramp("#F59E0B")
        c.rect(ox - 10, oy - 8 + max(0, stride), ox - 4, oy - 1, st["dk"])
        c.rect(ox + 4, oy - 8 + max(0, -stride), ox + 10, oy - 1, st["dk"])
        c.rect(ox - 13, oy - 25, ox + 13, oy - 8, st["mid"])
        c.rect(ox - 5, oy - 20, ox + 5, oy - 12, OUTLINE_DARK)
        for gx in (-3, 0, 3):
            c.vline(ox + gx, oy - 19, oy - 13, core["spec"] if fi % 2 == 0 else gold["lt"])
        c.rect(ox - 18, oy - 26, ox - 11, oy - 16, crim["mid"])
        c.rect(ox + 11, oy - 26, ox + 18, oy - 16, crim["mid"])
        c.rect(ox - 7, oy - 34, ox + 7, oy - 25, st["lt"])
        c.line(ox - 7, oy - 32, ox - 12, oy - 38, WHITE)
        c.line(ox + 7, oy - 32, ox + 12, oy - 38, WHITE)
        c.hline(ox - 2, ox + 3, oy - 30, core["spec"])

    # ==================== WORLD 5: THE ABYSS ====================
    elif eid == "void_stalker":
        # Hooded Abyssal Blink-Wraith with twin glowing magenta scythe-claws!
        void = ramp("#3B0764")
        crim = ramp("#FF3B6B")
        c.rect(ox - 4, oy - 13, ox + 4, oy - 3, void["mid"])
        c.oval(ox, oy - 17, 4.5, 4.5, void["lt"])
        c.px(ox - 1, oy - 17, crim["spec"])
        c.px(ox + 2, oy - 17, crim["spec"])
        c.line(ox - 5, oy - 10, ox - 10, oy - 5, crim["lt"])
        c.line(ox + 5, oy - 10, ox + 11, oy - 6, WHITE)

    elif eid == "abyssal_pyromancer":
        # Horned Crimson Warlock channeling dark abyssal flames!
        robe = ramp("#7F1D1D")
        void = ramp("#4C1D95")
        fire = ramp("#FF3B6B")
        for ry in range(12):
            hw = 3 + ry // 3
            c.hline(ox - hw, ox + hw, oy - 12 + ry, robe["mid"])
        c.vline(ox, oy - 12, oy - 2, void["lt"])
        c.oval(ox, oy - 16, 4.2, 4.0, OUTLINE_DARK)
        c.line(ox - 3, oy - 19, ox - 6, oy - 23, WHITE)
        c.line(ox + 3, oy - 19, ox + 6, oy - 23, WHITE)
        c.px(ox - 1, oy - 16, fire["spec"])
        c.px(ox + 2, oy - 16, fire["spec"])
        c.oval(ox + 7, oy - 13, 2.8, 2.8, fire["spec"])

    elif eid == "null_eye":
        # Eldritch Floating Abyssal Beholder Eye with obsidian tentacles!
        void = ramp("#4C1D95")
        crim = ramp("#FF1E42")
        fy = oy - 5 + int(round(math.sin(phase) * 2))
        for tx in (-5, 0, 5):
            c.vline(ox + tx, fy - 4, fy + 2 + (fi % 2), void["dk"])
        c.oval(ox, fy - 10, 7.2, 6.8, void["mid"])
        c.oval(ox + 1, fy - 10, 4.2, 4.2, WHITE)
        c.oval(ox + 1, fy - 10, 2.2, 3.0, crim["mid"])
        c.px(ox, fy - 11, WHITE)

    else:  # dread_juggernaut (48x48 Abyssal Obsidian Dreadnought!)
        obs = ramp("#2E1065")
        crim = ramp("#E11D48")
        gold = ramp("#FBBF24")
        c.rect(ox - 11, oy - 8 + max(0, stride), ox - 4, oy - 1, obs["dk"])
        c.rect(ox + 4, oy - 8 + max(0, -stride), ox + 11, oy - 1, obs["dk"])
        c.rect(ox - 14, oy - 26, ox + 14, oy - 8, obs["mid"])
        c.oval(ox, oy - 17, 5.5, 5.5, crim["mid"])
        c.oval(ox, oy - 17, 2.5, 2.5, WHITE)
        c.rect(ox - 19, oy - 27, ox - 11, oy - 16, crim["mid"])
        c.rect(ox + 11, oy - 27, ox + 19, oy - 16, crim["mid"])
        c.rect(ox - 8, oy - 35, ox + 8, oy - 26, obs["lt"])
        c.line(ox - 8, oy - 33, ox - 15, oy - 40, crim["spec"])
        c.line(ox + 8, oy - 33, ox + 15, oy - 40, crim["spec"])
        c.hline(ox - 4, ox + 4, oy - 30, gold["spec"])

    c.selective_outline()
    if anim == "hurt" and fi == 0:
        c.white_hit_flash(0.80)
    elif anim == "special":
        c.ring(ox, oy - sz // 3, sz * 0.34, sz * 0.24, hex_rgba("#FF2A4B"))
    return c


def draw_boss_frame(boss_id: str, anim: str, fi: int, total: int) -> PixelCanvas:
    sz = 96 if boss_id in ("archon_core", "abyssal_sovereign") else 64
    c = PixelCanvas(sz, sz)
    cx, cy = sz // 2, sz // 2 + 4
    phase = (fi / max(1, total)) * math.tau

    if anim == "death":
        a = max(35, 255 - fi * 28)
        r = max(5, (sz // 3) - fi * 3)
        c.oval(cx, cy, r, r, (255, 56, 92, a))
        c.oval(cx, cy, r * 0.55, r * 0.55, (255, 245, 180, a))
        for k in range(8):
            ang = k * (math.tau / 8.0) + fi * 0.35
            px = int(cx + math.cos(ang) * (r + fi * 4))
            py = int(cy + math.sin(ang) * (r + fi * 4))
            c.rect(px - 2, py - 2, px + 2, py + 2, (251, 191, 36, a))
        return c

    fy = int(round(math.sin(phase) * 2.5))
    shake = (-2 if fi % 2 == 0 else 2) if anim in ("telegraph", "phase_shift") else 0
    ox, oy = cx + shake, cy + fy

    if boss_id == "ancient_treant":
        # 64x64 World 1 Boss: Ancient Sylvan Colossus with Antler Canopy, Bark Pauldrons & Emerald Heartwood Core!
        bark = ramp("#78350F")
        leaf = ramp("#16A34A")
        glow = ramp("#4ADE80" if anim not in ("telegraph", "phase_shift") else "#F97316")
        c.rect(ox - 14, oy + 10, ox - 6, oy + 22, bark["dk"])
        c.rect(ox + 6, oy + 10, ox + 14, oy + 22, bark["dk"])
        c.rect(ox - 16, oy - 12, ox + 16, oy + 12, bark["mid"])
        for vx in (-10, -4, 4, 10):
            c.vline(ox + vx, oy - 11, oy + 10, bark["dk"])
        c.oval(ox, oy + 1, 6.0, 6.0, OUTLINE_DARK)
        c.oval(ox, oy + 1, 4.2, 4.2, glow["spec"])
        c.px(ox, oy + 1, WHITE)
        # Leafy crown canopy & stag antlers
        c.oval(ox, oy - 18, 18, 8, leaf["mid"])
        c.oval(ox - 8, oy - 21, 9, 5, leaf["lt"])
        c.oval(ox + 8, oy - 20, 9, 5, leaf["lt"])
        c.line(ox - 8, oy - 22, ox - 16, oy - 29, bark["lt"])
        c.line(ox + 8, oy - 22, ox + 16, oy - 29, bark["lt"])
        c.rect(ox - 7, oy - 10, ox - 3, oy - 8, glow["spec"])
        c.rect(ox + 3, oy - 10, ox + 7, oy - 8, glow["spec"])
        # Massive thorny root-arms
        c.rect(ox - 24, oy - 8, ox - 16, oy + 8, bark["lt"])
        c.rect(ox + 16, oy - 8, ox + 24, oy + 8, bark["lt"])
        c.selective_outline()

    elif boss_id == "crowned_specter":
        ect = ramp("#DDD6FE" if anim != "phase_shift" else "#C084FC")
        mantle = ramp("#4C1D95")
        gold = ramp("#FBBF24")
        ruby = ramp("#FF1E42")
        for y in range(-10, 22):
            hw = int(19 - max(0, y - 6) * 0.6 + math.sin(phase + y * 0.35) * 2.0)
            if hw > 1:
                c.hline(ox - hw, ox + hw, oy + y, mantle["mid"] if abs(y) < 8 else mantle["dk"])
        for y in range(-16, 16):
            hw = int(14 - max(0, y - 4) * 0.5)
            c.hline(ox - hw, ox + hw, oy + y, ect["mid"])
            c.hline(ox - hw + 2, ox - 2, oy + y, ect["lt"])
        c.oval(ox - 15, oy - 8, 5, 4, ect["lt"])
        c.oval(ox + 15, oy - 8, 5, 4, ect["lt"])
        c.rect(ox - 12, oy - 10, ox + 12, oy - 7, gold["mid"])
        c.oval(ox - 5, oy - 15, 3.2, 2.5, OUTLINE_DARK)
        c.oval(ox + 5, oy - 15, 3.2, 2.5, OUTLINE_DARK)
        eye_col = ruby["spec"] if anim in ("attack", "telegraph", "phase_shift") else hex_rgba("#A855F7")
        c.rect(ox - 6, oy - 16, ox - 4, oy - 15, eye_col)
        c.rect(ox + 4, oy - 16, ox + 6, oy - 15, eye_col)
        c.rect(ox - 11, oy - 24, ox + 11, oy - 19, gold["mid"])
        for sx, sh in ((-10, 5), (-5, 4), (0, 8), (5, 4), (10, 5)):
            c.rect(ox + sx - 1, oy - 24 - sh, ox + sx + 1, oy - 24, gold["lt"])
            c.px(ox + sx, oy - 24 - sh, WHITE)
        c.oval(ox, oy - 22, 2.2, 2.2, ruby["spec"])
        ly = oy - 4 + int(round(math.cos(phase) * 2))
        c.rect(ox + 18, ly - 5, ox + 24, ly + 2, gold["mid"])
        c.rect(ox + 19, ly - 3, ox + 23, ly, ruby["spec"] if anim == "attack" else hex_rgba("#22D3EE"))
        c.selective_outline()

    elif boss_id == "iron_corsair":
        hull = ramp("#334155")
        brass = ramp("#D97706")
        hat = ramp("#991B1B")
        glow = ramp("#FF2A4B" if anim in ("phase_shift", "telegraph") else "#38BDF8")
        c.rect(ox - 14, oy + 11, ox - 5, oy + 22, hull["dk"])
        c.rect(ox + 5, oy + 11, ox + 14, oy + 22, hull["dk"])
        c.rect(ox - 18, oy - 12, ox + 18, oy + 12, hull["mid"])
        c.rect(ox - 16, oy + 5, ox + 16, oy + 9, brass["mid"])
        c.oval(ox, oy - 2, 6.5, 6.5, brass["lt"])
        c.oval(ox, oy - 2, 4.2, 4.2, glow["mid"])
        c.oval(ox, oy - 2, 2.0, 2.0, WHITE)
        rec = -3 if (anim == "attack" and fi in (1, 2)) else 0
        c.rect(ox + 16 + rec, oy - 15, ox + 28 + rec, oy - 5, hull["dk2"])
        c.vline(ox + 27 + rec, oy - 15, oy - 5, brass["lt"])
        c.rect(ox - 25, oy - 10, ox - 18, oy + 2, brass["mid"])
        c.rect(ox - 9, oy - 21, ox + 9, oy - 12, ramp("#CBD5E1")["mid"])
        c.hline(ox - 4, ox + 4, oy - 17, glow["spec"])
        for y in range(7):
            hw = 18 - y
            c.hline(ox - hw, ox + hw, oy - 22 - y, hat["mid"] if y < 5 else brass["lt"])
        c.oval(ox, oy - 25, 3.0, 2.5, WHITE)
        c.selective_outline()

    elif boss_id == "archon_core":
        st = ramp("#1E293B")
        gold = ramp("#F59E0B")
        core = ramp("#FF2A4B" if anim in ("attack", "phase_shift", "telegraph") else "#22D3EE")
        c.ring(ox, oy, 36, 36, gold["dk"], 2.0)
        c.ring(ox, oy, 26, 26, core["dk"], 1.5)
        for k in range(8):
            ang = phase + k * (math.tau / 8.0)
            rx = int(ox + math.cos(ang) * 35)
            ry = int(oy + math.sin(ang) * 35)
            c.rect(rx - 5, ry - 6, rx + 5, ry + 6, st["mid"])
            c.box_outline(rx - 5, ry - 6, rx + 5, ry + 6, gold["lt"])
            c.rect(rx - 2, ry - 3, rx + 2, ry + 3, core["spec"] if k % 2 == 0 else gold["spec"])
        c.oval(ox, oy, 22, 22, st["mid"])
        c.ring(ox, oy, 22, 22, gold["lt"], 2.2)
        c.oval(ox, oy, 13, 13, core["dk"])
        c.oval(ox, oy, 9.5, 9.5, core["mid"])
        c.oval(ox, oy, 6.0, 6.0, core["spec"])
        c.oval(ox, oy, 3.0, 4.5, WHITE)
        c.selective_outline()

    else:  # abyssal_sovereign (96x96 World 5 Final Boss: Six-Winged Void Emperor with Levitating Greatswords!)
        obs = ramp("#2E1065")
        crim = ramp("#FF3B6B")
        gold = ramp("#FBBF24")
        # 6 Sweeping Void Seraph Wings!
        w_flap = int(round(math.sin(phase) * 3))
        for wy_off, span in ((-16, 38), (-2, 34), (12, 28)):
            c.line(ox - 12, oy + wy_off, ox - span, oy + wy_off - 10 + w_flap, crim["mid"])
            c.line(ox - 12, oy + wy_off + 2, ox - span + 2, oy + wy_off - 7 + w_flap, obs["lt"])
            c.line(ox + 12, oy + wy_off, ox + span, oy + wy_off - 10 + w_flap, crim["mid"])
            c.line(ox + 12, oy + wy_off + 2, ox + span - 2, oy + wy_off - 7 + w_flap, obs["lt"])
        # Armored Abyssal Sovereign Mantle & Singularity Heart
        for y in range(-18, 26):
            hw = int(20 - max(0, y - 6) * 0.5)
            c.hline(ox - hw, ox + hw, oy + y, obs["mid"] if y < 12 else obs["dk"])
        c.oval(ox, oy, 8.0, 8.0, OUTLINE_DARK)
        c.ring(ox, oy, 8.0, 8.0, crim["spec"], 1.8)
        c.oval(ox, oy, 3.5, 3.5, WHITE)
        # Horned Void Crown & Three Blazing Eyes
        c.rect(ox - 11, oy - 28, ox + 11, oy - 17, obs["lt"])
        c.line(ox - 11, oy - 26, ox - 20, oy - 38, gold["lt"])
        c.line(ox + 11, oy - 26, ox + 20, oy - 38, gold["lt"])
        c.rect(ox - 6, oy - 23, ox - 3, oy - 21, crim["spec"])
        c.rect(ox + 3, oy - 23, ox + 6, oy - 21, crim["spec"])
        c.oval(ox, oy - 26, 2.2, 2.2, WHITE)
        # Twin Levitating Abyssal Greatswords flanking the Sovereign!
        sw_y = int(round(math.cos(phase) * 3))
        for sx in (-32, 32):
            c.vline(ox + sx, oy - 20 + sw_y, oy + 16 + sw_y, WHITE)
            c.vline(ox + sx + (1 if sx < 0 else -1), oy - 18 + sw_y, oy + 14 + sw_y, crim["lt"])
            c.hline(ox + sx - 4, ox + sx + 4, oy - 14 + sw_y, gold["lt"])
        c.selective_outline()

    if anim == "telegraph":
        c.ring(ox, oy, sz // 2 - 4, sz // 2 - 4, (255, 42, 75, 225), 1.8)
    elif anim == "phase_shift" and fi % 2 == 0:
        c.white_hit_flash(0.50)
    return c


def generate_enemies_and_bosses(manifest: list, only_ids: set[str] | None = None) -> None:
    e_anims = [("idle", 4, 6), ("walk", 6, 9), ("attack", 4, 12), ("hurt", 2, 10), ("death", 5, 10), ("special", 4, 10)]
    for eid, biome, sz in ENEMY_LIST:
        if only_ids is not None and eid not in only_ids:
            continue
        for anim, n, fps in e_anims:
            frames = [draw_enemy_frame(eid, biome, sz, anim, i, n).img for i in range(n)]
            save_sheet(f"enemies/{biome}/{eid}/{eid}_{anim}.png", frames, manifest, "enemy", eid, anim, fps, biome, "EnemyController")

    b_anims = [("idle", 4, 6), ("move", 4, 8), ("telegraph", 4, 10), ("attack", 6, 12), ("recover", 3, 6), ("phase_shift", 6, 10), ("death", 8, 8)]
    for bid, _sz in BOSS_LIST:
        if only_ids is not None and bid not in only_ids:
            continue
        for anim, n, fps in b_anims:
            frames = [draw_boss_frame(bid, anim, i, n).img for i in range(n)]
            save_sheet(f"bosses/{bid}/{bid}_{anim}.png", frames, manifest, "boss", bid, anim, fps, bid, "EnemyController")

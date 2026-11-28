#!/usr/bin/env python3
"""
Hand-crafted 32x32 Soul Knight-inspired Chibi Heroes (6 unique designs x 10 animations)
and 16x16 Loyal Allied Pet (Aether Pup).
"""

import math
from .canvas import PixelCanvas, hex_rgba, ramp, mix_col, save_sheet, OUTLINE_DARK, WHITE

# Each hero has a unique sculpted 15x11 head/headgear matrix and 11x7 torso matrix!
# Legend:
#   H/h/J : Primary headgear / hair (lt, mid, dk)
#   M/m/n : Metal / Secondary trim (lt, mid, dk)
#   A/a   : Accent / Crest / Scarf / Gem (lt, mid)
#   S/s   : Skin (mid, shadow)
#   D     : Dark shadow recess (visor/hood interior)
#   E     : Glowing eye / pupil
#   W     : Specular white

HERO_BLUEPRINTS = {
    "vanguard": {
        "primary": "#2563EB",
        "secondary": "#94A3B8",
        "metal": "#E2E8F0",
        "accent": "#EF4444",
        "skin": "#F3C68F",
        "eye": "#38BDF8",
        "cape": "#B91C1C",
        "plume": True,
        "head": [
            "....aAAAAa.....",
            "...aAAaa.......",
            "...mMMMMMMMm...",
            "..nMWMMMMMMMn..",
            ".WMMMMMMMMMMMW.",
            "..mMMDDDDDDMm..",
            "..nMDDEmDEDMn..",
            "..nMMDDDDDDMn..",
            "...nMMMMMMMn...",
            "....nmmSmmn....",
            "...............",
        ],
        "torso": [
            ".mMMBBBBBMMm",
            "mMBhBBBBBBMm",
            ".nBBBBBBBBn.",
            "..hBBBBBBh..",
            "..mMMaaMMm..",
            "..hBBaaBBh..",
            "...hh..hh...",
        ],
    },
    "deadeye": {
        "primary": "#15803D",
        "secondary": "#78350F",
        "metal": "#D97706",
        "accent": "#F59E0B",
        "skin": "#F6CFA0",
        "eye": "#0EA5E9",
        "cape": "#14532D",
        "plume": False,
        "head": [
            "..aA..hhhhh....",
            "...aAhHHHHHhh..",
            "...hHHHHHHHHHh.",
            "..hHHmWWmHHWWm.",
            "..JHHmWWmHHWWm.",
            "..JHHsSSSSSSSh.",
            "..JHHsSEsSSEsJ.",
            "..JJHsSSSSSSs..",
            "...aAAAAAAAAa..",
            "..aaAAAAAAAAaa.",
            "...............",
        ],
        "torso": [
            ".hHHmBBBBHHh",
            ".JBBBBmBBBBh",
            "..JBBBBmBBh.",
            "..JBBBBBBm..",
            "..mMMaaMMm..",
            "..hBBBBBBh..",
            "...JJ..JJ...",
        ],
    },
    "arcanist": {
        "primary": "#4338CA",
        "secondary": "#1E1B4B",
        "metal": "#818CF8",
        "accent": "#FBBF24",
        "skin": "#E2E8F0",
        "eye": "#22D3EE",
        "cape": "#312E81",
        "plume": False,
        "head": [
            "..hHH..........",
            "...hHHHHh......",
            "....JHHHHHh....",
            "...hHHHHHHHHh..",
            "..mAAAAAAAAAAm.",
            "hHHHHHHHHHHHHHH",
            ".JJDDDDDDDDDJJ.",
            "..JDDEWDDEWDJ..",
            "..JDDDDDDDDDJ..",
            "...JJDDDDDJJ...",
            "....aAAAAAa....",
        ],
        "torso": [
            ".hHHBBaBBHHh",
            ".JBBBBaBBBBh",
            "..JBBBaBBBh.",
            "..JBBBBBBBh.",
            "..aAAAAAAAa.",
            ".hBBBBaBBBBh",
            ".JBBa...aBBh",
        ],
    },
    "phantom": {
        "primary": "#312E81",
        "secondary": "#1F2937",
        "metal": "#CBD5E1",
        "accent": "#E11D48",
        "skin": "#E2E8F0",
        "eye": "#C084FC",
        "cape": None,
        "scarf_tail": True,
        "head": [
            "...M..M.MM.....",
            "..mMMmMMMMm....",
            "..hHHHHHHHHh...",
            ".JHHMMMMMMHHh..",
            ".JHHsSSSSSSHH..",
            ".JHHDEEsSEsDH..",
            ".JJHDDDDDDDDJ..",
            "..JJHHHHHHHHJ..",
            "..aaAAAAAAAAa..",
            ".aaaAAAAAAAAaa.",
            "...............",
        ],
        "torso": [
            "m.nBBBBBBBn.m",
            ".nBBaBBBBBBn.",
            "..nBBaBBBBn..",
            "..nBBBaBBBn..",
            "..mMMaaMMMm..",
            "..nBBn.nBBn..",
            "..nnn...nnn..",
        ],
    },
    "artificer": {
        "primary": "#C2410C",
        "secondary": "#78350F",
        "metal": "#94A3B8",
        "accent": "#FBBF24",
        "skin": "#F3C68F",
        "eye": "#38BDF8",
        "cape": None,
        "backpack": True,
        "head": [
            "....hHHHHHh....",
            "...hHHHHHHHHh..",
            "..JHHHHHHHHHHh.",
            "..aAAWaAAAWWAa.",
            "..aAEWaAAEWWaa.",
            "..sSSSSSSSSSSs.",
            "..sSSDSsSDSSSs.",
            "..sSSaAAAAaSSs.",
            "...aaAAAAAAaa..",
            "....aaAAAAaa...",
            "...............",
        ],
        "torso": [
            ".mMMBBBBBBMm",
            "mMBBnnnnnBBm",
            ".hBBnnnnnBBh",
            "..hBnnnnnBh.",
            "..aAAmmmAAa.",
            "..hBnnnnnBh.",
            "...nn...nn..",
        ],
    },
    "aegis": {
        "primary": "#0284C7",
        "secondary": "#CBD5E1",
        "metal": "#F8FAFC",
        "accent": "#F59E0B",
        "skin": "#FAD7A0",
        "eye": "#38BDF8",
        "cape": "#0369A1",
        "plume": False,
        "head": [
            "..W...aAa...W..",
            "..MWmMAAAMmWM..",
            "..aAAAAAAAAAa..",
            ".aAAAsSSSSAAa..",
            ".aAAsSSSSSSsAa.",
            ".aAsSSEsSSEsAa.",
            ".aAsSSSSSSSSaa.",
            ".aa..sSSSSs.aa.",
            ".....mMMMMm....",
            "...............",
            "...............",
        ],
        "torso": [
            "WMmMMMMMMMmMW",
            ".mMMMaAaMMMm.",
            "..mMMAAAmmM..",
            "..mMMaAaMMm..",
            "..aAAAAAAAa..",
            "..hBBmMmBBh..",
            "...mm...mm...",
        ],
    },
}


def draw_hero_frame(hero_id: str, anim: str, fi: int, total: int) -> PixelCanvas:
    spec = HERO_BLUEPRINTS[hero_id]
    c = PixelCanvas(32, 32)

    pr = ramp(spec["primary"])
    sc = ramp(spec["secondary"])
    mt = ramp(spec["metal"])
    ac = ramp(spec["accent"])
    sk = ramp(spec["skin"])
    ey = ramp(spec["eye"])
    cp = ramp(spec["cape"]) if spec.get("cape") else None

    t = fi / max(1, total)
    phase = t * math.tau

    cx = 16
    base_y = 28
    torso_dy = 0
    head_dy = 0
    lean_x = 0
    lx, ly = 0, 0
    rx, ry = 0, 0
    arm_dx, arm_dy = 0, 0
    blink = False

    if anim == "idle":
        torso_dy = -1 if fi in (1, 2) else 0
        head_dy = -1 if fi in (2, 3) else 0
        blink = (fi == 3)
    elif anim == "walk":
        # Crisp 6-frame bounce & alternating foot arc
        strides = [(-2, 0, 2, -1), (-1, -1, 1, 0), (1, -1, -1, 0), (2, 0, -2, -1), (1, 0, -1, -1), (-1, 0, 1, -1)]
        lx, ly, rx, ry = strides[fi % 6]
        torso_dy = -1 if fi in (1, 2, 4, 5) else 0
        head_dy = torso_dy + (-1 if fi in (2, 5) else 0)
        arm_dx = -lx // 2
    elif anim == "run":
        lean_x = 2
        strides = [(-3, -1, 3, -1), (-1, -2, 2, 0), (2, -1, -2, 0), (3, -1, -3, -1), (1, 0, -2, -2), (-2, 0, 1, -1)]
        lx, ly, rx, ry = strides[fi % 6]
        torso_dy = -2 if fi in (1, 4) else -1
        head_dy = torso_dy
        arm_dx = 1 if fi < 3 else -1
    elif anim == "attack":
        lean_x = [-1, 3, 2, 0][fi % 4]
        torso_dy = [0, -1, 0, 0][fi % 4]
        head_dy = torso_dy
        arm_dx = [-2, 4, 3, 1][fi % 4]
        arm_dy = [-2, 0, 1, 0][fi % 4]
        rx = 2 if fi in (1, 2) else 0
    elif anim == "shoot":
        lean_x = [-2, -1, 0][fi % 3]
        arm_dx = [-2, -1, 0][fi % 3]
        head_dy = -1 if fi == 0 else 0
    elif anim == "reload":
        torso_dy = [0, 1, 1, 0][fi % 4]
        head_dy = [0, 2, 1, 0][fi % 4]
        arm_dy = [0, -2, -3, 0][fi % 4]
        arm_dx = [0, 2, 1, 0][fi % 4]
    elif anim == "skill":
        torso_dy = [1, -2, -3, -3, -2, 0][fi % 6]
        head_dy = torso_dy
        arm_dy = -3 if fi in (1, 2, 3, 4) else 0
    elif anim == "hurt":
        lean_x = -2 if fi == 0 else -1
        torso_dy = -1 if fi == 0 else 0
        head_dy = torso_dy
    elif anim == "victory":
        torso_dy = [0, -3, -4, -1][fi % 4]
        head_dy = torso_dy
        arm_dy = -3 if fi in (1, 2) else -1
        ly = -1 if fi in (1, 2) else 0
        ry = -2 if fi in (1, 2) else 0
    elif anim == "death":
        if fi >= 3:
            # Dignified fallen hero pose on floor (with recognizable helm/cloak & subtle fade on last frame)
            alpha = 255 if fi < 5 else 185
            p_mid = (pr["mid"][0], pr["mid"][1], pr["mid"][2], alpha)
            p_dk = (pr["dk"][0], pr["dk"][1], pr["dk"][2], alpha)
            m_lt = (mt["lt"][0], mt["lt"][1], mt["lt"][2], alpha)
            a_lt = (ac["lt"][0], ac["lt"][1], ac["lt"][2], alpha)
            s_md = (sk["mid"][0], sk["mid"][1], sk["mid"][2], alpha)
            drop = 1 if fi >= 4 else 0
            # Pooled cloak/body
            c.oval(15, 26 + drop, 8, 2.2, (10, 8, 18, 110))
            if cp:
                c.rect(6, 22 + drop, 18, 26 + drop, (cp["mid"][0], cp["mid"][1], cp["mid"][2], alpha))
            c.rect(9, 21 + drop, 19, 25 + drop, p_mid)
            c.hline(9, 19, 25 + drop, p_dk)
            # Fallen head/helmet on right side
            c.rect(18, 19 + drop, 25, 25 + drop, m_lt if hero_id in ("vanguard", "aegis") else p_mid)
            c.rect(20, 21 + drop, 24, 24 + drop, s_md)
            c.hline(19, 23, 18 + drop, a_lt)
            # Boots on left
            c.rect(6, 23 + drop, 8, 25 + drop, (sc["dk"][0], sc["dk"][1], sc["dk"][2], alpha))
            c.selective_outline((17, 13, 28, alpha))
            return c
        torso_dy = fi * 2
        head_dy = fi * 2 + 1
        lean_x = -fi

    ox = cx + lean_x
    oy = base_y + torso_dy

    # 1. Cape / Back Gear (behind body)
    if cp is not None:
        billow = 2 if anim == "run" else (int(round(math.sin(phase) * 1.5)) if anim in ("walk", "skill", "victory") else 0)
        for cy_off in range(7):
            w_ext = cy_off // 2 + (1 if billow > 0 else 0)
            x_left = ox - 6 - w_ext - max(0, billow)
            c.hline(x_left, ox + 3, oy - 10 + cy_off, cp["mid"] if cy_off < 5 else cp["lt"])
            c.px(x_left, oy - 10 + cy_off, cp["dk"])

    if spec.get("scarf_tail"):
        wave = int(round(math.sin(phase * 1.5) * 1.5))
        tail_len = 6 if anim == "run" else 4
        for tx in range(tail_len):
            ty = oy - 12 + (tx // 2) + (wave if tx >= 2 else 0)
            c.rect(ox - 6 - tx, ty, ox - 5 - tx, ty + 1, ac["lt"] if tx < 2 else ac["mid"])

    if spec.get("backpack"):
        # Artificer clockwork boiler backpack with glowing gauge & steam puff
        c.rect(ox - 8, oy - 12, ox - 5, oy - 5, mt["dk"])
        c.rect(ox - 7, oy - 11, ox - 6, oy - 6, mt["mid"])
        c.rect(ox - 8, oy - 14, ox - 7, oy - 12, ac["mid"])  # brass chimney
        c.px(ox - 7, oy - 9, ey["spec"])  # cyan reactor gauge
        if fi % 2 == 1:
            c.px(ox - 8, oy - 16, WHITE)

    # 2. Animated Boots / Feet (3x3 pixel boots with highlight toe)
    boot_col = mt["dk"] if hero_id in ("vanguard", "aegis") else sc["dk"]
    boot_hi = mt["lt"] if hero_id in ("vanguard", "aegis") else sc["mid"]
    c.rect(ox - 4 + lx, base_y - 3 + ly, ox - 2 + lx, base_y - 1 + ly, boot_col)
    c.px(ox - 2 + lx, base_y - 3 + ly, boot_hi)
    c.rect(ox + 2 + rx, base_y - 3 + ry, ox + 4 + rx, base_y - 1 + ry, boot_col)
    c.px(ox + 4 + rx, base_y - 3 + ry, boot_hi)

    # Kinetic dust puff on run / attack lunge
    if (anim == "run" and fi in (0, 3)) or (anim == "attack" and fi == 1):
        c.rect(ox - 8, base_y - 2, ox - 6, base_y - 1, (203, 213, 225, 190))
        c.px(ox - 9, base_y - 3, WHITE)

    # 3. Sculpted Torso Matrix (12x7)
    cmap = {
        "H": pr["lt"], "h": pr["mid"], "J": pr["dk"],
        "B": pr["mid"],
        "M": mt["lt"], "m": mt["mid"], "n": sc["dk"],
        "A": ac["lt"], "a": ac["mid"],
        "S": sk["mid"], "s": sk["dk"],
        "D": (20, 16, 36, 255),
        "E": (20, 16, 36, 255) if blink else ey["spec"],
        "W": WHITE,
    }
    if anim == "hurt" and fi == 0:
        cmap["E"] = WHITE
    c.stamp(ox - 6, oy - 10, spec["torso"], cmap)

    # 4. Articulated Off-hand & Weapon-hand Gauntlets/Gloves
    hand_col = mt["mid"] if hero_id in ("vanguard", "aegis") else sk["mid"]
    c.rect(ox - 6, oy - 8 + arm_dy, ox - 5, oy - 6 + arm_dy, hand_col)
    c.rect(ox + 5 + arm_dx, oy - 8 + arm_dy, ox + 6 + arm_dx, oy - 6 + arm_dy, hand_col)

    # 5. Sculpted Chibi Head Matrix (15x11) with secondary motion lag
    hy = base_y + head_dy - 20
    c.stamp(ox - 7, hy, spec["head"], cmap)

    # Knight flowing crimson plume wave
    if spec.get("plume"):
        pw = 1 if fi in (1, 2) else 0
        c.rect(ox - 6 - pw, hy + 1, ox - 4 - pw, hy + 3, ac["mid"])
        c.px(ox - 7 - pw, hy + 2, ac["dk"])

    # 6. Selective Outline
    c.selective_outline()

    # 7. State-specific Pixel VFX Overlays
    if anim == "reload" and fi in (1, 2):
        # Visible ammo magazine / Aether cell click spark in front of hands
        c.rect(ox + 6, oy - 10, ox + 8, oy - 7, ac["lt"])
        c.px(ox + 7, oy - 11, WHITE)
    elif anim == "skill":
        # Ground arcane sigil ring + rising motes
        c.ring(ox, base_y - 1, 8 + (fi % 3), 2.5, ey["lt"])
        for k in range(4):
            ang = phase + k * (math.pi / 2.0)
            mx = int(ox + math.cos(ang) * 10)
            my = int(oy - 10 + math.sin(ang) * 6)
            c.px(mx, my, WHITE)
            c.px(mx, my + 1, ey["mid"])
    elif anim == "victory" and fi in (1, 2):
        for sx, sy in ((ox - 9, 5), (ox + 9, 5), (ox, 2)):
            c.px(sx, sy, WHITE)
            c.px(sx - 1, sy, ac["spec"])
            c.px(sx + 1, sy, ac["spec"])
    elif anim == "hurt" and fi == 0:
        c.white_hit_flash(0.76)

    return c


def generate_heroes_and_pet(manifest: list, only_ids: set[str] | None = None) -> None:
    anims = [
        ("idle", 4, 6),
        ("walk", 6, 10),
        ("run", 6, 13),
        ("attack", 4, 14),
        ("shoot", 3, 16),
        ("reload", 4, 8),
        ("skill", 6, 12),
        ("hurt", 2, 10),
        ("death", 6, 8),
        ("victory", 4, 8),
    ]
    for hid in ("vanguard", "deadeye", "arcanist", "phantom", "artificer", "aegis"):
        if only_ids is not None and hid not in only_ids:
            continue
        for anim, n, fps in anims:
            frames = [draw_hero_frame(hid, anim, i, n).img for i in range(n)]
            save_sheet(f"characters/{hid}/{hid}_{anim}.png", frames, manifest, "character", hid, anim, fps, hid, "PlayerController")

    # Loyal Allied Pet: Aether Pup (16x16 crystalline celestial wolf-fox cub!)
    az = ramp("#38BDF8")
    fur = ramp("#E0F2FE")
    gold = ramp("#FBBF24")
    for anim, n, fps in (("idle", 4, 6), ("walk", 4, 10), ("attack", 3, 12)):
        frames = []
        for fi in range(n):
            c = PixelCanvas(16, 16)
            bob = -1 if (anim == "walk" and fi in (1, 3)) or (anim == "idle" and fi == 2) else 0
            lunge = 2 if (anim == "attack" and fi == 1) else 0
            by = 14 + bob
            # Fluffy tail wagging
            ty = -1 if fi % 2 == 0 else 0
            c.rect(2 + lunge, by - 6 + ty, 4 + lunge, by - 4 + ty, az["lt"])
            c.px(2 + lunge, by - 6 + ty, WHITE)
            # Body & golden collar
            c.rect(4 + lunge, by - 5, 10 + lunge, by - 2, az["mid"])
            c.hline(5 + lunge, 9 + lunge, by - 5, az["lt"])
            c.vline(9 + lunge, by - 5, by - 2, gold["lt"])
            # Paws
            leg_shift = 1 if (anim == "walk" and fi % 2 == 1) else 0
            c.px(5 + lunge + leg_shift, by - 1, az["dk"])
            c.px(9 + lunge - leg_shift, by - 1, az["dk"])
            # Expressive fox-wolf head & twin crystal ears
            c.rect(8 + lunge, by - 9, 13 + lunge, by - 5, fur["mid"])
            c.hline(8 + lunge, 12 + lunge, by - 9, WHITE)
            c.vline(8 + lunge, by - 11, by - 9, az["lt"])
            c.vline(11 + lunge, by - 11, by - 9, az["spec"])
            c.px(11 + lunge, by - 7, OUTLINE_DARK)  # cute eye
            c.px(13 + lunge, by - 6, OUTLINE_DARK)  # nose
            c.selective_outline()
            frames.append(c.img)
        save_sheet(f"characters/pet/aether_pup_{anim}.png", frames, manifest, "pet", "aether_pup", anim, fps, "AetherPup", "SummonEntities")

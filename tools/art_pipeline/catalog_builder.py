#!/usr/bin/env python3
"""
Builds high-clarity 3x/2x nearest-neighbor Pixel-Art Visual Catalog Sheets in assets/catalog/
covering all 6 Heroes, 6 NPCs, 20 Enemies, 5 Multi-Phase Bosses, 56 Weapons, 12 Skills & 16 Buffs!
"""

from PIL import Image, ImageDraw
from .canvas import ASSETS, hex_rgba, safe_save_png


def _paste_first_frame(board: Image.Image, rel_path: str, cell_w: int, cell_h: int, dst_x: int, dst_y: int, scale: int = 3) -> None:
    p = ASSETS / rel_path
    if not p.exists():
        return
    im = Image.open(p).convert("RGBA")
    frame0 = im.crop((0, 0, min(cell_w, im.width), min(cell_h, im.height)))
    up = frame0.resize((cell_w * scale, cell_h * scale), Image.Resampling.NEAREST)
    board.alpha_composite(up, (dst_x, dst_y))


def build_visual_catalog(manifest: list) -> None:
    cat_dir = ASSETS / "catalog"
    cat_dir.mkdir(parents=True, exist_ok=True)
    bg_col = hex_rgba("#120E20")
    card_col = hex_rgba("#1E1833")
    border_col = hex_rgba("#475569")
    gold_col = hex_rgba("#FBBF24")

    # 1. Heroes (6) + NPCs (6) Showcase
    b1 = Image.new("RGBA", (780, 290), bg_col)
    d1 = ImageDraw.Draw(b1)
    d1.rectangle([4, 4, 775, 285], outline=gold_col, width=2)
    heroes = ["vanguard", "deadeye", "arcanist", "phantom", "artificer", "aegis"]
    for i, hid in enumerate(heroes):
        x = 20 + i * 124
        d1.rectangle([x, 18, x + 108, 134], fill=card_col, outline=border_col, width=1)
        _paste_first_frame(b1, f"characters/{hid}/{hid}_idle.png", 32, 32, x + 6, 26, scale=3)
    npcs = ["npc_merchant", "npc_blacksmith", "npc_medic", "npc_mystic", "npc_warden", "npc_archivist"]
    for i, nid in enumerate(npcs):
        x = 20 + i * 124
        d1.rectangle([x, 152, x + 108, 268], fill=card_col, outline=border_col, width=1)
        _paste_first_frame(b1, f"npcs/{nid}/{nid}_idle.png", 32, 32, x + 6, 160, scale=3)
    safe_save_png(b1, cat_dir / "catalog_heroes_and_npcs.png")

    # 2. All 20 Enemies + 5 Bosses Showcase
    from .enemy_boss_assets import ENEMY_LIST, BOSS_LIST
    b2 = Image.new("RGBA", (960, 520), bg_col)
    d2 = ImageDraw.Draw(b2)
    d2.rectangle([4, 4, 955, 515], outline=gold_col, width=2)
    for i, (eid, bio, sz) in enumerate(ENEMY_LIST):
        col_i = i % 10
        row_i = i // 10
        x = 16 + col_i * 93
        y = 16 + row_i * 108
        d2.rectangle([x, y, x + 86, y + 98], fill=card_col, outline=border_col, width=1)
        sc = 1 if sz == 48 else 2
        _paste_first_frame(b2, f"enemies/{bio}/{eid}/{eid}_idle.png", sz, sz, x + (86 - sz * sc) // 2, y + (98 - sz * sc) // 2, scale=sc)
    for i, (bid, sz) in enumerate(BOSS_LIST):
        x = 16 + i * 186
        y = 248
        d2.rectangle([x, y, x + 176, y + 250], fill=card_col, outline=gold_col, width=1)
        sc = 2 if sz == 64 else 1
        _paste_first_frame(b2, f"bosses/{bid}/{bid}_idle.png", sz, sz, x + (176 - sz * sc) // 2, y + (250 - sz * sc) // 2, scale=sc)
    safe_save_png(b2, cat_dir / "catalog_enemies_and_bosses.png")

    # 3. All 56 Weapons + 12 Skills + 16 Buffs Showcase!
    from .weapon_vfx_assets import WEAPON_LIST
    b3 = Image.new("RGBA", (860, 720), bg_col)
    d3 = ImageDraw.Draw(b3)
    d3.rectangle([4, 4, 855, 715], outline=gold_col, width=2)
    for i, (wid, cat, *_rest) in enumerate(WEAPON_LIST):
        col_i = i % 8
        row_i = i // 8
        x = 16 + col_i * 104
        y = 16 + row_i * 76
        d3.rectangle([x, y, x + 96, y + 68], fill=card_col, outline=border_col, width=1)
        fh = 64 if cat in ("melee", "magic") else 32
        sc = 1
        _paste_first_frame(b3, f"weapons/{cat}/{wid}.png", 64, fh, x + 16, y + (68 - fh * sc) // 2, scale=sc)

    skills = [
        "seismic_rush", "volcanic_rupture", "piercing_barrage", "orbital_snipe",
        "frost_nova", "stellar_orbs", "shadow_veil", "dimensional_blink",
        "auto_turret", "sentinel_drone", "sanctuary_dome", "vital_sanctuary",
    ]
    for i, sid in enumerate(skills):
        x = 16 + i * 68
        _paste_first_frame(b3, f"ui/icons_skills/{sid}.png", 24, 24, x, 566, scale=2)

    buffs = [
        "iron_vitality", "reinforced_plates", "lightning_step", "high_impact",
        "quick_trigger", "eagle_eye", "arcane_flow", "focused_mind",
        "deflecting_blade", "ricochet_rounds", "elemental_mastery", "trap_immunity",
        "blast_shield", "third_holster", "aether_siphon", "critical_overload",
    ]
    for i, bid in enumerate(buffs):
        x = 16 + i * 52
        _paste_first_frame(b3, f"ui/icons_buffs/{bid}.png", 24, 24, x, 636, scale=2)
    safe_save_png(b3, cat_dir / "catalog_weapons_and_icons.png")

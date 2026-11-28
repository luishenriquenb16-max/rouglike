#!/usr/bin/env python3
"""
Hand-crafted 2.5D Dungeon Tilesets & Interactive Props for ALL 5 DISTINCT WORLDS:
1. Ancient Forest (forest) — Moss-covered sylvan ruins, emerald runes, vine-wrapped crates, druid sconces
2. Shadow Caverns & Crypt (crypt) — Subterranean purple-slate & crystal masonry, iron sconces
3. Mechanical Fortress (bay) — Riveted industrial steel & brass bulkheads, deck grates, lanterns
4. Arcane Temple (citadel) — Astral titanium monoliths, glowing cyan conduits, golden trim
5. The Abyss (abyss) — Fractured obsidian void-basalt, glowing crimson fissures, eldritch pylons

Includes 16-state NSEW wall_top_autotile.png AND both horizontal (door_gate.png) and vertical (door_gate_v.png)
portcullis gates so N, S, E, and W room entrances align with 100% architectural precision!
"""

from .canvas import PixelCanvas, hex_rgba, ramp, mix_col, save_sheet, OUTLINE_DARK, WHITE


BIOME_SPECS = {
    "forest": {
        "floor": "#1F3024",
        "floor_alt": "#263B2D",
        "wall_void": "#0B140E",
        "wall_rim": "#5A7D60",
        "wall_face": "#3E5944",
        "accent": "#4ADE80",
        "moss": "#16A34A",
        "torch": "#4ADE80",
        "crate": "#854D0E",
        "crate_trim": "#4ADE80",
    },
    "crypt": {
        "floor": "#29203B",
        "floor_alt": "#33284A",
        "wall_void": "#110D1B",
        "wall_rim": "#6E5A94",
        "wall_face": "#4E3E6E",
        "accent": "#9333EA",
        "moss": "#3F6212",
        "torch": "#FB923C",
        "crate": "#92400E",
        "crate_trim": "#64748B",
    },
    "bay": {
        "floor": "#1F3142",
        "floor_alt": "#283E54",
        "wall_void": "#0D1620",
        "wall_rim": "#6987A3",
        "wall_face": "#486178",
        "accent": "#38BDF8",
        "moss": "#B45309",
        "torch": "#FACC15",
        "crate": "#78350F",
        "crate_trim": "#B45309",
    },
    "citadel": {
        "floor": "#1D2536",
        "floor_alt": "#263147",
        "wall_void": "#0B1019",
        "wall_rim": "#607596",
        "wall_face": "#3F4F6B",
        "accent": "#22D3EE",
        "moss": "#F59E0B",
        "torch": "#22D3EE",
        "crate": "#334155",
        "crate_trim": "#22D3EE",
    },
    "abyss": {
        "floor": "#241320",
        "floor_alt": "#2E1829",
        "wall_void": "#0E060D",
        "wall_rim": "#7A3052",
        "wall_face": "#521D37",
        "accent": "#FF3B6B",
        "moss": "#A855F7",
        "torch": "#FF3B6B",
        "crate": "#3B182C",
        "crate_trim": "#FF3B6B",
    },
}


def _make_floor_variants(bid: str, sp: dict) -> list:
    fl = ramp(sp["floor"])
    fl2 = ramp(sp["floor_alt"])
    acc = ramp(sp["accent"])
    moss = ramp(sp["moss"])
    frames = []

    for idx in range(6):
        c = PixelCanvas(16, 16, fl["mid"] if idx % 2 == 0 else fl2["mid"])
        base = fl if idx % 2 == 0 else fl2
        c.hline(0, 15, 0, mix_col(base["mid"], base["lt"], 0.45))
        c.vline(0, 0, 15, mix_col(base["mid"], base["lt"], 0.35))
        c.hline(0, 15, 15, mix_col(base["mid"], base["dk"], 0.55))
        c.vline(15, 0, 15, mix_col(base["mid"], base["dk"], 0.55))
        c.px(0, 0, base["dk"])
        c.px(15, 0, base["dk"])
        c.px(0, 15, base["dk"])

        if idx == 1:
            c.hline(1, 14, 7, mix_col(base["mid"], base["dk"], 0.5))
            c.hline(1, 14, 8, mix_col(base["mid"], base["lt"], 0.35))
            c.vline(8, 1, 7, mix_col(base["mid"], base["dk"], 0.45))
        elif idx == 2:
            for x, y in ((4, 3), (5, 4), (6, 5), (6, 6), (7, 7), (8, 7), (9, 8), (8, 9), (7, 10)):
                c.px(x, y, mix_col(base["mid"], acc["mid"], 0.45) if bid == "abyss" else base["dk"])
                c.px(x + 1, y, mix_col(base["mid"], base["lt"], 0.3))
        elif idx == 3:
            if bid in ("forest", "crypt"):
                for x, y in ((2, 2), (3, 2), (2, 3), (3, 3), (12, 12), (13, 12)):
                    c.px(x, y, mix_col(base["mid"], moss["lt" if bid == "forest" else "mid"], 0.62))
            elif bid == "bay":
                for rx, ry in ((2, 2), (13, 2), (2, 13), (13, 13)):
                    c.px(rx, ry, base["lt"])
                    c.px(rx, ry + 1 if ry < 13 else ry - 1, base["dk"])
            else:
                c.hline(4, 11, 8, mix_col(base["mid"], acc["mid"], 0.42))
        elif idx == 4:
            c.box_outline(3, 3, 12, 12, mix_col(base["mid"], base["dk"], 0.45))
            c.hline(4, 11, 4, mix_col(base["mid"], base["lt"], 0.35))
        elif idx == 5:
            c.hline(2, 6, 2, mix_col(base["mid"], base["lt"], 0.28))
            c.hline(9, 13, 13, mix_col(base["mid"], base["dk"], 0.35))
            c.px(12, 3, mix_col(base["mid"], acc["mid"], 0.32))

        frames.append(c.img)
    return frames


def _make_wall_autotile_16(bid: str, sp: dict) -> list:
    void_col = hex_rgba(sp["wall_void"])
    rim = ramp(sp["wall_rim"])
    acc = ramp(sp["accent"])
    frames = []

    for mask in range(16):
        c = PixelCanvas(16, 16, void_col)
        c.px(4, 4, mix_col(void_col, rim["dk2"], 0.32))
        c.px(11, 11, mix_col(void_col, rim["dk2"], 0.32))

        n = (mask & 1) != 0
        e = (mask & 2) != 0
        s = (mask & 4) != 0
        w = (mask & 8) != 0

        if n:
            c.rect(0, 0, 15, 4, rim["mid"])
            c.hline(0, 15, 0, OUTLINE_DARK)
            c.hline(0, 15, 1, rim["lt"])
            c.hline(0, 15, 4, rim["dk2"])
            for jx in (0, 8):
                c.vline(jx, 1, 3, rim["dk"])
        if s:
            c.rect(0, 11, 15, 15, rim["mid"])
            c.hline(0, 15, 11, rim["dk2"])
            c.hline(0, 15, 12, rim["lt"])
            c.hline(0, 15, 15, OUTLINE_DARK)
            for jx in (4, 12):
                c.vline(jx, 12, 14, rim["dk"])
        if e:
            c.rect(11, 0, 15, 15, rim["mid"])
            c.vline(15, 0, 15, OUTLINE_DARK)
            c.vline(14, 0, 15, rim["lt"])
            c.vline(11, 0, 15, rim["dk2"])
            for jy in (3, 11):
                c.hline(12, 14, jy, rim["dk"])
        if w:
            c.rect(0, 0, 4, 15, rim["mid"])
            c.vline(0, 0, 15, OUTLINE_DARK)
            c.vline(1, 0, 15, rim["dk"])
            c.vline(3, 0, 15, rim["lt"])
            c.vline(4, 0, 15, rim["dk2"])
            for jy in (5, 13):
                c.hline(1, 3, jy, rim["dk"])

        if n and e:
            c.rect(11, 1, 14, 4, rim["lt"])
            c.px(13, 2, acc["lt"] if bid in ("citadel", "abyss", "forest") else rim["spec"])
        if n and w:
            c.rect(1, 1, 4, 4, rim["lt"])
            c.px(2, 2, acc["lt"] if bid in ("citadel", "abyss", "forest") else rim["spec"])
        if s and e:
            c.rect(11, 11, 14, 14, rim["lt"])
        if s and w:
            c.rect(1, 11, 4, 14, rim["lt"])

        frames.append(c.img)
    return frames


def _make_wall_front_variants(bid: str, sp: dict) -> list:
    void_col = hex_rgba(sp["wall_void"])
    rim = ramp(sp["wall_rim"])
    wf = ramp(sp["wall_face"])
    acc = ramp(sp["accent"])
    moss = ramp(sp["moss"])
    frames = []

    for idx in range(4):
        c = PixelCanvas(16, 24, wf["mid"])
        c.rect(0, 0, 15, 2, void_col)
        c.hline(0, 15, 2, rim["dk2"])
        c.rect(0, 3, 15, 6, rim["mid"])
        c.hline(0, 15, 3, rim["lt"])
        c.px(3, 3, rim["spec"])
        c.px(11, 3, rim["spec"])
        c.vline(7, 3, 6, rim["dk"])
        c.hline(0, 15, 7, OUTLINE_DARK)

        c.rect(0, 8, 15, 14, wf["mid"])
        c.hline(0, 15, 8, wf["lt"])
        c.vline(0, 8, 14, wf["lt"])
        c.vline(15, 8, 14, wf["dk"])
        c.vline(8, 8, 14, wf["dk2"])
        c.vline(9, 8, 14, wf["lt"])
        c.hline(0, 15, 15, wf["dk2"])

        c.rect(0, 16, 15, 22, wf["dk"])
        c.hline(0, 15, 16, wf["mid"])
        c.vline(3, 16, 22, wf["dk2"])
        c.vline(4, 16, 22, wf["mid"])
        c.vline(12, 16, 22, wf["dk2"])
        c.hline(0, 15, 22, wf["dk2"])
        c.hline(0, 15, 23, OUTLINE_DARK)

        if bid == "forest":
            # Lush hanging sylvan vines & glowing druid emerald sigils
            if idx in (0, 1):
                for mx, mh in ((1, 4), (2, 7), (3, 3), (11, 5), (12, 8), (13, 3)):
                    c.vline(mx, 8, 8 + mh, moss["mid"])
                    c.px(mx, 8, moss["lt"])
            elif idx == 2:
                c.rect(5, 10, 8, 13, acc["mid"])
                c.px(6, 11, WHITE)
        elif bid == "crypt":
            if idx == 1:
                for mx, mh in ((2, 3), (3, 5), (4, 2), (12, 3), (13, 4)):
                    c.vline(mx, 8, 8 + mh, moss["mid"])
                    c.px(mx, 8, moss["lt"])
            elif idx == 2:
                c.rect(3, 10, 5, 13, acc["mid"])
                c.px(4, 11, acc["spec"])
            elif idx == 3:
                c.line(11, 9, 13, 13, OUTLINE_DARK)
                c.px(12, 12, wf["lt"])
        elif bid == "bay":
            for rx in (2, 13):
                c.px(rx, 9, moss["lt"])
                c.px(rx, 13, moss["lt"])
            if idx == 1:
                c.ring(4, 11, 2.2, 2.2, moss["lt"])
                c.px(4, 11, acc["lt"])
            elif idx == 2:
                c.rect(2, 10, 6, 12, moss["mid"])
                c.hline(2, 6, 10, moss["lt"])
        elif bid == "citadel":
            c.hline(0, 15, 6, moss["mid"])
            if idx in (1, 3):
                c.hline(2, 13, 11, acc["mid"])
                c.hline(5, 10, 11, WHITE)
            elif idx == 2:
                c.rect(6, 9, 9, 13, acc["dk"])
                c.rect(7, 10, 8, 12, acc["spec"])
        else:  # abyss
            # Blazing crimson void veins & eldritch eye-slit runes!
            if idx in (1, 3):
                c.line(2, 9, 7, 14, acc["spec"])
                c.line(8, 16, 13, 21, acc["mid"])
            elif idx == 2:
                c.oval(7.5, 11, 3.0, 1.8, acc["spec"])
                c.px(7, 11, WHITE)

        frames.append(c.img)
    return frames


def _make_crate(sp: dict) -> list:
    c = PixelCanvas(16, 16)
    wood = ramp(sp["crate"])
    trim = ramp(sp["crate_trim"])
    c.rect(2, 1, 13, 5, wood["lt"])
    c.hline(2, 13, 1, wood["spec"])
    c.vline(5, 1, 5, wood["mid"])
    c.vline(10, 1, 5, wood["mid"])
    c.rect(2, 6, 13, 14, wood["mid"])
    c.hline(2, 13, 6, wood["dk"])
    c.rect(3, 7, 12, 13, wood["dk"])
    c.line(3, 13, 12, 7, wood["mid"])
    c.line(3, 12, 11, 7, wood["lt"])
    c.hline(4, 11, 10, wood["dk2"])
    for sx, sy in ((2, 2), (13, 2), (2, 6), (13, 6), (2, 13), (13, 13)):
        c.px(sx, sy, trim["lt"])
    c.selective_outline()
    return [c.img]


def _make_explosive_barrel() -> list:
    c = PixelCanvas(16, 20)
    red = ramp("#DC2626")
    steel = ramp("#64748B")
    gold = ramp("#FBBF24")
    c.oval(7.5, 4, 5.2, 2.2, red["lt"])
    c.rect(3, 4, 12, 16, red["mid"])
    c.rect(3, 5, 4, 16, red["dk"])
    c.rect(5, 5, 7, 16, red["lt"])
    c.rect(11, 5, 12, 16, red["dk2"])
    c.oval(7.5, 16, 5.0, 2.0, red["dk"])
    c.ring(7.5, 4, 5.2, 2.2, steel["lt"])
    for hy in (7, 14):
        c.hline(3, 12, hy, steel["lt"])
        c.hline(3, 12, hy + 1, steel["dk"])
    c.stamp(6, 9, ["..G.", ".GWG", ".GGG", "..G."], {"G": gold["lt"], "W": WHITE})
    c.px(8, 2, gold["spec"])
    c.px(9, 1, WHITE)
    c.selective_outline()
    return [c.img]


def _make_pillar(bid: str, sp: dict) -> list:
    c = PixelCanvas(16, 28)
    st = ramp(sp["wall_rim"])
    wf = ramp(sp["wall_face"])
    acc = ramp(sp["accent"])
    c.rect(1, 2, 14, 5, st["mid"])
    c.hline(2, 13, 1, st["lt"])
    c.hline(1, 14, 2, st["spec"])
    c.hline(1, 14, 6, OUTLINE_DARK)
    c.rect(3, 7, 12, 22, wf["mid"])
    c.vline(3, 7, 22, wf["dk"])
    c.vline(5, 7, 22, st["lt"])
    c.vline(8, 7, 22, wf["dk2"])
    c.vline(10, 7, 22, wf["lt"])
    c.vline(12, 7, 22, wf["dk2"])
    c.rect(6, 12, 9, 15, acc["dk"])
    c.rect(7, 13, 8, 14, acc["spec"] if bid != "bay" else hex_rgba("#FBBF24"))
    c.rect(2, 22, 13, 24, st["mid"])
    c.hline(2, 13, 22, st["lt"])
    c.rect(1, 24, 14, 26, wf["dk"])
    c.selective_outline()
    return [c.img]


def _make_chest_sheet(cname: str, body_hex: str, trim_hex: str, gem_hex: str) -> list:
    body = ramp(body_hex)
    trim = ramp(trim_hex)
    gem = ramp(gem_hex)
    frames = []
    for fi in range(4):
        c = PixelCanvas(24, 24)
        lift = [0, 2, 5, 6][fi]
        c.rect(4, 12, 19, 20, body["mid"])
        c.rect(4, 12, 6, 20, body["dk"])
        c.rect(7, 13, 16, 19, body["dk"] if fi == 0 else body["mid"])
        c.hline(4, 19, 20, body["dk2"])
        c.rect(5, 12, 6, 20, trim["mid"])
        c.vline(5, 12, 19, trim["lt"])
        c.rect(17, 12, 18, 20, trim["mid"])
        c.vline(17, 12, 19, trim["lt"])
        c.hline(4, 19, 12, trim["dk"])
        if fi >= 2:
            c.rect(5, 12 - lift + 2, 18, 12, gem["mid"])
            c.rect(7, 12 - lift + 3, 16, 11, gem["spec"])
            c.hline(9, 14, 10, WHITE)
        ly = 7 - lift
        c.rect(5, ly, 18, ly + 1, body["lt"])
        c.rect(4, ly + 1, 19, ly + 4, body["mid"])
        c.hline(6, 17, ly, body["spec"])
        c.hline(4, 19, ly + 4, trim["mid"])
        c.rect(5, ly, 6, ly + 4, trim["lt"])
        c.rect(17, ly, 18, ly + 4, trim["lt"])
        lock_y = 10 - (lift // 2)
        c.rect(10, lock_y, 13, lock_y + 3, trim["lt"])
        c.rect(11, lock_y + 1, 12, lock_y + 2, gem["spec"] if cname != "chest_wood" else OUTLINE_DARK)
        c.selective_outline()
        c.oval(11.5, 21.5, 8.5, 1.8, (10, 8, 18, 95))
        frames.append(c.img)
    return frames


def generate_tilesets_and_props(manifest: list) -> None:
    for bid, sp in BIOME_SPECS.items():
        save_sheet(f"tilesets/{bid}/floor_tiles.png", _make_floor_variants(bid, sp), manifest, "tileset", bid, "floor_variants", 1, bid, "DungeonRun")

        auto16 = _make_wall_autotile_16(bid, sp)
        save_sheet(f"tilesets/{bid}/wall_top.png", [auto16[0]], manifest, "tileset", bid, "wall_top", 1, bid, "DungeonRun")
        save_sheet(f"tilesets/{bid}/wall_top_autotile.png", auto16, manifest, "tileset", bid, "wall_top_autotile", 1, bid, "DungeonRun")

        wf_vars = _make_wall_front_variants(bid, sp)
        save_sheet(f"tilesets/{bid}/wall_front.png", [wf_vars[0]], manifest, "tileset", bid, "wall_front", 1, bid, "DungeonRun")
        save_sheet(f"tilesets/{bid}/wall_front_variants.png", wf_vars, manifest, "tileset", bid, "wall_front_variants", 1, bid, "DungeonRun")

        # 4A. Horizontal Portcullis Gate (North / South walls — 4f, 16x16)
        steel = ramp("#CBD5E1")
        gold = ramp("#F59E0B")
        acc = ramp(sp["accent"])
        gframes = []
        for i in range(4):
            c = PixelCanvas(16, 16)
            c.rect(0, 12, 15, 14, OUTLINE_DARK)
            c.hline(0, 15, 13, steel["dk2"])
            h = [1, 5, 10, 13][i]
            for bx in (2, 7, 12):
                if h > 1:
                    c.rect(bx, 13 - h, bx + 1, 12, steel["mid"])
                    c.vline(bx, 13 - h + 1, 12, steel["lt"])
                    tip_col = hex_rgba("#FF2A4B") if i == 3 else acc["lt"]
                    c.hline(bx, bx + 1, 13 - h, tip_col)
                    c.px(bx, max(0, 13 - h - 1), WHITE if i == 3 else gold["lt"])
            if i >= 2:
                c.hline(0, 15, 13 - h // 2, gold["mid"])
            c.selective_outline()
            gframes.append(c.img)
        save_sheet(f"tilesets/{bid}/door_gate.png", gframes, manifest, "tileset", bid, "door_gate", 14, bid, "WorldProps")

        # 4B. Vertical Portcullis Gate (East / West walls — upright iron spikes aligned N-S along center X=7..8!)
        gv_frames = []
        for i in range(4):
            c = PixelCanvas(16, 16)
            c.rect(6, 0, 9, 15, OUTLINE_DARK)
            c.vline(7, 0, 15, steel["dk2"])
            h = [0, 3, 6, 9][i]
            for by in (2, 7, 12):
                if h > 0:
                    c.rect(6, max(0, by - h // 2), 9, by + 2, steel["mid"])
                    c.vline(7, max(0, by - h // 2), by + 2, steel["lt"])
                    c.hline(6, 9, max(0, by - h // 2), hex_rgba("#FF2A4B") if i == 3 else acc["lt"])
                    c.px(7, max(0, by - h // 2), WHITE)
            if i >= 2:
                c.vline(8, 0, 15, gold["mid"])
            c.selective_outline()
            gv_frames.append(c.img)
        save_sheet(f"tilesets/{bid}/door_gate_v.png", gv_frames, manifest, "tileset", bid, "door_gate_v", 14, bid, "WorldProps")

        save_sheet(f"tilesets/{bid}/crate.png", _make_crate(sp), manifest, "tileset", bid, "crate", 1, bid, "WorldProps")
        save_sheet(f"tilesets/{bid}/barrel_explosive.png", _make_explosive_barrel(), manifest, "tileset", bid, "barrel_explosive", 1, "HazardRed", "WorldProps")
        save_sheet(f"tilesets/{bid}/pillar.png", _make_pillar(bid, sp), manifest, "tileset", bid, "pillar", 1, bid, "DungeonRun")

        fl = ramp(sp["floor"])
        sp_frames = []
        for i in range(3):
            c = PixelCanvas(16, 16, fl["dk"])
            c.box_outline(0, 0, 15, 15, fl["dk2"])
            c.box_outline(1, 1, 14, 14, mix_col(fl["mid"], steel["dk"], 0.4))
            for sx, sy in ((4, 6), (11, 6), (4, 13), (11, 13)):
                c.rect(sx - 1, sy - 1, sx + 1, sy, OUTLINE_DARK)
                if i == 1:
                    c.hline(sx - 1, sx + 1, sy - 2, hex_rgba("#F59E0B"))
                    c.px(sx, sy - 3, WHITE)
                elif i == 2:
                    c.vline(sx - 1, sy - 4, sy - 1, steel["lt"])
                    c.vline(sx, sy - 5, sy - 1, WHITE)
                    c.vline(sx + 1, sy - 4, sy - 1, steel["dk"])
                    c.px(sx, sy - 6, hex_rgba("#FF2A4B"))
            sp_frames.append(c.img)
        save_sheet(f"tilesets/{bid}/spikes.png", sp_frames, manifest, "tileset", bid, "spikes", 8, bid, "WorldProps")

        tc = ramp(sp["torch"])
        iron = ramp("#475569")
        t_frames = []
        for i in range(4):
            c = PixelCanvas(16, 16)
            c.rect(5, 9, 10, 11, iron["lt"])
            c.rect(6, 11, 9, 13, iron["mid"])
            c.rect(7, 13, 8, 15, iron["dk"])
            c.px(5, 9, hex_rgba("#FBBF24"))
            c.px(10, 9, hex_rgba("#FBBF24"))
            sway = -1 if i == 1 else (1 if i == 3 else 0)
            tall = 1 if i % 2 == 0 else 0
            c.oval(7.5 + sway * 0.5, 6.5 - tall * 0.5, 3.0, 3.2 + tall * 0.5, tc["mid"])
            c.oval(7.5 + sway * 0.5, 7.2, 1.8, 2.0, WHITE)
            c.px(7 + sway, 2 - tall + 1, tc["spec"])
            c.px(6 if i % 2 == 0 else 9, 1 + (i % 2), tc["lt"])
            c.selective_outline()
            t_frames.append(c.img)
        save_sheet(f"tilesets/{bid}/torch.png", t_frames, manifest, "tileset", bid, "torch", 10, bid, "WorldProps")

    for cname, body_h, trim_h, gem_h in (
        ("chest_wood", "#92400E", "#94A3B8", "#FBBF24"),
        ("chest_blue", "#1D4ED8", "#93C5FD", "#22D3EE"),
        ("chest_gold", "#B45309", "#FDE047", "#38BDF8"),
        ("chest_boss", "#6B21A8", "#FBBF24", "#FF2A4B"),
    ):
        save_sheet(f"tilesets/common/{cname}.png", _make_chest_sheet(cname, body_h, trim_h, gem_h), manifest, "prop", cname, "open", 10, cname, "ChestEntity")

    for pname, sz, col_h in (
        ("coin", 12, "#FBBF24"),
        ("energy_orb", 12, "#38BDF8"),
        ("crystal", 16, "#C084FC"),
    ):
        r = ramp(col_h)
        frames = []
        for fi in range(4):
            c = PixelCanvas(sz, sz)
            mid = sz // 2
            w_rad = [4, 2.6, 1.2, 2.6][fi]
            if pname == "crystal":
                hw = [4, 3, 1, 3][fi]
                for y in range(2, sz - 2):
                    dy = abs(y - mid + 0.5)
                    cur_w = max(0, int(round(hw * (1.0 - dy / (mid - 1.5)))))
                    c.hline(mid - cur_w, mid + cur_w - 1, y, r["lt"] if y < mid else r["mid"])
                c.vline(mid - 1, 3, mid, WHITE)
            elif pname == "energy_orb":
                rad = 3.6 if fi % 2 == 0 else 4.1
                c.oval(mid - 0.5, mid - 0.5, rad, rad, r["mid"])
                c.oval(mid - 0.8, mid - 0.8, rad * 0.55, rad * 0.55, WHITE)
            else:
                c.oval(mid - 0.5, mid - 0.5, w_rad, 4.2, r["mid"])
                if w_rad >= 2:
                    c.vline(mid - 1, mid - 2, mid + 1, WHITE)
            c.selective_outline()
            frames.append(c.img)
        save_sheet(f"tilesets/common/{pname}.png", frames, manifest, "pickup", pname, "spin", 10, col_h, "MagneticPickup")

    for pot, liq_h in (("potion_hp", "#EF4444"), ("potion_energy", "#0EA5E9")):
        c = PixelCanvas(16, 16)
        liq = ramp(liq_h)
        glass = ramp("#E2E8F0")
        cork = ramp("#B45309")
        c.rect(6, 1, 9, 2, cork["mid"])
        c.rect(5, 3, 10, 4, glass["lt"])
        c.rect(6, 4, 9, 6, glass["mid"])
        c.oval(7.5, 10.5, 4.5, 4.2, glass["mid"])
        c.oval(7.5, 11.0, 3.6, 3.2, liq["mid"])
        c.hline(5, 9, 9, liq["lt"])
        c.px(5, 9, WHITE)
        c.px(5, 10, WHITE)
        c.selective_outline()
        save_sheet(f"tilesets/common/{pot}.png", [c.img], manifest, "pickup", pot, "static", 1, liq_h, "MagneticPickup")

    ped = PixelCanvas(16, 16)
    st = ramp("#64748B")
    cloth = ramp("#7F1D1D")
    gold = ramp("#FBBF24")
    ped.rect(2, 4, 13, 6, st["lt"])
    ped.rect(4, 4, 11, 6, cloth["mid"])
    ped.hline(4, 11, 6, gold["lt"])
    ped.rect(4, 7, 11, 12, st["mid"])
    ped.vline(5, 7, 12, st["lt"])
    ped.rect(2, 12, 13, 14, st["dk"])
    ped.selective_outline()
    save_sheet("tilesets/common/shop_pedestal.png", [ped.img], manifest, "prop", "shop_pedestal", "static", 1, "Pedestal", "ShopPedestal")

    fg = PixelCanvas(24, 24)
    ir = ramp("#475569")
    mag = ramp("#F97316")
    fg.rect(5, 17, 18, 20, ir["dk"])
    fg.rect(8, 12, 15, 17, ir["mid"])
    fg.rect(2, 8, 20, 12, ir["lt"])
    fg.hline(3, 19, 8, WHITE)
    fg.rect(19, 9, 22, 11, ir["mid"])
    fg.hline(7, 16, 10, mag["spec"])
    fg.selective_outline()
    fg.oval(11.5, 21.5, 8.5, 1.8, (10, 8, 18, 95))
    save_sheet("tilesets/common/forge_anvil.png", [fg.img], manifest, "prop", "forge_anvil", "static", 1, "Forge", "SpecialNpcProp")

    st_c = PixelCanvas(24, 24)
    mb = ramp("#94A3B8")
    pr = ramp("#A855F7")
    st_c.rect(5, 18, 18, 21, mb["dk"])
    st_c.rect(7, 16, 16, 18, mb["mid"])
    for wy in range(6, 15):
        st_c.hline(3, 7, wy, mb["lt"] if wy < 10 else mb["mid"])
        st_c.hline(16, 20, wy, mb["lt"] if wy < 10 else mb["mid"])
    st_c.rect(9, 6, 14, 16, mb["lt"])
    st_c.oval(11.5, 4.5, 2.5, 2.5, mb["spec"])
    st_c.oval(11.5, 11.5, 2.5, 2.5, pr["lt"])
    st_c.px(11, 11, WHITE)
    st_c.selective_outline()
    st_c.oval(11.5, 22, 8.0, 1.6, (10, 8, 18, 95))
    save_sheet("tilesets/common/statue.png", [st_c.img], manifest, "prop", "statue", "static", 1, "Statue", "SpecialNpcProp")

    fn = PixelCanvas(32, 32)
    wa = ramp("#22D3EE")
    fn.oval(15.5, 22, 12, 5.5, mb["dk"])
    fn.oval(15.5, 20.5, 11.5, 5.0, mb["lt"])
    fn.oval(15.5, 20.5, 9.5, 3.6, wa["mid"])
    fn.hline(9, 21, 20, wa["spec"])
    fn.rect(13, 9, 18, 20, mb["mid"])
    fn.vline(14, 9, 19, mb["lt"])
    fn.oval(15.5, 7, 3.5, 3.5, wa["lt"])
    fn.oval(15.5, 7, 1.8, 1.8, WHITE)
    fn.vline(12, 11, 19, wa["lt"])
    fn.vline(19, 11, 19, wa["lt"])
    fn.selective_outline()
    fn.oval(15.5, 28, 12.0, 2.2, (10, 8, 18, 95))
    save_sheet("tilesets/common/fountain.png", [fn.img], manifest, "prop", "fountain", "static", 1, "Fountain", "SpecialNpcProp")

#!/usr/bin/env python3
"""
6 Bespoke Animated Universe NPCs (32x32, 4-frame idle + 4-frame interact):
1. npc_merchant   — Mercador Zafir (Caravan Trader in Shop rooms)
2. npc_blacksmith — Mestre Ferreiro Vulkar (Runesmith at Arcane Forge & Lobby)
3. npc_medic      — Apotecária Celina (Sanctuary Healer at Aether Fountain)
4. npc_mystic     — Vidente Umbra (Mysterious Oracle at Blessing Shrine)
5. npc_warden     — Comandante Thorne (Hero Master / Unlocks in Lobby)
6. npc_archivist  — Arquivista Lyss (Permanent Crystal Upgrades in Lobby)
"""

import math
from .canvas import PixelCanvas, hex_rgba, ramp, save_sheet, OUTLINE_DARK, WHITE


NPC_DESIGNS = {
    "npc_merchant": {
        "robe": "#0F766E",
        "trim": "#F59E0B",
        "pack": "#92400E",
        "skin": "#E6B88A",
        "eye": "#FEF08A",
        "glow": "#FBBF24",
        "head": [
            "....tTTTTTt....",
            "..hHTTTTTTTHh..",
            ".hHHHHtGtHHHHh.",
            ".hHHHHHHHHHHHh.",
            "..JHsSSSSSSsJ..",
            "..JHsSDsSSDsJ..",
            "..sSSWWWWWWSSs.",
            "...WWWWWWWWWW..",
            "....WWWWWWWW...",
            ".....WWWWWW....",
        ],
        "body": [
            "pPPPhhTTTThh",
            "pPPPhBBtBBBh",
            "pPPPhBBtBBBh",
            ".pPPtTTTTTTt",
            "..JJhBBtBBBh",
            "...JhBBBBBBh",
            "....JJ...JJ.",
        ],
    },
    "npc_blacksmith": {
        "robe": "#7C2D12",
        "trim": "#94A3B8",
        "pack": "#451A03",
        "skin": "#D99B72",
        "eye": "#FB923C",
        "glow": "#F97316",
        "head": [
            ".W...........W.",
            ".tT..tTTTt..Tt.",
            "..tTTTTTTTTTt..",
            "..tTTGGWGGTTt..",
            "..sSSSSSSSSSSs.",
            "..sSSDSsSDSSSs.",
            "..hHHHHHHHHHHh.",
            "..hHHHHHHHHHHh.",
            "...JHHHHHHHHJ..",
            "....JJHHHHJJ...",
        ],
        "body": [
            ".sSSppppppSSs",
            "sSSppppppppSS",
            ".sSppptttppSs",
            "..spppppppps.",
            "..tTTTGGGTTt.",
            "..pppppppppp.",
            "...pp....pp..",
        ],
    },
    "npc_medic": {
        "robe": "#F1F5F9",
        "trim": "#10B981",
        "pack": "#065F46",
        "skin": "#FAD7A0",
        "eye": "#34D399",
        "glow": "#4ADE80",
        "head": [
            "....hHHHHHh....",
            "..hHHHHtHHHHh..",
            ".hHHHHtttHHHHh.",
            ".hHHHHHtHHHHHh.",
            ".JHHsSSSSSSHHJ.",
            ".JHHsSEsSSEsHJ.",
            "..JHsSSSSSSsJ..",
            "..tTTTTTTTTTTt.",
            "...tTTTTTTTTt..",
            "...............",
        ],
        "body": [
            ".hHHBBBBBBHHh",
            ".hBBBtGGtBBBh",
            "..hBBGGGGGBh.",
            "..hBBtGGtBBh.",
            "..tTTTTTTTTt.",
            ".hBBBBtBBBBBh",
            ".JBBh....hBBJ",
        ],
    },
    "npc_mystic": {
        "robe": "#4C1D95",
        "trim": "#FBBF24",
        "pack": "#2E1065",
        "skin": "#CBD5E1",
        "eye": "#E879F9",
        "glow": "#C084FC",
        "floating": True,
        "head": [
            ".....tTTTt.....",
            "...hHHHHHHHh...",
            "..hHHHHHHHHHh..",
            ".JHHtTTTTTtHHJ.",
            ".JHHtDDDDDtHHJ.",
            ".JJHDEWDDEWDJJ.",
            "..JJDDDDDDDDJ..",
            "...tTTTTTTTTt..",
            "..tTTGGGGGTTt..",
            "...............",
        ],
        "body": [
            ".hHHtBBBBtHHh",
            "JBBBtBBBBtBBBh",
            ".JBBtBBBBtBBh.",
            "..JBtBBBBtBh..",
            "..tTTTTTTTTt..",
            "..JBBBBBBBBh..",
            "...Jp.JJ.pJ...",
        ],
    },
    "npc_warden": {
        "robe": "#334155",
        "trim": "#DC2626",
        "pack": "#991B1B",
        "skin": "#E8BE94",
        "eye": "#38BDF8",
        "glow": "#FBBF24",
        "head": [
            "....tTTTTTt....",
            "...hHHHHHHHh...",
            "..hHHHHHHHHHh..",
            "..sSSSSSSSSSSs.",
            "..sSDDDsSSEsSs.",
            "..sSSSSSSSSSSs.",
            "..hHHHHHHHHHHh.",
            "...tTTTTTTTTt..",
            "...............",
            "...............",
        ],
        "body": [
            "pPPhhBBBBhhPP",
            "pPPhBBBBBBhPP",
            ".pPhBBGGGBBh.",
            "..pJhBBBBBh..",
            "..tTTTGGGTTt.",
            "..hBBBBBBBBh.",
            "...JJ....JJ..",
        ],
    },
    "npc_archivist": {
        "robe": "#1E3A8A",
        "trim": "#F59E0B",
        "pack": "#172554",
        "skin": "#F3C68F",
        "eye": "#C084FC",
        "glow": "#C084FC",
        "floating": True,
        "head": [
            ".G..........G..",
            ".GG.hHHHHHh.GG.",
            "..GhHHHHHHHhG..",
            "..hHHHHHHHHHh..",
            "..sSSWWsSWWSss.",
            "..sSSWEsSWEsSs.",
            "..sSSSSSSSSSSs.",
            "...tTTTTTTTTt..",
            "...............",
            "...............",
        ],
        "body": [
            ".hHHtBBBBtHHh",
            ".JBBtBBBBtBBh",
            "..JBtBGGGBtBh",
            "..JBBBBBBBBh.",
            "..tTTTTTTTTt.",
            ".hBBBBtBBBBBh",
            "..JBh....hBJ.",
        ],
    },
}


def _draw_npc_frame(npc_id: str, anim: str, fi: int) -> PixelCanvas:
    sp = NPC_DESIGNS[npc_id]
    c = PixelCanvas(32, 32)
    rb = ramp(sp["robe"])
    tr = ramp(sp["trim"])
    pk = ramp(sp["pack"])
    sk = ramp(sp["skin"])
    ey = ramp(sp["eye"])
    gl = ramp(sp["glow"])

    phase = (fi / 4.0) * math.tau
    is_float = sp.get("floating", False)
    bob = int(round(math.sin(phase) * 1.4)) if is_float else (-1 if fi in (1, 2) else 0)
    if anim == "interact":
        bob += -2 if fi in (1, 2) else 0

    ox = 15
    oy = (26 if is_float else 28) + bob

    # Boots if grounded
    if not is_float:
        c.rect(ox - 3, 27, ox - 1, 28, pk["dk"])
        c.rect(ox + 2, 27, ox + 4, 28, pk["dk"])

    cmap = {
        "H": rb["lt"] if npc_id != "npc_blacksmith" else hex_rgba("#EA580C"),
        "h": rb["mid"] if npc_id != "npc_blacksmith" else hex_rgba("#C2410C"),
        "J": rb["dk"],
        "B": rb["mid"],
        "T": tr["lt"],
        "t": tr["mid"],
        "P": pk["lt"],
        "p": pk["mid"],
        "S": sk["mid"],
        "s": sk["dk"],
        "D": OUTLINE_DARK,
        "E": ey["spec"],
        "G": gl["spec"],
        "W": WHITE,
    }

    c.stamp(ox - 6, oy - 9, sp["body"], cmap)
    c.stamp(ox - 7, oy - 19, sp["head"], cmap)

    # Signature Held Prop per NPC!
    lift = -3 if (anim == "interact" and fi in (1, 2)) else 0
    if npc_id == "npc_merchant":
        # Tall golden lantern staff on right + tossing coin on interact
        c.vline(ox + 8, oy - 17 + lift, oy - 1, pk["lt"])
        c.rect(ox + 7, oy - 18 + lift, ox + 10, oy - 14 + lift, gl["mid"])
        c.rect(ox + 8, oy - 17 + lift, ox + 9, oy - 15 + lift, WHITE)
        if anim == "interact" and fi in (1, 2):
            c.oval(ox - 7, oy - 16 - fi * 2, 2, 2, gl["spec"])
    elif npc_id == "npc_blacksmith":
        # Heavy runic smithing hammer + forge sparks on interact
        hy = oy - 13 + lift
        c.vline(ox + 8, hy, hy + 7, pk["lt"])
        c.rect(ox + 6, hy - 3, ox + 11, hy, tr["lt"])
        c.hline(ox + 7, ox + 10, hy - 2, gl["spec"])
        if anim == "interact" and fi in (1, 2):
            for sx, sy in ((ox + 12, hy - 4), (ox + 5, hy - 5), (ox + 10, hy - 6)):
                c.px(sx, sy, WHITE)
                c.px(sx + 1, sy, gl["lt"])
    elif npc_id == "npc_medic":
        # Caduceus staff & glowing emerald elixir vial
        c.vline(ox + 8, oy - 16, oy - 1, tr["lt"])
        c.oval(ox + 8, oy - 17 + lift, 2.2, 2.2, gl["spec"])
        c.rect(ox - 8, oy - 9 + lift, ox - 6, oy - 6 + lift, gl["mid"])
        c.px(ox - 7, oy - 8 + lift, WHITE)
    elif npc_id == "npc_mystic":
        # Levitating arcane tome & orbiting crystal wisps
        c.rect(ox + 7, oy - 10 + lift, ox + 11, oy - 7 + lift, tr["lt"])
        c.rect(ox + 8, oy - 9 + lift, ox + 10, oy - 8 + lift, WHITE)
        for k in range(3):
            ang = phase + k * (math.tau / 3.0)
            wx = int(ox + math.cos(ang) * 10)
            wy = int(oy - 11 + math.sin(ang) * 5)
            c.px(wx, wy, gl["spec"])
            c.px(wx, wy + 1, ey["mid"])
    elif npc_id == "npc_warden":
        # Ceremonial planted broadsword
        c.vline(ox + 8, oy - 15 + lift, oy - 1, WHITE)
        c.vline(ox + 9, oy - 14 + lift, oy - 2, ramp("#94A3B8")["mid"])
        c.hline(ox + 6, ox + 11, oy - 11 + lift, gl["lt"])
    elif npc_id == "npc_archivist":
        # Three orbiting purple Aether crystals
        rad = 10 if anim == "interact" else 8
        for k in range(3):
            ang = phase + k * (math.tau / 3.0)
            wx = int(ox + 1 + math.cos(ang) * rad)
            wy = int(oy - 12 + math.sin(ang) * 5)
            c.rect(wx, wy - 1, wx + 1, wy + 1, gl["lt"])
            c.px(wx, wy, WHITE)

    c.selective_outline()
    # Soft translucent ground shadow (drawn after outline so it stays soft)
    c.oval(ox + 1, 29, 6.0, 1.6, (10, 8, 18, 95))
    return c


def generate_npcs(manifest: list, only_ids: set[str] | None = None) -> None:
    for nid in NPC_DESIGNS:
        if only_ids is not None and nid not in only_ids:
            continue
        idle_frames = [_draw_npc_frame(nid, "idle", i).img for i in range(4)]
        inter_frames = [_draw_npc_frame(nid, "interact", i).img for i in range(4)]
        save_sheet(f"npcs/{nid}/{nid}_idle.png", idle_frames, manifest, "npc", nid, "idle", 6, nid, "NPCEntity")
        save_sheet(f"npcs/{nid}/{nid}_interact.png", inter_frames, manifest, "npc", nid, "interact", 8, nid, "NPCEntity")

        # Keep legacy paths synced so zero existing references ever break
        if nid == "npc_merchant":
            save_sheet("tilesets/common/npc_merchant.png", idle_frames, manifest, "npc", nid, "idle_compat", 6, nid, "ShopRoom")
        elif nid == "npc_blacksmith":
            save_sheet("tilesets/common/npc_smith.png", idle_frames, manifest, "npc", nid, "idle_compat", 6, nid, "ForgeRoom")

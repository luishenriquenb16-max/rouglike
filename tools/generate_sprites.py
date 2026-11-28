#!/usr/bin/env python3
"""
Aether Crypt — Master Pixel-Art Asset Pipeline Entrypoint
Generates all hand-crafted RGBA pixel-art spritesheets, 2.5D autotiled biome tilesets,
bespoke NPCs, 9-slice UI plaques, unique skill/buff medallions, and visual catalog boards.

Supports:
  python tools/generate_sprites.py           # Full production build (all assets + visual catalog)
  python tools/generate_sprites.py --slice   # Phase 3 Vertical Slice prototype validation
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from art_pipeline.canvas import ASSETS
from art_pipeline.hero_assets import generate_heroes_and_pet
from art_pipeline.npc_assets import generate_npcs
from art_pipeline.enemy_boss_assets import generate_enemies_and_bosses
from art_pipeline.weapon_vfx_assets import generate_weapons_and_vfx
from art_pipeline.tileset_assets import generate_tilesets_and_props
from art_pipeline.ui_assets import generate_ui_assets
from art_pipeline.catalog_builder import build_visual_catalog


def main() -> None:
    slice_only = "--slice" in sys.argv
    manifest: list[dict] = []

    if slice_only:
        print("[Phase 3] Generating representative Vertical Slice prototype assets...")
        generate_heroes_and_pet(manifest, only_ids={"vanguard"})
        generate_npcs(manifest, only_ids={"npc_merchant"})
        generate_enemies_and_bosses(manifest, only_ids={"skeleton_acolyte"})
        generate_weapons_and_vfx(manifest, only_weapons={"iron_saber"}, include_vfx=True)
        generate_tilesets_and_props(manifest)
        generate_ui_assets(manifest)
        print(f"[Phase 3] Generated {len(manifest)} vertical-slice assets.")
    else:
        print("[Phase 4] Generating full Pixel-Art Overhaul asset suite...")
        generate_heroes_and_pet(manifest)
        generate_npcs(manifest)
        generate_enemies_and_bosses(manifest)
        generate_weapons_and_vfx(manifest)
        generate_tilesets_and_props(manifest)
        generate_ui_assets(manifest)
        build_visual_catalog(manifest)

        manifest_path = ASSETS / "asset_manifest.json"
        manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"Generated {len(manifest)} hand-crafted pixel-art spritesheets, tilesets, UI plaques & catalog into {ASSETS}")


if __name__ == "__main__":
    main()

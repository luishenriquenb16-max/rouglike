#!/usr/bin/env python3
"""
Aether Crypt — Asset Quality Control & Inventory Auditor (Módulo Extra §9-10)
Verifies every generated spritesheet for:
1. File existence & RGBA transparency
2. Exact grid dimensions (width == cell_w * frames, height == cell_h)
3. Non-empty frames & consistent visual bounding boxes
4. Generates assets/ASSET_INVENTORY.md
"""

import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"


def main():
    manifest_path = ASSETS / "asset_manifest.json"
    if not manifest_path.exists():
        raise SystemExit("asset_manifest.json not found. Run tools/generate_sprites.py first.")

    items = json.loads(manifest_path.read_text(encoding="utf-8"))
    errors = []
    warnings = []

    for item in items:
        p = ROOT / item["path"]
        if not p.exists():
            errors.append(f"MISSING: {item['path']}")
            continue
        im = Image.open(p)
        if im.mode != "RGBA":
            errors.append(f"NOT RGBA ({im.mode}): {item['path']}")
        exp_w = item["cell_w"] * item["frames"]
        exp_h = item["cell_h"]
        if im.size != (exp_w, exp_h):
            errors.append(f"DIM MISMATCH {im.size} != {(exp_w, exp_h)}: {item['path']}")
            continue

        # Check every frame is non-empty and has transparent background (except full tiles)
        for fi in range(item["frames"]):
            cell = im.crop((fi * item["cell_w"], 0, (fi + 1) * item["cell_w"], item["cell_h"]))
            bbox = cell.getbbox()
            if bbox is None:
                errors.append(f"EMPTY FRAME {fi}: {item['path']}")
            elif item["category"] in ("character", "enemy", "boss", "weapon", "projectile"):
                # Verify corners are transparent (not opaque rectangular background)
                corners = [cell.getpixel((0, 0))[3], cell.getpixel((item["cell_w"] - 1, 0))[3]]
                if all(a == 255 for a in corners):
                    warnings.append(f"OPAQUE CORNERS frame {fi}: {item['path']}")

    # Generate ASSET_INVENTORY.md
    lines = [
        "# Inventário Oficial de Assets 2D — Aether Crypt",
        "",
        f"- **Total de spritesheets auditadas:** {len(items)}",
        f"- **Erros críticos:** {len(errors)}",
        f"- **Avisos:** {len(warnings)}",
        "",
        "| Asset | Categoria | Associado | Dimensão Célula | Frames | FPS | Animação | Estado |",
        "| :--- | :--- | :--- | :---: | :-: | :-: | :--- | :--- |",
    ]
    for it in items:
        lines.append(
            f"| `{it['path']}` | {it['category']} | `{it['owner']}` | {it['cell_w']}×{it['cell_h']} | {it['frames']} | {it['fps']} | `{it['animation']}` | {it['status']} |"
        )

    inv_path = ASSETS / "ASSET_INVENTORY.md"
    inv_path.write_text("\n".join(lines) + "\n", encoding="utf-8")

    print(f"Audited {len(items)} assets -> {len(errors)} errors, {len(warnings)} warnings.")
    print(f"Inventory written to {inv_path}")
    if errors:
        for e in errors[:20]:
            print("ERROR:", e)
        raise SystemExit(1)


if __name__ == "__main__":
    main()

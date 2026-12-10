# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==11.3.0", "numpy==2.3.2"]
# ///
"""Soft night-glow pass over the painted reef backdrop (the reduced scene's glow).

The shipped glow mask only lights the bright clam at design x 883; with Layered coral
off the reduced scene shows just that one spot, so Paul asked for more glow baked into
the reduced coral art (2026-12-09). This script derives a gentler mask from the SAME
backdrop master (muted coral included, water/rock/sand excluded), cuts it into the same
column chunks as the shipped glow art, and emits each chunk twice:

  assets/source/runtime-masters/night/glow_backdropsoft_<j>.png  full-quality master
  images/night/glow_backdropsoft_<j>.webp                        runtime webp (quality WEBP_Q)

then merges the glow_backdropsoft_* placements into docs/art/placement-proposal.json.
config/night.json is regenerated from the proposal by tools/art/night_config.py.

Run: ``uv run tools/art/backdrop_glow.py``. Deterministic; re-running cleans its own
stale outputs first. The mask parameters and chunking replicate reef_decor.glow_chunks
via the shared helpers so the sprites match the shipped glow look.

Design-space positions: chunks are cut from the half-resolution mask (chunk width 96),
so each chunk's design x/y is the backdrop origin (-313, 0) + 2x the chunk origin.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import reef_decor as rd  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MASTERS = ROOT / "assets" / "source" / "runtime-masters"
IMAGES = ROOT / "images"
PROPOSAL = ROOT / "docs" / "art" / "placement-proposal.json"
KEY = "backdropsoft"
PREFIX = f"glow_{KEY}_"
WIDTH = 96
# The shipped pass keeps only the brightest clam; these ranges light the muted painted
# coral across the strip. ROCK_HUE drops the purple rock band; water, sand and rock stay dark.
SAT = (0.15, 0.42)
VAL = (0.30, 0.55)
BLUR = 2.5
WEBP_Q = 50  # 14 chunks: 54 KB, inside the zip-check headroom (PNG quantize was 95 KB)
ROCK_HUE = (0.70, 0.93)
CARD = "reduced-scene-glow (2026-12-09)"

placements: dict[str, Any] = {}


def main() -> int:
    back = rd.to_float(Image.open(MASTERS / "decor" / "reef_backdrop.png"))
    m = rd.glow_mask(back, *SAT, *VAL, BLUR, ROCK_HUE)
    m[m[..., 3] < 12 / 255.0] = 0

    for old in (IMAGES / "night").glob(f"{PREFIX}*"):
        old.unlink()
    for old in (MASTERS / "night").glob(f"{PREFIX}*.png"):
        old.unlink()

    kept = 0
    for j, (fin, cx, cy) in enumerate(rd.chunks(m, WIDTH)):
        if fin[..., 3].sum() < 40:
            continue
        kept += 1
        rel = f"night/{PREFIX}{j}.png"
        web = f"night/{PREFIX}{j}.webp"
        img = rd.to_image(fin)
        master = MASTERS / rel
        master.parent.mkdir(parents=True, exist_ok=True)
        rd.save_png(img, master)
        img.convert("RGBA").save(IMAGES / web, "WEBP", quality=WEBP_Q, alpha_quality=WEBP_Q, method=6)
        placements[f"{PREFIX}{j}"] = {
            "file": f"images/{web}",
            "width": img.size[0],
            "height": img.size[1],
            "layer": "waterGradient",
            "x": -313 + 2 * cx,
            "y": 2 * cy,
            "scale": 2.0,
            "over": "reefBackdrop",
            "card": CARD,
        }

    proposal: dict[str, Any] = json.loads(PROPOSAL.read_text())
    for stale in [k for k in proposal if k.startswith(PREFIX)]:
        del proposal[stale]
    proposal.update(placements)
    PROPOSAL.write_text(json.dumps(proposal, indent=2) + "\n", encoding="utf-8")
    print(f"backdrop_glow: {kept} soft chunks")
    for k in sorted(placements):
        v = placements[k]
        print(" ", k, v["width"], "x", v["height"], "at", v["x"], v["y"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

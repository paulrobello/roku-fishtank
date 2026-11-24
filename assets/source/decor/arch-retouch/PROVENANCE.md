# Natural stone arch retouch

2026-11-24: localized ImageGen edit of the existing lossless reef backdrop, requested by Paul to remove rock formations resembling faces/skulls. `generated.png` is the unchanged generated artwork (1926×817). The generated scene is **not** substituted wholesale.

`tools/art/arch_retouch.py` scales that art to the established 2546×1080 runtime canvas and composites only two feathered rock-interior polygons against the original Higgsfield source, resized identically to its former runtime master. All pixels outside these polygons are unchanged. The original outer arch edge, corals, water, and composition remain intact. The secondary rock's round interior hole is intentionally filled with generated stone.

`opening-alpha.png` is the prior lossless arch-overlay alpha channel, preserved so the swimmer opening cannot change when the stone color changes. Regeneration reads this mask instead of reinterpreting changed texture as open water.

Rebuild order:

1. `uv run tools/art/arch_retouch.py`
2. `uv run tools/art/arch_overlay.py`
3. Copy `images/decor/arch_overlay.png` to `assets/source/runtime-masters/decor/arch_overlay.png`.
4. `uv run tools/art/store_art.py`
5. `make build zip-check`

No fish, geometry, placement, motion or settings changed. Existing night coral glow and promotional splash/icon assets remain unchanged; this correction is limited to the tank's runtime rock artwork. Review evidence is in `docs/art/arch-retouch-review.jpg` and `docs/art/arch-retouch-validation.json`.

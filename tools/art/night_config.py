# /// script
# requires-python = ">=3.12"
# ///
"""Copy the P3.7 glow overlay placements from docs/art/placement-proposal.json into
config/night.json "glow.items" (the device zip has no docs/). Re-run after reef_decor.py
moves the art: ``uv run tools/art/night_config.py``. Only the items array is rewritten;
the rest of the file keeps its bytes.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[2]
PROPOSAL = ROOT / "docs" / "art" / "placement-proposal.json"
NIGHT = ROOT / "config" / "night.json"


def runtime_uri(rel: str) -> str:
    """The 0.2.93 beta re-encoded the runtime image set to .webp outside these tools;
    the config follows the runtime file that is actually on disk (new glow art ships
    as .png)."""
    source = ROOT / rel
    if source.exists():
        return "pkg:/" + rel
    webp = source.with_suffix(".webp")
    if webp.exists():
        return "pkg:/" + webp.relative_to(ROOT).as_posix()
    raise SystemExit(f"night_config: no runtime file for {rel}")


def glow_items(proposal: dict[str, Any]) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    for key, v in proposal.items():
        if not key.startswith("glow_") or not isinstance(v, dict):
            continue
        items.append(
            {
                "id": key,
                "uri": runtime_uri(v["file"]),
                "layer": v["layer"],
                "over": v["over"],
                "x": v["x"],
                "y": v["y"],
                "width": v["width"],
                "height": v["height"],
                "scale": v.get("scale", 1.0),
            }
        )
    return items


def replace_items(text: str, items: list[dict[str, Any]]) -> str:
    """Swap the "glow.items" array inside the hand-formatted file, one item per line."""
    key = text.index('"items":', text.index('"glow": {'))
    start = text.index("[", key)
    _, end = json.JSONDecoder().raw_decode(text, start)
    lines = [json.dumps(i, separators=(", ", ": ")) for i in items]
    out = text[:start] + "[\n      " + ",\n      ".join(lines) + "\n    ]" + text[end:]
    expected = json.loads(text)
    expected["glow"]["items"] = items
    if json.loads(out) != expected:
        raise SystemExit("night_config: could not locate glow.items in night.json")
    return out


def main() -> None:
    proposal: dict[str, Any] = json.loads(PROPOSAL.read_text(encoding="utf-8"))
    items = glow_items(proposal)
    NIGHT.write_text(replace_items(NIGHT.read_text(encoding="utf-8"), items), encoding="utf-8")
    print(f"night.json: {len(items)} glow items")


if __name__ == "__main__":
    main()

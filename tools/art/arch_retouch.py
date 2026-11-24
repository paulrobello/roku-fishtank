# /// script
# requires-python = ">=3.12"
# dependencies = ["pillow==11.3.0"]
# ///
"""Integrate generated stone texture locally, leaving all other master pixels intact.

Generated art supplies the replacement texture; the hand-bound feather masks keep
all water/coral and the existing arch silhouette outside this correction untouched.
Run before arch_overlay.py and final store_art.py encoding.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/source/decor/arch-retouch"
OUT = ROOT / "assets/source/runtime-masters/decor/reef_backdrop.png"
POLYGONS = [
    [(475,491),(560,467),(603,416),(653,394),(720,382),(775,409),
     (825,393),(881,383),(910,427),(960,433),(986,479),(1005,525),
     (970,557),(931,510),(890,483),(838,480),(793,504),(735,526),
     (683,515),(621,548),(571,578),(535,618),(481,611),(454,559)],
    [(590,632),(625,606),(659,601),(692,626),(727,636),(750,685),
     (727,748),(747,809),(782,844),(773,879),(741,901),(689,889),
     (660,850),(625,802),(589,783),(574,726)],
]
def build():
    original = Image.open(ROOT / "assets/source/style-board/higgsfield/back_nbp3.png").convert("RGB").resize((2546, 1080), Image.Resampling.LANCZOS)
    generated = Image.open(SRC / "generated.png").convert("RGB").resize(original.size, Image.Resampling.LANCZOS)
    mask = Image.new("L", original.size, 0)
    draw = ImageDraw.Draw(mask)
    for polygon in POLYGONS:
        draw.polygon(polygon, fill=255)
    # Inward feather: no pixel outside the explicit correction polygons changes.
    feather = mask.filter(ImageFilter.GaussianBlur(10)).point(lambda v: max(0, min(255, (v - 128) * 2)))
    mask = Image.composite(feather, Image.new("L", mask.size, 0), mask)
    result = Image.composite(generated, original, mask)
    result.save(OUT, optimize=True)
    return result
if __name__ == "__main__":
    build()
    print(OUT)

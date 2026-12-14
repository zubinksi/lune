"""Cut the illustrated food sheet into the app's Food asset catalog.

    pip install "rembg[cpu]" scipy pillow
    python3 tools/food-images/slice.py tools/food-images/sheet.png Lune/Assets.xcassets/Food

The sheet is a 10-column grid of 44 foods with a label under each. Each cell's
art band is cut out with a background-removal model, stray bits from
neighbouring cells are dropped, and the result is trimmed, centred on a square
and exported as a 112 pt imageset (1x, 2x, 3x).

To swap in a new sheet, keep the same grid and order, or adjust BANDS and XS.
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from rembg import new_session, remove
from scipy import ndimage as ndi

NAMES = [
    "Almonds", "Avocado", "Banana", "Beetroot", "Berries", "Bone broth", "Broccoli", "Brown rice", "Celery", "Chia seeds",
    "Chicken", "Chickpeas", "Citrus", "Corn", "Cucumber", "Dark chocolate", "Dates", "Edamame", "Eggs", "Fennel",
    "Figs", "Flax seeds", "Ginger", "Greek yoghurt", "Kefir", "Kimchi", "Kiwi", "Leafy greens", "Lentils", "Oats",
    "Peppermint tea", "Pumpkin seeds", "Quinoa", "Rocket", "Salmon", "Sourdough", "Spinach", "Sunflower seeds", "Sweet potato", "Tofu",
    "Turkey", "Turmeric", "Walnuts", "Yoghurt",
]
# Art bands (y) per row and column edges (x) for the 1666 x 944 sheet; labels sit below each band.
BANDS = [(0, 160), (200, 328), (368, 512), (552, 682), (735, 866)]
XS = [0, 175, 338, 505, 668, 833, 1000, 1163, 1330, 1495, 1666]
WIDE = {"Turkey": (0, 203), "Turmeric": (203, 345)}  # plate and powder spill past the grid
# isnet keeps fine detail best; u2net keeps the turkey's plate and the turmeric powder.
MODEL_FOR = {"Turkey": "u2net", "Turmeric": "u2net"}
POINTS, SCALES = 112, (1, 2, 3)  # tiles show the food at 104 pt


def cut(cell, session):
    big = cell.resize((cell.width * 3, cell.height * 3), Image.LANCZOS)  # give the model more pixels
    rgba = np.asarray(remove(big, session=session, post_process_mask=True)).copy()
    mask = rgba[..., 3] > 30
    labels, count = ndi.label(mask)
    if count:
        sizes = ndi.sum(mask, labels, range(1, count + 1))
        keep = []
        for i, size in enumerate(sizes):
            xs = np.where(labels == i + 1)[1]
            touches_side = xs.min() == 0 or xs.max() == mask.shape[1] - 1
            if size > 200 and not (touches_side and size < 0.3 * sizes.max()):
                keep.append(i + 1)
        rgba[..., 3] = np.where(np.isin(labels, keep), rgba[..., 3], 0)
    out = Image.fromarray(rgba)
    out = out.crop(out.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox())
    side = int(max(out.size) * 1.06)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(out, ((side - out.width) // 2, (side - out.height) // 2), out)
    return square


def main(src, dest):
    sheet = Image.open(src).convert("RGB")
    sessions = {}
    os.makedirs(dest, exist_ok=True)
    with open(f"{dest}/Contents.json", "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, f, indent=2)
    for i, name in enumerate(NAMES):
        row, col = divmod(i, 10)
        y0, y1 = BANDS[row]
        x0, x1 = WIDE.get(name, (XS[col], XS[col + 1]))
        model = MODEL_FOR.get(name, "isnet-general-use")
        sessions.setdefault(model, new_session(model))
        art = cut(sheet.crop((x0, y0, x1, y1)), sessions[model])
        slug = "food-" + name.lower().replace(" ", "-")
        folder = f"{dest}/{slug}.imageset"
        os.makedirs(folder, exist_ok=True)
        images = []
        for scale in SCALES:
            filename = f"{slug}@{scale}x.png" if scale > 1 else f"{slug}.png"
            art.resize((POINTS * scale,) * 2, Image.LANCZOS).save(f"{folder}/{filename}", optimize=True)
            images.append({"filename": filename, "idiom": "universal", "scale": f"{scale}x"})
        with open(f"{folder}/Contents.json", "w") as f:
            json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        print(slug)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

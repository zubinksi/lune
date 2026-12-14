"""Make Ona's paper tiles from the grain of the food sheet.

    pip install numpy pillow
    python3 tools/food-images/paper.py tools/food-images/sheet.png Lune/Assets.xcassets/Paper

Only the grain is taken: the sheet's own paper is yellow (about #F6E0C1), so the
grain is laid over Ona's colour tokens instead. Each surface gets a seamless
225 x 170 pt tile (stored @2x) with a light and a dark variant.
Keep the hex values in step with Sources/Lune/Design/Colors.swift.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

# name: (light hex, dark hex), from lCream and phaseBand(named:)
SURFACES = {
    "paper-page":       ("F5F0E8", "17141A"),
    "paper-menstrual":  ("EBDBD3", "342428"),
    "paper-follicular": ("E2E1D5", "2B2C2B"),
    "paper-ovulatory":  ("EEDFCB", "342823"),
    "paper-luteal":     ("ECD9D0", "33272A"),
}
STRENGTH = {"light": 4.2, "dark": 3.0}  # grain amplitude in 0-255 units
BLANK = (720, 760, 1620, 930)          # an empty patch of the sheet, bottom right


def grain(src):
    patch = Image.open(src).convert("RGB").crop(BLANK)
    a = np.asarray(patch).astype(float)
    low = np.asarray(patch.filter(ImageFilter.GaussianBlur(25))).astype(float)
    g = a - low                                # grain without the sheet's vignette
    lum, chroma = g.mean(2), g - g.mean(2)[..., None]
    half = lum.shape[1] // 2                   # stack two halves: 340 x 450 tile
    lum = np.concatenate([lum[:, :half], lum[:, half:2 * half]], 0)
    chroma = np.concatenate([chroma[:, :half], chroma[:, half:2 * half]], 0)
    h, w = lum.shape

    def seamless(t):                           # cross-fade with a half-offset copy
        t2 = np.roll(np.roll(t, h // 2, 0), w // 2, 1)
        y = np.minimum(np.arange(h), h - 1 - np.arange(h)) / (h / 2)
        x = np.minimum(np.arange(w), w - 1 - np.arange(w)) / (w / 2)
        m = np.clip(np.minimum.outer(y, x) * 3, 0, 1)
        return (m[..., None] if t.ndim == 3 else m) * t + (1 - (m[..., None] if t.ndim == 3 else m)) * t2

    lum = seamless(lum)
    return lum / lum.std(), seamless(chroma)


def tile(base_hex, lum, chroma, k):
    base = np.array([int(base_hex[i:i + 2], 16) for i in (0, 2, 4)], float)
    return Image.fromarray(np.clip(base + k * lum[..., None] + 0.5 * chroma, 0, 255).astype("uint8"))


def main(src, dest):
    lum, chroma = grain(src)
    os.makedirs(dest, exist_ok=True)
    with open(f"{dest}/Contents.json", "w") as f:
        json.dump({"info": {"author": "xcode", "version": 1}}, f, indent=2)
    for name, (light, dark) in SURFACES.items():
        folder = f"{dest}/{name}.imageset"
        os.makedirs(folder, exist_ok=True)
        tile(light, lum, chroma, STRENGTH["light"]).save(f"{folder}/{name}@2x.png", optimize=True)
        tile(dark, lum, chroma, STRENGTH["dark"]).save(f"{folder}/{name}-dark@2x.png", optimize=True)
        images = [
            {"filename": f"{name}@2x.png", "idiom": "universal", "scale": "2x"},
            {"appearances": [{"appearance": "luminosity", "value": "dark"}],
             "filename": f"{name}-dark@2x.png", "idiom": "universal", "scale": "2x"},
        ]
        with open(f"{folder}/Contents.json", "w") as f:
            json.dump({"images": images, "info": {"author": "xcode", "version": 1}}, f, indent=2)
        print(name)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

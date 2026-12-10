#!/usr/bin/env python3
"""Render a political preview PNG of the generated map (for quick checks without Godot).

  python3 tools/mapgen/preview.py game out.png [--crop x0,y0,x1,y1] [--scale 0.5]
"""
import json, sys, argparse
import numpy as np
from PIL import Image

ap = argparse.ArgumentParser()
ap.add_argument("game"); ap.add_argument("out")
ap.add_argument("--crop"); ap.add_argument("--scale", type=float, default=0.25)
a = ap.parse_args()
img = np.asarray(Image.open(f"{a.game}/data/map/provinces.png").convert("RGB"))
ids = img[..., 0].astype(np.int32) + img[..., 1].astype(np.int32) * 256
defs = json.load(open(f"{a.game}/data/map/provinces.json"))["provinces"]
setup = json.load(open(f"{a.game}/data/scenarios/1763/setup.json"))
cols = {c["tag"]: c["color"] for c in json.load(open(f"{a.game}/data/common/countries.json"))["countries"]}
pal = np.zeros((len(defs) + 1, 3), np.uint8); pal[0] = (40, 70, 110)
for d in defs:
    t = setup["owners"].get(d["key"])
    h = cols.get(t, "#bdb29a") if t else "#bdb29a"
    pal[d["id"]] = [int(h[i:i+2], 16) for i in (1, 3, 5)]
out = pal[ids]
border = np.zeros(ids.shape, bool)
border[:, 1:] |= ids[:, 1:] != ids[:, :-1]; border[1:, :] |= ids[1:, :] != ids[:-1, :]
out[border] = (out[border] * 0.6).astype(np.uint8)
im = Image.fromarray(out)
if a.crop:
    x0, y0, x1, y1 = map(int, a.crop.split(",")); im = im.crop((x0, y0, x1, y1))
im = im.resize((int(im.width * a.scale), int(im.height * a.scale)), Image.NEAREST)
im.save(a.out)

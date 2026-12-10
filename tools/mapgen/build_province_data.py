#!/usr/bin/env python3
"""Add terrain, culture, religion, population and development to the map.

Run after build_map.py:
  python3 tools/mapgen/build_province_data.py --ne-dir /path/to/natural_earth --out game

Needs, unzipped in --ne-dir:
  ne_10m_admin_1_states_provinces/   (region names, same as build_map.py)
  SR_50M/SR_50M.tif                  (shaded relief, 1:50m raster)
  NE1_50M_SR_W/NE1_50M_SR_W/NE1_50M_SR_W.tif  (Natural Earth I land colours)

Writes
  data/map/provinces.json      adds "terrain" to every province
  data/map/relief.png          hillshade used by the map shader
  data/common/terrain.json     terrain types (only if missing; hand-tune afterwards)
  data/common/cultures.json    culture definitions (from province_data_1763.py)
  data/common/religions.json   religion definitions
  data/scenarios/1763/setup.json  adds "provinces": {key: {culture, religion, population, development}}
"""
import argparse
import colorsys
import json
import math
import os
import sys
from collections import Counter, defaultdict

import numpy as np
import shapefile
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import province_data_1763 as pd  # noqa: E402

Image.MAX_IMAGE_PIXELS = None

TERRAIN = [
    # id, name, colour, local production modifier, development cost modifier, population weight
    ("plains", "Plains", "#c9c47a", 1.10, 1.00, 1.4),
    ("forest", "Forest", "#4f7a46", 0.95, 1.15, 0.8),
    ("jungle", "Jungle", "#2f6b3a", 0.80, 1.40, 0.5),
    ("hills", "Hills", "#a8925e", 0.95, 1.15, 0.85),
    ("mountains", "Mountains", "#8a7d72", 0.80, 1.40, 0.45),
    ("steppe", "Steppe", "#d6c58c", 0.90, 1.10, 0.6),
    ("desert", "Desert", "#e3cf96", 0.70, 1.50, 0.25),
    ("tundra", "Tundra", "#b8bfae", 0.70, 1.50, 0.15),
    ("glacier", "Glacier", "#eef2f4", 0.30, 3.00, 0.0),
]


def classify(rug, h, s, v, lat):
    if s < 0.05 and v > 0.84 and abs(lat) > 55:
        return "glacier" if (v > 0.93 and s < 0.03) else "tundra"
    if lat > 64 and h < 0.27:
        return "tundra"
    if rug >= 30:
        return "mountains"
    if h < 0.13 and v > 0.90:
        return "desert"
    if rug >= 14:
        return "hills"
    if h < 0.162:
        return "steppe"
    if h >= 0.27:
        return "jungle" if abs(lat) < 15 and h >= 0.28 else "forest"
    return "plains"


def miller_lat_rows(h, lat_top, lat_bottom):
    def my(l):
        return 1.25 * math.log(math.tan(math.pi / 4 + 0.4 * math.radians(l)))
    yt, yb = my(lat_top), my(lat_bottom)
    rows = np.arange(h) + 0.5
    y = yt - rows / h * (yt - yb)
    return np.degrees(2.5 * np.arctan(np.exp(0.8 * y)) - 0.625 * np.pi)


def development_from_population(pop_k):
    # slightly sub-linear: dense provinces are richer, but not proportionally so
    return int(max(1, min(45, round(0.08 * max(pop_k, 0.0) ** 0.85))))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ne-dir", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    data = os.path.join(args.out, "data")

    defs_path = os.path.join(data, "map", "provinces.json")
    defs = json.load(open(defs_path, encoding="utf-8"))
    W, H = defs["width"], defs["height"]
    # sea zones (from build_sea_zones.py) keep their own "ocean" terrain and no people
    provs = [p for p in defs["provinces"] if not p.get("sea")]
    n = len(defs["provinces"]) + 1
    img = np.asarray(Image.open(os.path.join(data, "map", "provinces.png")).convert("RGB"))
    ids = img[..., 0].astype(np.int32) + img[..., 1].astype(np.int32) * 256
    flat = ids.ravel()
    count = np.bincount(flat, minlength=n).astype(np.float64)

    # ---- rasters onto the map grid ------------------------------------------
    lat_rows = miller_lat_rows(H, defs["projection"]["lat_top"], defs["projection"]["lat_bottom"])
    lon_cols = (np.arange(W) + 0.5) / W * 360.0 - 180.0
    sr = np.asarray(Image.open(os.path.join(args.ne_dir, "SR_50M", "SR_50M.tif"))).astype(np.float32)
    sh, sw = sr.shape
    ri = np.clip(((90 - lat_rows) / 180 * sh).astype(int), 0, sh - 1)
    ci = np.clip(((lon_cols + 180) / 360 * sw).astype(int), 0, sw - 1)
    m1 = ndimage.uniform_filter(sr, 7)
    m2 = ndimage.uniform_filter(sr * sr, 7)
    rug_src = np.sqrt(np.maximum(m2 - m1 * m1, 0))
    rug = rug_src[ri[:, None], ci[None, :]]
    relief = sr[ri[:, None], ci[None, :]]
    del rug_src, m1, m2
    ne1 = np.asarray(Image.open(os.path.join(args.ne_dir, "NE1_50M_SR_W", "NE1_50M_SR_W",
                                             "NE1_50M_SR_W.tif")))
    col = ne1[ri[:, None], ci[None, :]].astype(np.float32) / 255.0
    del ne1

    def mean(a):
        return np.bincount(flat, weights=a.ravel().astype(np.float64), minlength=n) / np.maximum(count, 1)
    m_rug = mean(rug)
    m_r, m_g, m_b = mean(col[..., 0]), mean(col[..., 1]), mean(col[..., 2])
    del col

    # relief.png: hillshade normalised around flat ground (~206), half resolution
    rel = np.clip(128 + (relief - 206.0) * 1.2, 0, 255).astype(np.uint8)
    Image.fromarray(rel).resize((W // 2, H // 2), Image.BILINEAR).save(
        os.path.join(data, "map", "relief.png"), optimize=True)

    terrain_of = {}
    for p in provs:
        i = p["id"]
        h, s, v = colorsys.rgb_to_hsv(m_r[i], m_g[i], m_b[i])
        t = classify(m_rug[i], h, s, v, p["lat"])
        p["terrain"] = t
        terrain_of[p["key"]] = t
    with open(defs_path, "w", encoding="utf-8") as fh:
        json.dump(defs, fh, ensure_ascii=False, separators=(",", ":"))
    print("terrain:", Counter(terrain_of.values()).most_common())

    terrain_file = os.path.join(data, "common", "terrain.json")
    if not os.path.exists(terrain_file):
        json.dump({"terrain": [{"id": t[0], "name": t[1], "color": t[2], "production": t[3],
                                "development_cost": t[4]} for t in TERRAIN]},
                  open(terrain_file, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    pop_weight = {t[0]: t[5] for t in TERRAIN}

    # ---- cultures / religions definitions ----------------------------------
    cultures = pd.culture_table()
    json.dump({"groups": {g: v[0] for g, v in pd.CULTURE_GROUPS.items()},
               "cultures": [{"id": k, **{kk: vv for kk, vv in v.items() if kk != "group_name"}}
                            for k, v in cultures.items()]},
              open(os.path.join(data, "common", "cultures.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    json.dump({"religions": [{"id": k, "name": v[0], "group": v[1], "color": v[2]}
                             for k, v in pd.RELIGIONS.items()]},
              open(os.path.join(data, "common", "religions.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)

    # ---- source region info per province key -----------------------------
    shp = shapefile.Reader(os.path.join(args.ne_dir, "ne_10m_admin_1_states_provinces",
                                        "ne_10m_admin_1_states_provinces.shp"), encoding="utf-8")
    src_by_code = {}
    seen = Counter()
    for rec in shp.iterRecords(fields=["adm1_code", "adm0_a3", "name", "name_en", "gn_name", "region"]):
        code = rec["adm1_code"]
        seen[code] += 1
        if seen[code] > 1:
            code = f"{code}~{seen[code]}"
        src_by_code[code] = {"adm0": rec["adm0_a3"], "region": rec["region"] or "",
                             "name": (rec["name"] or rec["name_en"] or rec["gn_name"] or code).strip()}

    scen_path = os.path.join(data, "scenarios", "1763", "setup.json")
    scen = json.load(open(scen_path, encoding="utf-8"))
    owners = scen["owners"]

    # ---- culture, religion, raw population ----------------------------------
    rows = []
    for p in provs:
        base = src_by_code[p["key"].split(".")[0]]
        src = dict(base, lat=p["lat"], lon=p["lon"], owner=owners.get(p["key"], ""))
        cul = pd.culture_of(src)
        if cul not in cultures:
            raise SystemExit(f"unknown culture {cul} for {p['key']} {src['name']}")
        rel = pd.religion_of(src, cul, cultures)
        if rel not in pd.RELIGIONS:
            raise SystemExit(f"unknown religion {rel}")
        rows.append((p, src, cul, rel))

    # density: country average redistributed by terrain weight, then regional factors
    by_adm0 = defaultdict(list)
    for p, src, _, _ in rows:
        by_adm0[src["adm0"]].append(p)
    pop = {}
    for adm0, plist in by_adm0.items():
        base = pd.DENSITY_BY_ADM0.get(adm0, 1.0)
        area = sum(p["area_km2"] for p in plist)
        weighted = sum(p["area_km2"] * pop_weight[p["terrain"]] for p in plist) or 1.0
        for p in plist:
            pop[p["key"]] = base * area * p["area_km2"] * pop_weight[p["terrain"]] / weighted
    for p, src, _, _ in rows:
        f = pd.DENSITY_FACTOR.get((src["adm0"], src["name"]), 1.0)
        if src["adm0"] == "RUS" and p["lon"] > 60:
            f *= 0.04
        if src["adm0"] == "RUS" and p["lon"] <= 60:
            f *= 0.55
        pop[p["key"]] *= f

    # cities
    key_by_id = {p["id"]: p["key"] for p in provs}

    def miller_y(lat):
        return 1.25 * math.log(math.tan(math.pi / 4 + 0.4 * math.radians(lat)))
    yt, yb = miller_y(defs["projection"]["lat_top"]), miller_y(defs["projection"]["lat_bottom"])
    for name, lat, lon, k in pd.CITIES:
        x = int((lon + 180) / 360 * W) % W
        y = int((yt - miller_y(lat)) / (yt - yb) * H)
        pid = int(ids[min(H - 1, max(0, y)), x])
        if pid == 0:  # coastal city just off the land mask: search nearby
            ys, xs = np.nonzero(ids[max(0, y - 6):y + 7, max(0, x - 6):x + 7])
            if len(ys):
                pid = int(ids[max(0, y - 6) + ys[0], max(0, x - 6) + xs[0]])
        if pid:
            pop[key_by_id[pid]] += k * 1000.0
        else:
            print("city not placed:", name)

    prov_data = {}
    for p, src, cul, rel in rows:
        pk = pop[p["key"]] / 1000.0
        prov_data[p["key"]] = {"culture": cul, "religion": rel,
                               "population": round(pk, 1),
                               "development": development_from_population(pk)}
    scen["provinces"] = prov_data
    json.dump(scen, open(scen_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)

    total = sum(v["population"] for v in prov_data.values())
    print(f"world population {total / 1000:.0f} million")
    by_owner = defaultdict(lambda: [0, 0.0])
    for k, v in prov_data.items():
        o = owners.get(k, "")
        by_owner[o][0] += v["development"]
        by_owner[o][1] += v["population"]
    for o, (d, pk) in sorted(by_owner.items(), key=lambda kv: -kv[1][0])[:25]:
        print(f"  {o or '(unclaimed)'}: development {d}, population {pk / 1000:.1f}M")


if __name__ == "__main__":
    main()

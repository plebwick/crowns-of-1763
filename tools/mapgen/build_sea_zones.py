#!/usr/bin/env python3
"""Carve the oceans into sea zones so navies have somewhere to sail.

Run after build_map.py (and before or after build_province_data.py; it is
idempotent and keeps land provinces untouched):

    python3 tools/mapgen/build_sea_zones.py --ne-dir ~/ne --out game

Reads and rewrites:
  data/map/provinces.png   water pixels of seas get ids after the last land id
  data/map/provinces.json  sea zones appended with "sea": true; every province
                           gets its land and sea neighbours

Lakes smaller than --min-sea-px stay id 0 (impassable water).

Zones are made by weighted k-means on the water pixels of each connected body
of water, with sample weights higher near coasts so coastal zones come out
smaller than open-ocean ones. Names come from Natural Earth marine polygons
(ne_10m_geography_marine_polys), the most specific name covering most of the
zone, plus a compass suffix when several zones share a name.
"""
import argparse
import json
import math
import os
import sys
from collections import Counter, defaultdict

import numpy as np
import shapefile
from PIL import Image
from scipy import ndimage
from scipy.cluster.vq import kmeans2
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(__file__))
from build_map import (LAT_TOP, Projection, adjacency_pairs, compass_names,  # noqa: E402
                       rasterise_shape)

Image.MAX_IMAGE_PIXELS = None


def wrap_label(water):
    """Connected components of water with the map wrapping east-west."""
    lab, n = ndimage.label(water)
    left, right = lab[:, 0], lab[:, -1]
    parent = list(range(n + 1))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for a, b in zip(left, right):
        if a and b:
            ra, rb = find(a), find(b)
            if ra != rb:
                parent[max(ra, rb)] = min(ra, rb)
    remap = np.array([find(i) for i in range(n + 1)], dtype=np.int32)
    return remap[lab]


def features(xs, ys, W):
    r = W / (2 * math.pi)
    t = xs / W * 2 * math.pi
    return np.column_stack([r * np.cos(t), r * np.sin(t), ys])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ne-dir", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--zones", type=int, default=340, help="target number of sea zones")
    ap.add_argument("--min-sea-px", type=int, default=1500, help="smaller lakes stay impassable")
    ap.add_argument("--seed", type=int, default=1763)
    args = ap.parse_args()
    rng = np.random.default_rng(args.seed)

    map_dir = os.path.join(args.out, "data", "map")
    png_path = os.path.join(map_dir, "provinces.png")
    json_path = os.path.join(map_dir, "provinces.json")
    with open(json_path, encoding="utf-8") as fh:
        defs = json.load(fh)
    land = [p for p in defs["provinces"] if not p.get("sea")]
    n_land = len(land)
    rgb = np.asarray(Image.open(png_path).convert("RGB"))
    ids = rgb[..., 0].astype(np.int32) + rgb[..., 1].astype(np.int32) * 256
    ids[ids > n_land] = 0  # strip earlier sea zones
    H, W = ids.shape
    proj = Projection(W)
    assert proj.h == H, (proj.h, H)

    # ---- bodies of water --------------------------------------------------------
    water = ids == 0
    body = wrap_label(water)
    sizes = np.bincount(body.ravel())
    sizes[0] = 0
    seas = [b for b in np.nonzero(sizes >= args.min_sea_px)[0]]
    print(f"water bodies: {len(sizes) - 1}, navigable: {len(seas)}")

    # distance to land drives sample weights (coastal zones smaller)
    dist = ndimage.distance_transform_edt(water)
    area_row = proj.row_area_km2()

    zone = np.zeros_like(ids)
    next_id = n_land + 1
    total_weight = 0.0
    body_info = []
    for b in seas:
        ys, xs = np.nonzero(body == b)
        d = dist[ys, xs]
        w = area_row[ys] / (1.0 + d / 18.0) ** 1.6
        body_info.append((b, ys, xs, w))
        total_weight += float(w.sum())

    zone_ids = []
    for b, ys, xs, w in body_info:
        k = max(1, int(round(args.zones * float(w.sum()) / total_weight)))
        k = min(k, max(1, len(xs) // 400))
        f = features(xs.astype(np.float64), ys.astype(np.float64), W)
        if k == 1:
            lab = np.zeros(len(xs), dtype=np.int64)
        else:
            m = min(len(xs), 60000)
            pick = rng.choice(len(xs), size=m, replace=False, p=w / w.sum())
            cent, _ = kmeans2(f[pick], k, minit="++", seed=int(rng.integers(1 << 30)), iter=25)
            _, lab = cKDTree(cent).query(f)
        for j in range(lab.max() + 1):
            sel = lab == j
            if not sel.any():
                continue
            zone[ys[sel], xs[sel]] = next_id
            zone_ids.append(next_id)
            next_id += 1

    # ---- enforce connectivity: stray fragments join the neighbour they touch most
    for _ in range(3):
        changed = 0
        objs = ndimage.find_objects(zone)
        for zid in zone_ids:
            sl = objs[zid - 1] if zid - 1 < len(objs) else None
            if sl is None:
                continue
            sub = zone[sl] == zid
            lab, n = ndimage.label(sub)
            if n <= 1:
                continue
            counts = np.bincount(lab.ravel())
            counts[0] = 0
            keep = counts.argmax()
            for frag in range(1, n + 1):
                if frag == keep:
                    continue
                fm = np.zeros_like(zone, dtype=bool)
                fm[sl] = lab == frag
                ring = ndimage.binary_dilation(fm) & ~fm
                nb = zone[ring]
                nb = nb[(nb != 0) & (nb != zid)]
                if len(nb):
                    zone[fm] = Counter(nb.tolist()).most_common(1)[0][0]
                    changed += 1
        if not changed:
            break
    present = set(np.unique(zone).tolist()) - {0}
    zone_ids = [z for z in zone_ids if z in present]
    remap = np.zeros(next_id, dtype=np.int32)
    for i, z in enumerate(zone_ids):
        remap[z] = n_land + 1 + i
    zone = remap[zone]
    n_sea = len(zone_ids)
    print(f"sea zones: {n_sea}")

    # ---- names from marine polygons (largest first so specific names win) --------
    shp = shapefile.Reader(os.path.join(args.ne_dir, "ne_10m_geography_marine_polys",
                                        "ne_10m_geography_marine_polys.shp"))
    recs = []
    for sr in shp.iterShapeRecords():
        name = (sr.record["name"] or "").strip()
        if not name:
            continue
        bb = sr.shape.bbox
        recs.append(((bb[2] - bb[0]) * (bb[3] - bb[1]), name, sr.shape))
    recs.sort(key=lambda r: -r[0])
    names_raster = np.zeros((H, W), dtype=np.int32)
    name_list = [""]
    for _, name, shape in recs:
        name_list.append(name.title() if name.isupper() else name)
        rasterise_shape(shape, proj, names_raster, len(name_list) - 1)
    # pixels outside any polygon take the nearest name
    if (names_raster == 0).any():
        idx = ndimage.distance_transform_edt(names_raster == 0, return_distances=False,
                                             return_indices=True)
        names_raster = names_raster[idx[0], idx[1]]

    zidx = zone.ravel()
    sel = zidx > 0
    zz = zidx[sel] - n_land
    nn = names_raster.ravel()[sel]
    ys_all, xs_all = np.divmod(np.nonzero(sel)[0], W)
    area_all = area_row[ys_all]
    seas_out = []
    by_name = defaultdict(list)
    order = np.argsort(zz, kind="stable")
    bounds = np.searchsorted(zz[order], np.arange(1, n_sea + 2))
    for i in range(n_sea):
        part = order[bounds[i]:bounds[i + 1]]
        px, py = xs_all[part], ys_all[part]
        # circular mean for x so zones across the date line get a sane centre
        t = px / W * 2 * math.pi
        cx = (math.atan2(np.sin(t).mean(), np.cos(t).mean()) / (2 * math.pi) * W) % W
        # snap the centre onto the zone itself
        f = features(px.astype(np.float64), py.astype(np.float64), W)
        _, k = cKDTree(f).query(features(np.array([cx]), np.array([py.mean()]), W)[0])
        cx, cy = float(px[k]), float(py[k])
        name_id = Counter(nn[part].tolist()).most_common(1)[0][0]
        sid = n_land + 1 + i
        o = {
            "id": sid, "key": f"sea.{i + 1}", "name": name_list[name_id], "adm0": "",
            "sea": True, "area_km2": int(area_all[part].sum()), "pixels": int(len(part)),
            "center": [round(cx, 1), round(cy, 1)],
            "lat": round(proj.row_lat(cy + 0.5), 3), "lon": round(proj.col_lon(cx + 0.5), 3),
            "bbox": [int(px.min()), int(py.min()), int(px.max()), int(py.max())],
            "coastal": False, "neighbors": [], "terrain": "ocean",
        }
        seas_out.append(o)
        by_name[o["name"]].append(o)
    # Big oceans get many zones: name coastal ones after the nearest land, so
    # players read "North Atlantic Ocean off Cornwall" rather than a numeral.
    shore = [p for p in land if p["coastal"]]
    land_tree = cKDTree(features(np.array([p["center"][0] for p in shore]),
                                 np.array([p["center"][1] for p in shore]), W))
    for base, group in list(by_name.items()):
        if len(group) <= 6:
            continue
        rest = []
        used = Counter()
        for g in group:
            dd, k = land_tree.query(features(np.array([g["center"][0]]),
                                             np.array([g["center"][1]]), W)[0])
            nm = shore[k]["name"].split(" (")[0]
            if dd < 260 and used[nm] == 0:
                used[nm] += 1
                g["name"] = f"{base} off {nm}"
            else:
                rest.append(g)
        by_name[base] = rest
    for base, group in by_name.items():
        if len(group) <= 1:
            continue
        info = [{"cx": g["center"][0], "cy": g["center"][1]} for g in group]
        gx = sum(i["cx"] for i in info) / len(info)
        gy = sum(i["cy"] for i in info) / len(info)
        for g, nm in zip(group, compass_names(base, info, gx, gy)):
            g["name"] = nm

    # ---- adjacency ---------------------------------------------------------------
    final = np.where(zone > 0, zone, ids)
    adj = defaultdict(set)
    for a, b in adjacency_pairs(final):
        adj[a].add(b)
        adj[b].add(a)
    allp = land + seas_out
    for o in allp:
        o["neighbors"] = sorted(adj[o["id"]])
        if not o.get("sea"):
            o["coastal"] = any(n > n_land for n in o["neighbors"]) or o["coastal"]
    isolated = [o["name"] for o in seas_out if not o["neighbors"]]
    if isolated:
        print("sea zones without neighbours:", isolated)
    no_port = sum(1 for o in land if o["coastal"] and not any(n > n_land for n in o["neighbors"]))
    print(f"coastal provinces on lakes only: {no_port}")

    defs["provinces"] = allp
    defs["sea_start"] = n_land + 1
    with open(json_path, "w", encoding="utf-8") as fh:
        json.dump(defs, fh, ensure_ascii=False, separators=(",", ":"))
    out = np.zeros((H, W, 3), dtype=np.uint8)
    out[..., 0] = (final & 0xFF).astype(np.uint8)
    out[..., 1] = ((final >> 8) & 0xFF).astype(np.uint8)
    out[..., 2] = ((final * 53) & 0xFF).astype(np.uint8) * (final > 0)
    Image.fromarray(out, "RGB").save(png_path, optimize=True)
    print("names:", Counter(o["name"].split(" (")[0] for o in seas_out).most_common(12))


if __name__ == "__main__":
    main()

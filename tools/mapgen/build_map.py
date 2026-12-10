#!/usr/bin/env python3
"""Build the game's province map from Natural Earth admin-1 data.

Pipeline
  1. read admin-1 features and assign a 1763 owner to each (rules_1763.py)
  2. rasterise every feature onto a Miller-projected grid (feature id per pixel)
  3. carve out large lakes
  4. merge features that are too small into same-owner neighbours
  5. split provinces that are too large (k-means on pixel positions)
  6. re-evaluate owners on split pieces, assign stable keys and ids
  7. write provinces.png (id encoded in R+G*256), provinces.json (definitions,
     adjacency), water.png (distance-to-coast shading) and the 1763 scenario

Usage
  python3 tools/mapgen/build_map.py --ne-dir /path/to/natural_earth --out game

The Natural Earth folder must contain the unzipped
  ne_10m_admin_1_states_provinces/  and  ne_10m_lakes/
"""
import argparse
import heapq
import json
import math
import os
import sys
from collections import Counter, defaultdict

import numpy as np
import shapefile  # pyshp
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rules_1763 as rules  # noqa: E402

EARTH_R_KM = 6371.0
LAT_TOP = 76.0
LAT_BOTTOM = -56.0
SKIP_ADM0 = {"ATA", "ATF", "HMD", "SGS", "CLP", "PGA", "KAS", "KAB", "IOA"}


# --------------------------------------------------------------------------
# projection (Miller cylindrical)
# --------------------------------------------------------------------------
def miller_y(lat_deg):
    lat = math.radians(lat_deg)
    return 1.25 * math.log(math.tan(math.pi / 4 + 0.4 * lat))


def miller_lat(y):
    return math.degrees(2.5 * math.atan(math.exp(0.8 * y)) - 0.625 * math.pi)


class Projection:
    def __init__(self, width):
        self.w = width
        self.y_top = miller_y(LAT_TOP)
        self.y_bot = miller_y(LAT_BOTTOM)
        self.h = int(round(width * (self.y_top - self.y_bot) / (2 * math.pi)))

    def to_px(self, lon, lat):
        x = (lon + 180.0) / 360.0 * self.w
        y = (self.y_top - miller_y(max(-85.0, min(85.0, lat)))) / (self.y_top - self.y_bot) * self.h
        return x, y

    def row_lat(self, row):
        """Latitude at the top edge of a pixel row (row may be fractional)."""
        y = self.y_top - row / self.h * (self.y_top - self.y_bot)
        return miller_lat(y)

    def col_lon(self, col):
        return col / self.w * 360.0 - 180.0

    def row_area_km2(self):
        """Area of a single pixel in each row, in km^2."""
        dlon = 2 * math.pi / self.w
        out = np.empty(self.h, dtype=np.float64)
        for r in range(self.h):
            a = math.radians(self.row_lat(r))
            b = math.radians(self.row_lat(r + 1))
            out[r] = EARTH_R_KM ** 2 * dlon * (math.sin(a) - math.sin(b))
        return out


def signed_area(pts):
    s = 0.0
    for i in range(len(pts) - 1):
        s += pts[i][0] * pts[i + 1][1] - pts[i + 1][0] * pts[i][1]
    return s / 2.0


def rasterise_shape(shape, proj, raster, value):
    pts = shape.points
    parts = list(shape.parts) + [len(pts)]
    rings = []
    for i in range(len(parts) - 1):
        ring = pts[parts[i]:parts[i + 1]]
        if len(ring) < 3:
            continue
        hole = signed_area(ring) > 0  # shapefile outer rings are clockwise
        rings.append((hole, [proj.to_px(lon, lat) for lon, lat in ring]))
    if not rings:
        return
    xs = [p[0] for _, r in rings for p in r]
    ys = [p[1] for _, r in rings for p in r]
    x0, x1 = max(0, int(math.floor(min(xs)))), min(proj.w, int(math.ceil(max(xs))) + 1)
    y0, y1 = max(0, int(math.floor(min(ys)))), min(proj.h, int(math.ceil(max(ys))) + 1)
    if x1 <= x0 or y1 <= y0:
        return
    mask = Image.new("L", (x1 - x0, y1 - y0), 0)
    draw = ImageDraw.Draw(mask)
    for hole, ring in rings:
        if not hole:
            draw.polygon([(x - x0, y - y0) for x, y in ring], fill=1)
    for hole, ring in rings:
        if hole:
            draw.polygon([(x - x0, y - y0) for x, y in ring], fill=0)
    m = np.asarray(mask, dtype=bool)
    raster[y0:y1, x0:x1][m] = value


# --------------------------------------------------------------------------
# adjacency helpers
# --------------------------------------------------------------------------
def adjacency_pairs(raster, wrap=True):
    """Return unique (a, b) pairs, a < b, both non-zero, of 4-neighbour contacts."""
    pairs = []
    a, b = raster[:, :-1], raster[:, 1:]
    pairs.append((a[a != b], b[a != b]))
    a, b = raster[:-1, :], raster[1:, :]
    pairs.append((a[a != b], b[a != b]))
    if wrap:
        a, b = raster[:, -1], raster[:, 0]
        pairs.append((a[a != b], b[a != b]))
    aa = np.concatenate([p[0] for p in pairs]).astype(np.int64)
    bb = np.concatenate([p[1] for p in pairs]).astype(np.int64)
    keep = (aa != 0) & (bb != 0)
    aa, bb = aa[keep], bb[keep]
    lo, hi = np.minimum(aa, bb), np.maximum(aa, bb)
    enc = np.unique(lo * (1 << 32) + hi)
    return [(int(e >> 32), int(e & 0xFFFFFFFF)) for e in enc]


def coastal_ids(raster):
    ids = set()
    for a, b in ((raster[:, :-1], raster[:, 1:]), (raster[:-1, :], raster[1:, :])):
        m = (a == 0) & (b != 0)
        ids.update(np.unique(b[m]).tolist())
        m = (b == 0) & (a != 0)
        ids.update(np.unique(a[m]).tolist())
    ids.discard(0)
    return ids


# --------------------------------------------------------------------------
# main build
# --------------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ne-dir", required=True)
    ap.add_argument("--out", required=True, help="Godot project folder (game/)")
    ap.add_argument("--width", type=int, default=8192)
    ap.add_argument("--min-km2", type=float, default=7000.0, help="merge regions smaller than this")
    ap.add_argument("--max-km2", type=float, default=90000.0, help="split provinces larger than this")
    ap.add_argument("--split-target-km2", type=float, default=60000.0)
    ap.add_argument("--min-pixels", type=int, default=5, help="drop/merge provinces with fewer pixels")
    ap.add_argument("--lake-scalerank", type=int, default=3)
    args = ap.parse_args()

    proj = Projection(args.width)
    W, H = proj.w, proj.h
    print(f"grid {W}x{H}")
    row_area = proj.row_area_km2()

    # ---- 1. features ------------------------------------------------------
    shp = shapefile.Reader(os.path.join(args.ne_dir, "ne_10m_admin_1_states_provinces",
                                        "ne_10m_admin_1_states_provinces.shp"), encoding="utf-8")
    feats = [None]  # 1-based
    raster = np.zeros((H, W), dtype=np.int32)
    seen_codes = Counter()
    for sr in shp.iterShapeRecords():
        rec = sr.record
        adm0 = rec["adm0_a3"]
        if adm0 in SKIP_ADM0 or sr.shape.shapeType == shapefile.NULL:
            continue
        name = (rec["name"] or rec["name_en"] or rec["gn_name"] or rec["adm1_code"]).strip()
        code = rec["adm1_code"]
        seen_codes[code] += 1
        if seen_codes[code] > 1:
            code = f"{code}~{seen_codes[code]}"
        f = {
            "fid": len(feats), "adm0": adm0, "name": name, "region": rec["region"] or "",
            "code": code, "lat": rec["latitude"], "lon": rec["longitude"],
        }
        f["owner"] = rules.owner(adm0, name, f["region"], f["lat"], f["lon"])
        feats.append(f)
        rasterise_shape(sr.shape, proj, raster, f["fid"])
    print(f"rasterised {len(feats) - 1} features")

    # ---- 2. lakes ---------------------------------------------------------
    lakes = shapefile.Reader(os.path.join(args.ne_dir, "ne_10m_lakes", "ne_10m_lakes.shp"))
    n_lakes = 0
    for sr in lakes.iterShapeRecords():
        if sr.record["scalerank"] <= args.lake_scalerank:
            rasterise_shape(sr.shape, proj, raster, 0)
            n_lakes += 1
    print(f"carved {n_lakes} lakes")

    # ---- 3. per-feature area and adjacency --------------------------------
    nfe = len(feats)
    pix = np.bincount(raster.ravel(), minlength=nfe)
    area = np.bincount(raster.ravel(), weights=np.broadcast_to(row_area[:, None], raster.shape).ravel(),
                       minlength=nfe)
    for f in feats[1:]:
        f["pixels"] = int(pix[f["fid"]])
        f["area"] = float(area[f["fid"]])
    nbrs = defaultdict(set)
    for a, b in adjacency_pairs(raster):
        nbrs[a].add(b)
        nbrs[b].add(a)

    # ---- 4. merge small regions -------------------------------------------
    parent = list(range(nfe))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    g_area = {f["fid"]: f["area"] for f in feats[1:]}
    g_pix = {f["fid"]: f["pixels"] for f in feats[1:]}
    g_nbrs = {f["fid"]: set(nbrs[f["fid"]]) for f in feats[1:]}
    g_owner = {f["fid"]: f["owner"] for f in feats[1:]}
    g_adm0 = {f["fid"]: f["adm0"] for f in feats[1:]}
    g_region = {f["fid"]: f["region"] for f in feats[1:]}

    def merge(a, b):  # merge group b into a
        parent[b] = a
        g_area[a] += g_area.pop(b)
        g_pix[a] += g_pix.pop(b)
        nb = g_nbrs.pop(b)
        for n in nb:
            if n in g_nbrs:
                g_nbrs[n].discard(b)
                if n != a:
                    g_nbrs[n].add(a)
        g_nbrs[a] = (g_nbrs[a] | nb) - {a, b}
        for d in (g_owner, g_adm0, g_region):
            d.pop(b)

    heap = [(g_area[g], g) for g in g_area if g_area[g] < args.min_km2]
    heapq.heapify(heap)
    merges = 0
    while heap:
        ar, g = heapq.heappop(heap)
        if g not in g_area or abs(g_area[g] - ar) > 1e-6 or g_area[g] >= args.min_km2:
            continue
        cands = [n for n in g_nbrs[g] if g_owner.get(n) == g_owner[g]]
        if not cands:
            continue

        def score(n):
            return (0 if g_adm0[n] == g_adm0[g] else 1,
                    0 if g_region[n] == g_region[g] else 1,
                    g_area[n])
        target = min(cands, key=score)
        # keep the identity (name/key) of the larger partner
        big, small = (target, g) if g_area[target] >= g_area[g] else (g, target)
        merge(big, small)
        merges += 1
        if g_area[big] < args.min_km2:
            heapq.heappush(heap, (g_area[big], big))
    print(f"merged {merges} small regions -> {len(g_area)} groups")

    # tiny leftovers: fold into any land neighbour, otherwise drop to water
    for g in sorted(list(g_area.keys())):
        if g in g_area and g_pix[g] < args.min_pixels:
            if g_nbrs[g]:
                target = max(g_nbrs[g], key=lambda n: g_area[n])
                merge(target, g)
            else:
                parent[g] = 0
                for d in (g_area, g_pix, g_nbrs, g_owner, g_adm0, g_region):
                    d.pop(g)

    lut = np.zeros(nfe, dtype=np.int32)
    for fid in range(1, nfe):
        r = find(fid)
        lut[fid] = r if r in g_area else 0
    raster = lut[raster]
    # members of each group, largest member first (gives the group its name/key)
    members = defaultdict(list)
    for f in feats[1:]:
        if lut[f["fid"]]:
            members[lut[f["fid"]]].append(f)
    for g in members:
        members[g].sort(key=lambda f: -f["area"])

    # ---- 5. split large groups --------------------------------------------
    flat = raster.ravel()
    order = np.argsort(flat, kind="stable")
    counts = np.bincount(flat, minlength=nfe)
    starts = np.concatenate([[0], np.cumsum(counts)])
    row_lat_c = np.array([proj.row_lat(r + 0.5) for r in range(H)])
    col_lon_c = np.array([proj.col_lon(c + 0.5) for c in range(W)])

    provinces = []  # final list of dicts with 'pixels_idx'
    next_label = 1
    final = np.zeros_like(raster)
    rng = np.random.default_rng(1763)

    def piece_center(idx):
        ys, xs = idx // W, idx % W
        return float(xs.mean()), float(ys.mean())

    for g in sorted(members.keys()):
        idx = order[starts[g]:starts[g + 1]]
        base = members[g][0]
        g_ar = g_area[g]
        if g_ar <= args.max_km2 or idx.size < 200:
            labels = np.zeros(idx.size, dtype=np.int32)
            k = 1
        else:
            k = int(math.ceil(g_ar / args.split_target_km2))
            ys, xs = idx // W, idx % W
            lat = row_lat_c[ys]
            lon = col_lon_c[xs]
            # local equirectangular frame centred on the group (relative longitude,
            # wrapped across the antimeridian) so distances are roughly true
            lon0 = float(lon[0])
            rel = (lon - lon0 + 180.0) % 360.0 - 180.0
            rel -= rel.mean()
            coslat = np.cos(np.radians(lat))
            pts = np.stack([rel * coslat, lat], axis=1)
            sample = pts if len(pts) <= 40000 else pts[rng.choice(len(pts), 40000, replace=False)]
            # farthest-point init, then Lloyd iterations
            centers = [sample[0]]
            d = np.full(len(sample), np.inf)
            for _ in range(1, k):
                d = np.minimum(d, ((sample - centers[-1]) ** 2).sum(1))
                centers.append(sample[int(d.argmax())])
            centers = np.array(centers)
            for _ in range(25):
                dist = ((sample[:, None, :] - centers[None, :, :]) ** 2).sum(2)
                lab = dist.argmin(1)
                for c in range(k):
                    sel = sample[lab == c]
                    if len(sel):
                        centers[c] = sel.mean(0)
            labels = np.empty(idx.size, dtype=np.int32)
            for s in range(0, idx.size, 500000):
                chunk = pts[s:s + 500000]
                labels[s:s + 500000] = ((chunk[:, None, :] - centers[None, :, :]) ** 2).sum(2).argmin(1)
        # write provisional labels
        piece_ids = []
        for c in range(k):
            sel = idx[labels == c]
            if sel.size == 0:
                continue
            final.ravel()[sel] = next_label
            piece_ids.append(next_label)
            next_label += 1
        provinces.append({"group": g, "base": base, "pieces": piece_ids, "area": g_ar,
                          "members": members[g]})

    # fix disconnected fragments of split pieces (reassign to touching sibling)
    for p in provinces:
        if len(p["pieces"]) < 2:
            continue
        sib = set(p["pieces"])
        # bounding box of whole group
        all_idx = order[starts[p["group"]]:starts[p["group"] + 1]]
        ys, xs = all_idx // W, all_idx % W
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        sub = final[y0:y1, x0:x1]
        for pid in p["pieces"]:
            lab, n = ndimage.label(sub == pid)
            if n <= 1:
                continue
            sizes = ndimage.sum(np.ones_like(lab), lab, index=range(1, n + 1))
            keep = int(np.argmax(sizes)) + 1
            for comp in range(1, n + 1):
                if comp == keep:
                    continue
                m = lab == comp
                ring = ndimage.binary_dilation(m) & ~m
                touching = [v for v in sub[ring].tolist() if v in sib and v != pid]
                if touching:
                    sub[m] = Counter(touching).most_common(1)[0][0]

    # ---- 6. assemble final provinces --------------------------------------
    final_flat = final.ravel()
    order2 = np.argsort(final_flat, kind="stable")
    counts2 = np.bincount(final_flat, minlength=next_label)
    starts2 = np.concatenate([[0], np.cumsum(counts2)])
    pix_area = row_area[np.arange(H)]

    out = []
    for p in provinces:
        base = p["base"]
        name = rules.RENAMES.get((base["adm0"], base["name"]), base["name"])
        info = []
        for pid in p["pieces"]:
            idx = order2[starts2[pid]:starts2[pid + 1]]
            if idx.size == 0:
                continue
            ys, xs = idx // W, idx % W
            cx, cy = float(xs.mean()), float(ys.mean())
            info.append({"label": pid, "idx_count": int(idx.size), "cx": cx, "cy": cy,
                         "area": float(pix_area[ys].sum()),
                         "bbox": [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]})
        if not info:
            continue
        gx = sum(i["cx"] * i["idx_count"] for i in info) / sum(i["idx_count"] for i in info)
        gy = sum(i["cy"] * i["idx_count"] for i in info) / sum(i["idx_count"] for i in info)
        info.sort(key=lambda i: (round(i["cy"] / 50), i["cx"]))
        names = compass_names(name, info, gx, gy) if len(info) > 1 else [name]
        for n_i, (i, nm) in enumerate(zip(info, names)):
            key = base["code"] if len(info) == 1 else f"{base['code']}.{n_i + 1}"
            lat = proj.row_lat(i["cy"] + 0.5)
            lon = proj.col_lon(i["cx"] + 0.5)
            own = rules.owner(base["adm0"], base["name"], base["region"], lat, lon) if len(info) > 1 \
                else g_owner[p["group"]]
            out.append({"key": key, "name": nm, "adm0": base["adm0"], "owner": own,
                        "label": i["label"], "pixels": i["idx_count"], "area_km2": round(i["area"]),
                        "center": [round(i["cx"], 1), round(i["cy"], 1)],
                        "lat": round(lat, 3), "lon": round(lon, 3), "bbox": i["bbox"],
                        "sources": [m["name"] for m in p["members"]][:12]})

    out.sort(key=lambda o: o["key"])
    relabel = np.zeros(next_label, dtype=np.int32)
    for i, o in enumerate(out):
        o["id"] = i + 1
        relabel[o["label"]] = i + 1
    final = relabel[final]
    if len(out) >= 65535:
        raise SystemExit("too many provinces for 16-bit ids")

    adj = defaultdict(set)
    for a, b in adjacency_pairs(final):
        adj[a].add(b)
        adj[b].add(a)
    coast = coastal_ids(final)
    for o in out:
        o["neighbors"] = sorted(adj[o["id"]])
        o["coastal"] = o["id"] in coast
        del o["label"]
    print(f"final provinces: {len(out)}")

    # ---- 7. write outputs --------------------------------------------------
    map_dir = os.path.join(args.out, "data", "map")
    os.makedirs(map_dir, exist_ok=True)
    rgb = np.zeros((H, W, 3), dtype=np.uint8)
    rgb[..., 0] = (final & 0xFF).astype(np.uint8)
    rgb[..., 1] = ((final >> 8) & 0xFF).astype(np.uint8)
    rgb[..., 2] = ((final * 53) & 0xFF).astype(np.uint8) * (final > 0)
    Image.fromarray(rgb, "RGB").save(os.path.join(map_dir, "provinces.png"), optimize=True)

    # distance-to-coast for water shading, quarter resolution
    q = 4
    land = final[: H - H % q, : W - W % q].reshape(H // q, q, W // q, q).max(axis=(1, 3)) > 0
    dist = ndimage.distance_transform_edt(~land)
    water = np.clip(dist * 6.0, 0, 255).astype(np.uint8)
    Image.fromarray(water, "L").save(os.path.join(map_dir, "water.png"), optimize=True)

    # ---- scenario -----------------------------------------------------------
    with open(os.path.join(args.out, "data", "common", "countries.json"), encoding="utf-8") as fh:
        countries = json.load(fh)["countries"]
    tags = {c["tag"] for c in countries}
    owners = {o["key"]: o["owner"] for o in out if o["owner"]}
    unknown = sorted({t for t in owners.values() if t not in tags})
    if unknown:
        raise SystemExit(f"owner tags missing from countries.json: {unknown}")
    by_owner = defaultdict(list)
    for o in out:
        if o["owner"]:
            by_owner[o["owner"]].append(o)
    capitals = {}
    for c in countries:
        t = c["tag"]
        if not by_owner[t]:
            print(f"WARNING: {t} owns no provinces")
            continue
        lat, lon = c["capital_hint"]
        x, y = proj.to_px(lon, lat)
        x, y = int(x) % W, min(H - 1, max(0, int(y)))
        pid = int(final[y, x])
        best = None
        if pid and out[pid - 1]["owner"] == t:
            best = out[pid - 1]
        else:
            best = min(by_owner[t], key=lambda o: (o["center"][0] - x) ** 2 + (o["center"][1] - y) ** 2)
        capitals[t] = best["key"]
        if c.get("capital_name"):
            best["name"] = c["capital_name"]
    defs = {
        "version": 1,
        "source": "Natural Earth 1:10m admin-1 (public domain)",
        "width": W, "height": H,
        "projection": {"type": "miller", "lat_top": LAT_TOP, "lat_bottom": LAT_BOTTOM},
        "provinces": [{k: o[k] for k in ("id", "key", "name", "adm0", "area_km2", "pixels",
                                          "center", "lat", "lon", "bbox", "coastal", "neighbors")}
                      for o in out],
    }
    with open(os.path.join(map_dir, "provinces.json"), "w", encoding="utf-8") as fh:
        json.dump(defs, fh, ensure_ascii=False, separators=(",", ":"))

    scen_dir = os.path.join(args.out, "data", "scenarios", "1763")
    os.makedirs(scen_dir, exist_ok=True)
    scenario = {
        "name": "The Peace of Paris",
        "start_date": "1763-02-16",
        "description": "The Seven Years' War has just ended. Britain stands triumphant in North America and India, France counts her losses, and Spain and Portugal guard aging empires. Unrest stirs in the colonies.",
        "capitals": capitals,
        "owners": dict(sorted(owners.items())),
    }
    with open(os.path.join(scen_dir, "setup.json"), "w", encoding="utf-8") as fh:
        json.dump(scenario, fh, ensure_ascii=False, indent=1)

    # report
    print("provinces per owner:")
    for t, lst in sorted(by_owner.items(), key=lambda kv: -len(kv[1])):
        print(f"  {t}: {len(lst)}", end="")
    print()
    print(f"unclaimed provinces: {sum(1 for o in out if not o['owner'])}")


def compass_names(base, info, gx, gy):
    dirs = ["East", "Southeast", "South", "Southwest", "West", "Northwest", "North", "Northeast"]
    span = max(1.0, max(math.hypot(i["cx"] - gx, i["cy"] - gy) for i in info))
    raw = []
    for i in info:
        dx, dy = i["cx"] - gx, i["cy"] - gy
        if math.hypot(dx, dy) < 0.3 * span:
            raw.append("Central")
        else:
            ang = math.degrees(math.atan2(dy, dx)) % 360  # y grows downward
            raw.append(dirs[int(((ang + 22.5) % 360) // 45)])
    counts = Counter(raw)
    seen = Counter()
    names = []
    for r in raw:
        seen[r] += 1
        suffix = r if counts[r] == 1 else f"{r} {roman(seen[r])}"
        names.append(f"{base} ({suffix})")
    return names


def roman(n):
    vals = [(10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
    s = ""
    for v, r in vals:
        while n >= v:
            s += r
            n -= v
    return s


if __name__ == "__main__":
    main()

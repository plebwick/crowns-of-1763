class_name Icons
extends RefCounted
## A small vector icon set drawn in code, so the game needs no image assets
## for its interface and every icon stays crisp at any size.
##
## Each icon is a list of shapes in a 0..1 box (y down), painted in order.
## Shapes are signed distance functions, which gives smooth anti-aliased
## edges. Use Icons.tex("coin", 20) for a cached texture, or add an icon by
## adding an entry to _defs().
##
## Shape entries: [kind, args..., {options}]
##   ["circle", cx, cy, r]          ["ring", cx, cy, r, width]
##   ["box", cx, cy, hw, hh, round, angle_degrees]
##   ["seg", ax, ay, bx, by, width] ["poly", [x, y, x, y, ...]]
## Options: "c": colour key ("main", "dark", "light", "accent" or a hex
## string), "sub": true to cut the shape out of what is below.

static var _cache := {}
static var _defs_cache := {}


static func tex(name: String, size := 20, color := Color("#e9d9b0")) -> Texture2D:
	var key := "%s|%d|%s" % [name, size, color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var img := render(name, size, color)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


static func has(name: String) -> bool:
	return _defs().has(name)


static func render(name: String, size: int, color: Color) -> Image:
	var shapes: Array = _defs().get(name, _defs()["dot"])
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pal := {
		"main": color,
		"dark": color.darkened(0.55),
		"light": color.lightened(0.45),
		"accent": Color("#d9ad55"),
		"shadow": Color(0, 0, 0, 0.55),
	}
	var px := 1.0 / size
	for y in size:
		for x in size:
			var p := Vector2((x + 0.5) * px, (y + 0.5) * px)
			var col := Color(0, 0, 0, 0)
			for s: Array in shapes:
				var opts: Dictionary = s[s.size() - 1] if s[s.size() - 1] is Dictionary else {}
				var d := _sdf(s, p)
				var cov := clampf(0.5 - d / px, 0.0, 1.0)
				if cov <= 0.0:
					continue
				if opts.get("sub", false):
					col.a *= 1.0 - cov
					continue
				var ck: String = opts.get("c", "main")
				var sc: Color = pal[ck] if pal.has(ck) else Color(ck)
				var a := cov * sc.a
				var out_a := a + col.a * (1.0 - a)
				if out_a > 0.0:
					var rgb := (Vector3(sc.r, sc.g, sc.b) * a + Vector3(col.r, col.g, col.b) * col.a * (1.0 - a)) / out_a
					col = Color(rgb.x, rgb.y, rgb.z, out_a)
			img.set_pixel(x, y, col)
	return img


static func _sdf(s: Array, p: Vector2) -> float:
	match String(s[0]):
		"circle":
			return p.distance_to(Vector2(s[1], s[2])) - float(s[3])
		"ring":
			return absf(p.distance_to(Vector2(s[1], s[2])) - float(s[3])) - float(s[4]) * 0.5
		"box":
			var c := Vector2(s[1], s[2])
			var q := p - c
			var ang := deg_to_rad(float(s[6]) if s.size() > 6 and not s[6] is Dictionary else 0.0)
			if ang != 0.0:
				q = q.rotated(-ang)
			var r := float(s[5]) if s.size() > 5 and not s[5] is Dictionary else 0.0
			var b := Vector2(float(s[3]) - r, float(s[4]) - r)
			var dq := Vector2(absf(q.x), absf(q.y)) - b
			return Vector2(maxf(dq.x, 0.0), maxf(dq.y, 0.0)).length() + minf(maxf(dq.x, dq.y), 0.0) - r
		"seg":
			var a := Vector2(s[1], s[2])
			var bb := Vector2(s[3], s[4])
			var pa := p - a
			var ba := bb - a
			var h := clampf(pa.dot(ba) / maxf(ba.dot(ba), 1e-9), 0.0, 1.0)
			return (pa - ba * h).length() - float(s[5]) * 0.5
		"poly":
			return _poly_sdf(s[1], p)
	return 1.0


static func _poly_sdf(pts: Array, p: Vector2) -> float:
	var n := pts.size() / 2
	var v0 := Vector2(pts[0], pts[1])
	var d := (p - v0).length_squared()
	var sgn := 1.0
	var j := n - 1
	for i in n:
		var vi := Vector2(pts[i * 2], pts[i * 2 + 1])
		var vj := Vector2(pts[j * 2], pts[j * 2 + 1])
		var e := vj - vi
		var w := p - vi
		var b := w - e * clampf(w.dot(e) / maxf(e.dot(e), 1e-9), 0.0, 1.0)
		d = minf(d, b.length_squared())
		var c1 := p.y >= vi.y
		var c2 := p.y < vj.y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3):
			sgn = -sgn
		j = i
	return sgn * sqrt(d)


static func _star(cx: float, cy: float, r_out: float, r_in: float, points := 5) -> Array:
	var pts := []
	for i in points * 2:
		var r := r_out if i % 2 == 0 else r_in
		var a := -PI / 2.0 + PI * i / points
		pts.append(cx + cos(a) * r)
		pts.append(cy + sin(a) * r)
	return pts


static func _defs() -> Dictionary:
	if not _defs_cache.is_empty():
		return _defs_cache
	var d := {}
	d["dot"] = [["circle", 0.5, 0.5, 0.2]]
	d["coin"] = [["circle", 0.5, 0.5, 0.42, {"c": "dark"}], ["circle", 0.5, 0.5, 0.36],
		["ring", 0.5, 0.5, 0.27, 0.05, {"c": "dark"}], ["box", 0.5, 0.5, 0.05, 0.15, 0.02, {"c": "dark"}]]
	d["coins"] = [["box", 0.5, 0.78, 0.34, 0.1, 0.08, {"c": "dark"}], ["box", 0.5, 0.74, 0.32, 0.08, 0.07],
		["box", 0.5, 0.56, 0.34, 0.1, 0.08, {"c": "dark"}], ["box", 0.5, 0.52, 0.32, 0.08, 0.07],
		["box", 0.5, 0.34, 0.34, 0.1, 0.08, {"c": "dark"}], ["box", 0.5, 0.3, 0.32, 0.08, 0.07]]
	d["person"] = [["circle", 0.5, 0.3, 0.16], ["box", 0.5, 0.78, 0.3, 0.22, 0.14]]
	d["swords"] = [["seg", 0.2, 0.2, 0.8, 0.8, 0.09], ["seg", 0.8, 0.2, 0.2, 0.8, 0.09],
		["seg", 0.62, 0.84, 0.84, 0.62, 0.08, {"c": "dark"}], ["seg", 0.16, 0.62, 0.38, 0.84, 0.08, {"c": "dark"}]]
	d["sword"] = [["seg", 0.5, 0.1, 0.5, 0.7, 0.12], ["seg", 0.3, 0.7, 0.7, 0.7, 0.08], ["seg", 0.5, 0.7, 0.5, 0.9, 0.09, {"c": "dark"}]]
	d["anchor"] = [["ring", 0.5, 0.2, 0.09, 0.06], ["seg", 0.5, 0.3, 0.5, 0.86, 0.09], ["seg", 0.3, 0.38, 0.7, 0.38, 0.07],
		["ring", 0.5, 0.55, 0.31, 0.08], ["box", 0.5, 0.4, 0.4, 0.17, 0.0, {"sub": true}],
		["seg", 0.5, 0.3, 0.5, 0.86, 0.09]]
	d["scales"] = [["seg", 0.5, 0.15, 0.5, 0.85, 0.08], ["seg", 0.15, 0.3, 0.85, 0.3, 0.07], ["seg", 0.3, 0.88, 0.7, 0.88, 0.09],
		["poly", [0.05, 0.6, 0.35, 0.6, 0.2, 0.32]], ["poly", [0.65, 0.6, 0.95, 0.6, 0.8, 0.32]],
		["poly", [0.08, 0.58, 0.32, 0.58, 0.2, 0.36], {"sub": true}], ["poly", [0.68, 0.58, 0.92, 0.58, 0.8, 0.36], {"sub": true}],
		["box", 0.2, 0.62, 0.15, 0.05, 0.05], ["box", 0.8, 0.62, 0.15, 0.05, 0.05]]
	d["star"] = [["poly", _star(0.5, 0.53, 0.45, 0.19)]]
	d["crown"] = [["poly", [0.1, 0.78, 0.1, 0.3, 0.3, 0.52, 0.5, 0.22, 0.7, 0.52, 0.9, 0.3, 0.9, 0.78]],
		["box", 0.5, 0.82, 0.4, 0.06, 0.02, {"c": "dark"}], ["circle", 0.5, 0.2, 0.07], ["circle", 0.1, 0.28, 0.06], ["circle", 0.9, 0.28, 0.06]]
	d["pillar"] = [["poly", [0.08, 0.32, 0.5, 0.1, 0.92, 0.32]], ["box", 0.5, 0.86, 0.42, 0.06, 0.01],
		["box", 0.24, 0.58, 0.06, 0.22], ["box", 0.42, 0.58, 0.06, 0.22], ["box", 0.58, 0.58, 0.06, 0.22], ["box", 0.76, 0.58, 0.06, 0.22]]
	d["letter"] = [["box", 0.5, 0.52, 0.42, 0.3, 0.05], ["poly", [0.1, 0.25, 0.9, 0.25, 0.5, 0.58], {"c": "dark"}],
		["poly", [0.16, 0.25, 0.84, 0.25, 0.5, 0.52]], ["circle", 0.5, 0.56, 0.08, {"c": "#b0392e"}]]
	d["gear"] = [["circle", 0.5, 0.5, 0.3]]
	for i in 8:
		d["gear"].append(["box", 0.5 + cos(i * PI / 4.0) * 0.33, 0.5 + sin(i * PI / 4.0) * 0.33, 0.09, 0.07, 0.02, rad_to_deg(i * PI / 4.0)])
	d["gear"].append(["circle", 0.5, 0.5, 0.12, {"sub": true}])
	d["bulb"] = [["circle", 0.5, 0.4, 0.28], ["box", 0.5, 0.7, 0.13, 0.08, 0.02], ["box", 0.5, 0.82, 0.12, 0.04, 0.02, {"c": "dark"}],
		["box", 0.5, 0.9, 0.08, 0.03, 0.02, {"c": "dark"}], ["seg", 0.42, 0.42, 0.5, 0.52, 0.04, {"c": "dark"}], ["seg", 0.58, 0.42, 0.5, 0.52, 0.04, {"c": "dark"}]]
	d["ship"] = [["poly", [0.08, 0.66, 0.92, 0.66, 0.76, 0.88, 0.24, 0.88]], ["seg", 0.5, 0.1, 0.5, 0.66, 0.05],
		["poly", [0.54, 0.14, 0.86, 0.56, 0.54, 0.56]], ["poly", [0.46, 0.22, 0.46, 0.56, 0.2, 0.56]]]
	d["sun"] = [["circle", 0.5, 0.5, 0.2]]
	for i in 8:
		var a := i * PI / 4.0
		d["sun"].append(["seg", 0.5 + cos(a) * 0.3, 0.5 + sin(a) * 0.3, 0.5 + cos(a) * 0.44, 0.5 + sin(a) * 0.44, 0.07])
	d["shield"] = [["poly", [0.15, 0.15, 0.85, 0.15, 0.85, 0.5, 0.5, 0.9, 0.15, 0.5]],
		["poly", [0.22, 0.22, 0.78, 0.22, 0.78, 0.48, 0.5, 0.8, 0.22, 0.48], {"c": "dark"}]]
	d["shields"] = [["poly", [0.05, 0.12, 0.55, 0.12, 0.55, 0.42, 0.3, 0.72, 0.05, 0.42], {"c": "dark"}],
		["poly", [0.4, 0.3, 0.95, 0.3, 0.95, 0.62, 0.675, 0.95, 0.4, 0.62]]]
	d["broken_shield"] = d["shield"] + [["seg", 0.45, 0.1, 0.58, 0.42, 0.07, {"sub": true}], ["seg", 0.58, 0.42, 0.44, 0.62, 0.07, {"sub": true}]]
	d["scroll"] = [["box", 0.5, 0.5, 0.3, 0.36, 0.03], ["circle", 0.2, 0.16, 0.08, {"c": "dark"}], ["circle", 0.8, 0.84, 0.08, {"c": "dark"}],
		["seg", 0.32, 0.36, 0.68, 0.36, 0.04, {"c": "dark"}], ["seg", 0.32, 0.5, 0.68, 0.5, 0.04, {"c": "dark"}], ["seg", 0.32, 0.64, 0.56, 0.64, 0.04, {"c": "dark"}]]
	d["seal_scroll"] = d["scroll"] + [["circle", 0.66, 0.72, 0.12, {"c": "#b0392e"}]]
	d["book"] = [["box", 0.5, 0.5, 0.36, 0.38, 0.04, {"c": "dark"}], ["box", 0.53, 0.47, 0.31, 0.35, 0.03],
		["seg", 0.32, 0.3, 0.72, 0.3, 0.04, {"c": "dark"}], ["seg", 0.32, 0.44, 0.72, 0.44, 0.04, {"c": "dark"}], ["seg", 0.32, 0.58, 0.62, 0.58, 0.04, {"c": "dark"}]]
	d["bars"] = [["box", 0.22, 0.68, 0.1, 0.2, 0.02], ["box", 0.5, 0.55, 0.1, 0.33, 0.02], ["box", 0.78, 0.4, 0.1, 0.48, 0.02]]
	d["castle"] = [["box", 0.5, 0.65, 0.36, 0.28, 0.01], ["box", 0.2, 0.33, 0.08, 0.08], ["box", 0.5, 0.33, 0.08, 0.08], ["box", 0.8, 0.33, 0.08, 0.08],
		["box", 0.5, 0.78, 0.1, 0.15, 0.08, {"sub": true}]]
	d["hammer"] = [["seg", 0.3, 0.86, 0.62, 0.38, 0.1, {"c": "dark"}], ["box", 0.64, 0.3, 0.24, 0.1, 0.03, 45.0]]
	d["mountain"] = [["poly", [0.02, 0.85, 0.38, 0.22, 0.74, 0.85]], ["poly", [0.4, 0.85, 0.66, 0.4, 0.98, 0.85], {"c": "dark"}],
		["poly", [0.29, 0.38, 0.38, 0.22, 0.47, 0.38], {"c": "light"}]]
	d["flag"] = [["seg", 0.2, 0.1, 0.2, 0.92, 0.07], ["poly", [0.22, 0.12, 0.85, 0.25, 0.22, 0.52]]]
	d["grid"] = [["box", 0.28, 0.28, 0.17, 0.17, 0.03], ["box", 0.72, 0.28, 0.17, 0.17, 0.03], ["box", 0.28, 0.72, 0.17, 0.17, 0.03], ["box", 0.72, 0.72, 0.17, 0.17, 0.03]]
	d["globe"] = [["ring", 0.5, 0.5, 0.38, 0.07], ["seg", 0.12, 0.5, 0.88, 0.5, 0.05], ["ring", 0.5, 0.5, 0.2, 0.05],
		["box", 0.5, 0.5, 0.05, 0.4]]
	d["handshake"] = [["seg", 0.08, 0.45, 0.4, 0.45, 0.14], ["seg", 0.6, 0.55, 0.92, 0.55, 0.14],
		["box", 0.5, 0.5, 0.2, 0.12, 0.08, -20.0, {"c": "light"}]]
	d["exclaim"] = [["circle", 0.5, 0.5, 0.44], ["box", 0.5, 0.4, 0.06, 0.2, 0.05, {"c": "dark"}], ["circle", 0.5, 0.75, 0.07, {"c": "dark"}]]
	d["plus"] = [["seg", 0.5, 0.2, 0.5, 0.8, 0.14], ["seg", 0.2, 0.5, 0.8, 0.5, 0.14]]
	d["minus"] = [["seg", 0.2, 0.5, 0.8, 0.5, 0.14]]
	d["close"] = [["seg", 0.25, 0.25, 0.75, 0.75, 0.12], ["seg", 0.75, 0.25, 0.25, 0.75, 0.12]]
	d["play"] = [["poly", [0.28, 0.18, 0.82, 0.5, 0.28, 0.82]]]
	d["pause"] = [["box", 0.33, 0.5, 0.1, 0.32, 0.02], ["box", 0.67, 0.5, 0.1, 0.32, 0.02]]
	d["clock"] = [["ring", 0.5, 0.5, 0.36, 0.09], ["seg", 0.5, 0.5, 0.5, 0.28, 0.07], ["seg", 0.5, 0.5, 0.67, 0.58, 0.07]]
	d["fire"] = [["circle", 0.5, 0.64, 0.26], ["poly", [0.26, 0.6, 0.5, 0.05, 0.74, 0.6]], ["circle", 0.5, 0.7, 0.12, {"c": "light"}]]
	d["drop"] = [["circle", 0.5, 0.64, 0.26], ["poly", [0.26, 0.6, 0.5, 0.1, 0.74, 0.6]]]
	d["arrow_up"] = [["poly", [0.5, 0.1, 0.88, 0.55, 0.62, 0.55, 0.62, 0.9, 0.38, 0.9, 0.38, 0.55, 0.12, 0.55]]]
	d["chevron"] = [["seg", 0.3, 0.38, 0.5, 0.62, 0.12], ["seg", 0.5, 0.62, 0.7, 0.38, 0.12]]
	d["save"] = [["box", 0.5, 0.5, 0.38, 0.38, 0.06], ["box", 0.5, 0.28, 0.2, 0.12, 0.02, {"c": "dark"}], ["box", 0.5, 0.68, 0.24, 0.16, 0.02, {"c": "light"}]]
	d["menu"] = [["seg", 0.2, 0.28, 0.8, 0.28, 0.1], ["seg", 0.2, 0.5, 0.8, 0.5, 0.1], ["seg", 0.2, 0.72, 0.8, 0.72, 0.1]]
	d["tent"] = [["poly", [0.08, 0.85, 0.5, 0.15, 0.92, 0.85]], ["poly", [0.4, 0.85, 0.5, 0.55, 0.6, 0.85], {"c": "dark"}]]
	d["cannon"] = [["box", 0.48, 0.42, 0.34, 0.1, 0.08, -15.0], ["ring", 0.38, 0.68, 0.16, 0.07, {"c": "dark"}], ["circle", 0.38, 0.68, 0.04, {"c": "dark"}]]
	d["horse"] = [["poly", [0.2, 0.9, 0.3, 0.45, 0.45, 0.25, 0.55, 0.1, 0.62, 0.2, 0.85, 0.35, 0.8, 0.45, 0.6, 0.4, 0.6, 0.6, 0.75, 0.9]]]
	d["musket"] = [["seg", 0.15, 0.85, 0.82, 0.18, 0.08], ["seg", 0.15, 0.85, 0.32, 0.68, 0.16, {"c": "dark"}]]
	d["dove"] = [["circle", 0.4, 0.55, 0.22], ["poly", [0.3, 0.4, 0.75, 0.12, 0.62, 0.5]], ["circle", 0.68, 0.48, 0.1], ["poly", [0.75, 0.46, 0.92, 0.5, 0.75, 0.52]],
		["poly", [0.15, 0.6, 0.02, 0.48, 0.05, 0.72]]]
	_defs_cache = d
	return d

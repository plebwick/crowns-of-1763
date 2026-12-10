class_name CountryLabels
extends Node2D
## Draws country names over each contiguous block of a nation's territory.
## Text is rasterised at its on-screen size (redrawn on zoom) so it stays crisp.

const MIN_SCREEN_SIZE := 10.0
const MAX_SCREEN_SIZE := 160.0
const MIN_COMPONENT_PIXELS := 2500

var world: World
var _labels: Array = []  # of {text, pos, size}
var _zoom := 1.0
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	z_index = 5


func set_zoom(z: float) -> void:
	_zoom = z
	queue_redraw()


func rebuild() -> void:
	_labels.clear()
	if world == null:
		return
	var w := float(world.map_width)
	var visited := {}
	for c in world.countries:
		for start in c.provinces:
			if visited.has(start):
				continue
			# flood fill one contiguous block of this owner's provinces
			var stack: Array[int] = [start]
			visited[start] = true
			var origin := world.provinces[start].center
			var weight := 0.0
			var acc := Vector2.ZERO
			var minx := INF
			var maxx := -INF
			var members: Array[int] = []
			while not stack.is_empty():
				var pid: int = stack.pop_back()
				members.append(pid)
				var p := world.provinces[pid]
				var cpos := p.center
				if cpos.x - origin.x > w * 0.5:
					cpos.x -= w
				elif origin.x - cpos.x > w * 0.5:
					cpos.x += w
				acc += cpos * p.pixel_count
				weight += p.pixel_count
				minx = minf(minx, cpos.x - p.bbox.size.x * 0.5)
				maxx = maxf(maxx, cpos.x + p.bbox.size.x * 0.5)
				for n in p.neighbors:
					if not visited.has(n) and world.provinces[n].owner == c.index:
						visited[n] = true
						stack.append(n)
			if weight < MIN_COMPONENT_PIXELS:
				continue
			var text := c.name.to_upper()
			var base_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
			var size := minf(sqrt(weight) * 0.22, (maxx - minx) * 0.8 / maxf(base_w, 0.01))
			var pos := acc / weight
			# curved realms (e.g. Norway) can have a centroid outside their
			# territory; fall back to the member province nearest the centroid
			var at := world.owner_of(world.province_at(Vector2(posmod(int(pos.x), world.map_width), pos.y)))
			if at != c:
				var best := INF
				for pid in members:
					var d := _wrapped_dist(world.provinces[pid].center, pos, w)
					if d < best:
						best = d
						pos = world.provinces[pid].center
			_labels.append({"text": text, "pos": pos, "size": size})
	queue_redraw()


func _wrapped_dist(a: Vector2, b: Vector2, w: float) -> float:
	var dx := absf(a.x - b.x)
	dx = minf(dx, w - dx)
	return Vector2(dx, a.y - b.y).length()


func _draw() -> void:
	if world == null:
		return
	var w := float(world.map_width)
	var inv := Vector2.ONE / _zoom
	for l: Dictionary in _labels:
		var screen_size: float = l["size"] * _zoom
		if screen_size < MIN_SCREEN_SIZE or screen_size > MAX_SCREEN_SIZE:
			continue
		var fs := int(screen_size)
		var text: String = l["text"]
		var tw := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var alpha := clampf((screen_size - MIN_SCREEN_SIZE) / 6.0, 0.0, 1.0) * 0.85
		for off in [-w, 0.0, w]:
			draw_set_transform(l["pos"] + Vector2(off, 0), 0.0, inv)
			var at := Vector2(-tw * 0.5, fs * 0.35)
			draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				maxi(2, fs / 8), Color(0, 0, 0, alpha * 0.55))
			draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
				Color(1, 0.97, 0.9, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

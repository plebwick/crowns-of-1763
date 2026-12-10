class_name UnitLayer
extends Node2D
## Draws army and fleet counters, movement paths, battles and siege progress
## on top of the map, and finds the counter under the mouse.
## Counters keep a constant size on screen, so everything is scaled by 1/zoom.

const COUNTER := Vector2(60, 20)
const FONT_SIZE := 13

var world: World
var military: MilitarySystem
var selected: Array[int] = []
## Counter rectangles drawn last frame, in map coordinates: [Rect2, army id]
var _hit: Array = []
var _zoom := 1.0


func _ready() -> void:
	z_index = 5
	Events.armies_changed.connect(queue_redraw)
	Events.day_passed.connect(func(_d: GameDate) -> void: queue_redraw())
	Events.armies_selected.connect(func(ids: Array) -> void:
		selected.assign(ids)
		queue_redraw())


func set_zoom(z: float) -> void:
	_zoom = z
	queue_redraw()


func _process(_delta: float) -> void:
	# follow camera panning so wrapped copies appear where the camera is
	var cam := get_viewport().get_camera_2d()
	if cam and cam.zoom.x != _zoom:
		set_zoom(cam.zoom.x)


func _visible_offsets() -> Array[float]:
	var cam := get_viewport().get_camera_2d()
	var out: Array[float] = [0.0]
	if cam == null:
		return out
	var half := get_viewport_rect().size.x * 0.5 / cam.zoom.x
	var w := float(world.map_width)
	if cam.position.x - half < 0.0:
		out.append(-w)
	if cam.position.x + half > w:
		out.append(w)
	return out


func _draw() -> void:
	_hit.clear()
	if world == null or military == null:
		return
	var s := 1.0 / maxf(_zoom, 0.05)
	var font := ThemeDB.fallback_font
	var player := world.player
	var dip := Game.diplomacy()
	# group stacks by location so several stacks stack visually
	var by_loc := {}
	for a in military.armies:
		if not _shown(a, player, dip):
			continue
		if not by_loc.has(a.location):
			by_loc[a.location] = []
		by_loc[a.location].append(a)
	for off in _visible_offsets():
		var shift := Vector2(off, 0)
		# paths of selected stacks
		for id in selected:
			var a := military.get_army(id)
			if a and a.is_moving():
				_draw_path(a, shift, s)
		# siege bars
		for loc: int in by_loc:
			var b := military.besieger(loc)
			if b and world.is_land(loc):
				_draw_siege(world.provinces[loc], b, shift, s, font)
		for loc: int in by_loc:
			var list: Array = by_loc[loc]
			var base := world.provinces[loc].center + shift
			var in_battle := false
			for i in list.size():
				var a: Army = list[i]
				if a.battle_id != 0:
					in_battle = true
				var pos := base + Vector2(0, (i - (list.size() - 1) * 0.5) * (COUNTER.y + 3) * s)
				_draw_counter(a, pos, s, font)
			if in_battle:
				_draw_battle(base + Vector2(0, -(list.size() * 0.5 + 0.9) * (COUNTER.y + 3) * s), s)


## Declutter: everything up close; further out only your stacks, allies,
## enemies, battles and big armies.
func _shown(a: Army, player: int, dip: DiplomacySystem) -> bool:
	if a.owner == player or a.battle_id != 0 or _zoom >= 0.6:
		return true
	var related := dip != null and player >= 0 and (dip.at_war(player, a.owner) or dip.is_allied(player, a.owner))
	if _zoom >= 0.3:
		return related or a.strength() >= (20.0 if a.naval else 20000.0)
	return related and _zoom >= 0.18


func _draw_counter(a: Army, pos: Vector2, s: float, font: Font) -> void:
	var c := world.countries[a.owner].color
	var size := COUNTER * s
	var r := Rect2(pos - size * 0.5, size)
	_hit.append([r, a.id])
	var sel := selected.has(a.id)
	var bg := Color("#1c1915") if not a.naval else Color("#14202c")
	draw_rect(r.grow(2.0 * s), Color(UiTheme.ACCENT, 1.0) if sel else Color(0, 0, 0, 0.8))
	draw_rect(r, bg)
	# owner colour block on the left; fleets get a hull shape
	var flag := Rect2(r.position, Vector2(size.y, size.y))
	draw_rect(flag, c)
	if a.naval:
		var hull := PackedVector2Array([
			flag.position + Vector2(0.15, 0.55) * size.y, flag.position + Vector2(0.85, 0.55) * size.y,
			flag.position + Vector2(0.7, 0.8) * size.y, flag.position + Vector2(0.3, 0.8) * size.y])
		draw_colored_polygon(hull, Color(0, 0, 0, 0.75))
		draw_line(flag.position + Vector2(0.5, 0.2) * size.y, flag.position + Vector2(0.5, 0.55) * size.y,
			Color(0, 0, 0, 0.75), 1.5 * s)
	# morale bar along the bottom
	var mf := clampf(a.morale_fraction(), 0.0, 1.0)
	draw_rect(Rect2(r.position + Vector2(size.y, size.y - 3.0 * s), Vector2((size.x - size.y) * mf, 3.0 * s)),
		Color("#5fbf5a") if mf > 0.5 else Color("#d9a13a") if mf > 0.25 else Color("#d9483a"))
	var text := a.strength_label()
	draw_string(font, Vector2(r.position.x + size.y + 2.0 * s, r.position.y + size.y * 0.72),
		text, HORIZONTAL_ALIGNMENT_CENTER, size.x - size.y - 4.0 * s, int(FONT_SIZE * s),
		Color.WHITE if not a.retreating else Color(1, 1, 1, 0.5))
	if a.is_moving() and a.owner == world.player:
		# small arrow showing it is on the move
		var tip := r.position + Vector2(size.x + 5.0 * s, size.y * 0.5)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-5, -4) * s, tip + Vector2(-5, 4) * s]),
			UiTheme.ACCENT)


func _draw_path(a: Army, shift: Vector2, s: float) -> void:
	var pts := PackedVector2Array([_near(world.provinces[a.location].center + shift, world.provinces[a.location].center + shift)])
	var prev := pts[0]
	for pid in a.path:
		var p := _near(world.provinces[pid].center + shift, prev)
		pts.append(p)
		prev = p
	var col := Color("#f2d27a") if not a.retreating else Color("#d9483a")
	if pts.size() >= 2:
		# progress on the current leg
		var t := 1.0 - (a.move_left / maxf(a.move_total, 0.01))
		draw_polyline(pts, Color(0, 0, 0, 0.6), 5.0 * s, true)
		draw_polyline(pts, col, 2.5 * s, true)
		var head := pts[0].lerp(pts[1], clampf(t, 0.0, 1.0))
		draw_circle(head, 4.0 * s, col)
		var end := pts[pts.size() - 1]
		draw_circle(end, 6.0 * s, Color(0, 0, 0, 0.6))
		draw_circle(end, 4.0 * s, col)


## The copy of p (shifted by one map width) closest to ref, so paths across
## the date line don't stretch across the whole map.
func _near(p: Vector2, ref: Vector2) -> Vector2:
	var w := float(world.map_width)
	if p.x - ref.x > w * 0.5:
		p.x -= w
	elif ref.x - p.x > w * 0.5:
		p.x += w
	return p


func _draw_siege(p: Province, a: Army, shift: Vector2, s: float, font: Font) -> void:
	var need := military.siege_days_needed(p.id)
	var t := clampf(a.siege_progress / need, 0.0, 1.0)
	var w := 54.0 * s
	var h := 6.0 * s
	var pos := p.center + shift + Vector2(-w * 0.5, (COUNTER.y * 0.5 + 6.0) * s)
	draw_rect(Rect2(pos, Vector2(w, h)).grow(1.0 * s), Color(0, 0, 0, 0.8))
	draw_rect(Rect2(pos, Vector2(w * t, h)), Color("#e0b050"))
	var label := "Siege" if military.fort_level[p.id] > 0 else "Occupying"
	draw_string(font, pos + Vector2(0, h + 11.0 * s), label, HORIZONTAL_ALIGNMENT_CENTER, w,
		int(10 * s), Color(1, 1, 1, 0.85))


func _draw_battle(pos: Vector2, s: float) -> void:
	# two crossed blades
	var r := 9.0 * s
	draw_circle(pos, r + 2.0 * s, Color(0, 0, 0, 0.75))
	draw_circle(pos, r, Color("#a8322a"))
	var c := Color("#f4e6c0")
	draw_line(pos + Vector2(-r, -r) * 0.6, pos + Vector2(r, r) * 0.6, c, 2.0 * s)
	draw_line(pos + Vector2(r, -r) * 0.6, pos + Vector2(-r, r) * 0.6, c, 2.0 * s)


## Army id under a map position (0 if none).
func army_at(map_pos: Vector2) -> int:
	for i in range(_hit.size() - 1, -1, -1):
		var r: Rect2 = _hit[i][0]
		if r.grow(2.0 / maxf(_zoom, 0.05)).has_point(map_pos):
			return _hit[i][1]
	return 0


## All army ids inside a map rectangle (for box selection).
func armies_in(rect: Rect2) -> Array[int]:
	var out: Array[int] = []
	for h: Array in _hit:
		if rect.intersects(h[0]) and not out.has(h[1]):
			out.append(h[1])
	return out

class_name DiplomacySystem
extends GameSystem
## Relations, alliances, subjects, truces, wars and peace.
##
## Opinion of A towards B is computed from religion, culture, borders,
## alliances and wars plus a decaying modifier from diplomatic actions.
## War score is computed on demand from occupied development and battles.
## The AI declares the occasional war on weaker, disliked neighbours and
## makes peace when it is winning or exhausted.

const TRUCE_YEARS := 5
const MAX_AI_WARS := 8
const AI_WAR_CHANCE := 0.006
const AI_WAR_RANGE_PX := 1300.0
const IMPROVE_RELATIONS_COST := 25.0
const IMPROVE_RELATIONS_AMOUNT := 25.0
const OPINION_MOD_DECAY := 1.0   ## per month towards 0

var realm: RealmSystem
var military: MilitarySystem
var rng := RandomNumberGenerator.new()

var wars: Array[War] = []
var _next_war_id := 1
var alliances := {}               ## pair key -> true
var overlord := PackedInt32Array()
var subject_type: Array[String] = []
var truces := {}                  ## pair key -> day number when it ends
var opinion_mod := {}             ## directed key (a * n + b) -> float
## Peace offers to the player waiting for an answer:
## {war, from_side, provinces: Array[int], white: bool, gold: float}
var pending_offers: Array[Dictionary] = []
var _borders: Array[Dictionary] = []   ## per country: set of bordering country indices
var _war_of_pair := {}                 ## pair key -> War (cache)


func get_id() -> StringName:
	return &"diplomacy"


func setup(w: World) -> void:
	super.setup(w)
	rng.seed = 17630216
	var n := w.countries.size()
	overlord.resize(n)
	overlord.fill(-1)
	subject_type.resize(n)
	subject_type.fill("")
	wars.clear()
	alliances.clear()
	truces.clear()
	opinion_mod.clear()
	pending_offers.clear()
	_war_of_pair.clear()
	var data: Variant = DataLoader.read_json(w.scenario_path.get_base_dir().path_join("diplomacy.json"))
	if data is Dictionary:
		for pair: Array in data.get("alliances", []):
			var a := w.country_by_tag(pair[0])
			var b := w.country_by_tag(pair[1])
			if a and b and a.exists() and b.exists():
				alliances[_pair(a.index, b.index)] = true
		var subs: Dictionary = data.get("subjects", {})
		for tag: String in subs:
			var s := w.country_by_tag(tag)
			var o := w.country_by_tag(subs[tag]["overlord"])
			if s and o and s.exists() and o.exists():
				overlord[s.index] = o.index
				subject_type[s.index] = subs[tag].get("type", "Vassal")
		for op: Array in data.get("opinions", []):
			var a := w.country_by_tag(op[0])
			var b := w.country_by_tag(op[1])
			if a and b:
				opinion_mod[a.index * n + b.index] = float(op[2])
	_rebuild_borders()


func _pair(a: int, b: int) -> int:
	return mini(a, b) * 65536 + maxi(a, b)


func _day_number(d: GameDate) -> int:
	return d.year * 372 + (d.month - 1) * 31 + d.day


func _rebuild_borders() -> void:
	_borders.clear()
	for c in world.countries:
		_borders.append({})
	for pid in world.land_ids():
		var p := world.provinces[pid]
		if p.owner < 0:
			continue
		for n in p.neighbors:
			var o := world.provinces[n].owner
			if o >= 0 and o != p.owner and not world.provinces[n].is_sea:
				_borders[p.owner][o] = true


func _rebuild_war_cache() -> void:
	_war_of_pair.clear()
	for w in wars:
		for a in w.attackers:
			for d in w.defenders:
				_war_of_pair[_pair(a, d)] = w


# --- queries ---------------------------------------------------------------------

func borders(a: int, b: int) -> bool:
	return _borders[a].has(b)


func neighbours(a: int) -> Array:
	return _borders[a].keys()


func is_allied(a: int, b: int) -> bool:
	return alliances.has(_pair(a, b))


func allies(a: int) -> Array[int]:
	var out: Array[int] = []
	for c in world.countries:
		if c.index != a and c.exists() and is_allied(a, c.index):
			out.append(c.index)
	return out


func subjects(a: int) -> Array[int]:
	var out: Array[int] = []
	for i in overlord.size():
		if overlord[i] == a and world.countries[i].exists():
			out.append(i)
	return out


func at_war(a: int, b: int) -> bool:
	return _war_of_pair.has(_pair(a, b))


func war_between(a: int, b: int) -> War:
	return _war_of_pair.get(_pair(a, b))


func wars_of(a: int) -> Array[War]:
	var out: Array[War] = []
	for w in wars:
		if w.side_of(a) >= 0:
			out.append(w)
	return out


func is_at_war(a: int) -> bool:
	for w in wars:
		if w.side_of(a) >= 0:
			return true
	return false


func get_war(id: int) -> War:
	for w in wars:
		if w.id == id:
			return w
	return null


func has_truce(a: int, b: int) -> bool:
	var end: int = truces.get(_pair(a, b), 0)
	return end > _day_number(world.date)


func truce_end_year(a: int, b: int) -> int:
	return int(truces.get(_pair(a, b), 0) / 372)


## May armies of 'country' enter land owned by 'owner'?
func has_access(country: int, owner: int) -> bool:
	if owner < 0 or owner == country:
		return true
	if is_allied(country, owner) or at_war(country, owner):
		return true
	return overlord[owner] == country or overlord[country] == owner


func opinion(a: int, b: int) -> float:
	if a == b:
		return 0.0
	var ca := world.countries[a]
	var cb := world.countries[b]
	var o := 0.0
	var ra := world.religions[ca.religion]
	var rb := world.religions[cb.religion]
	if ca.religion == cb.religion:
		o += 20.0
	elif ra.group == rb.group:
		o += 5.0
	else:
		o -= 15.0
	if world.cultures[ca.culture].group == world.cultures[cb.culture].group:
		o += 10.0
	if borders(a, b):
		o -= 10.0
		if ca.major and cb.major:
			o -= 15.0
	if is_allied(a, b):
		o += 50.0
	if overlord[a] == b or overlord[b] == a:
		o += 30.0
	if at_war(a, b):
		o -= 100.0
	elif has_truce(a, b):
		o -= 20.0
	o += opinion_mod.get(a * world.countries.size() + b, 0.0)
	return clampf(o, -200.0, 200.0)


func opinion_breakdown(a: int, b: int) -> String:
	var lines := []
	var ca := world.countries[a]
	var cb := world.countries[b]
	if ca.religion == cb.religion:
		lines.append("Same religion: +20")
	elif world.religions[ca.religion].group == world.religions[cb.religion].group:
		lines.append("Same religious group: +5")
	else:
		lines.append("Different faith: -15")
	if world.cultures[ca.culture].group == world.cultures[cb.culture].group:
		lines.append("Kindred culture: +10")
	if borders(a, b):
		lines.append("Shared border: -10" + (" (rival great powers: -15)" if ca.major and cb.major else ""))
	if is_allied(a, b):
		lines.append("Allied: +50")
	if at_war(a, b):
		lines.append("At war: -100")
	elif has_truce(a, b):
		lines.append("Recent war: -20")
	var m: float = opinion_mod.get(a * world.countries.size() + b, 0.0)
	if absf(m) >= 1.0:
		lines.append("Relations and history: %+d" % roundi(m))
	return "\n".join(lines)


## Why 'a' may not declare war on 'b' ("" if it may).
func war_block_reason(a: int, b: int) -> String:
	if a == b or b < 0 or not world.countries[b].exists():
		return "Not a valid target."
	if overlord[a] >= 0:
		return "Subjects cannot declare war."
	if at_war(a, b):
		return "Already at war."
	if is_allied(a, b):
		return "You are allied. Break the alliance first."
	if overlord[b] == a:
		return "They are your subject."
	if has_truce(a, b):
		return "Truce until %d." % truce_end_year(a, b)
	return ""


func war_score(w: War) -> float:
	## Attacker's perspective, -100..100.
	var occ := [0.0, 0.0]   # development of side s's lands held by the other side
	var tot := [0.0, 0.0]
	for s in 2:
		for ci in w.members(s):
			var c := world.countries[ci]
			for pid in c.provinces:
				var p := world.provinces[pid]
				var weight := p.development * (2.0 if pid == c.capital else 1.0)
				tot[s] += weight
				if p.controller != p.owner and w.side_of(p.controller) == 1 - s:
					occ[s] += weight
	var score := 0.0
	if tot[1] > 0.0:
		score += occ[1] / tot[1] * 100.0
	if tot[0] > 0.0:
		score -= occ[0] / tot[0] * 100.0
	score += w.battle_score
	return clampf(score, -100.0, 100.0)


## War score from the point of view of one side (0 attackers, 1 defenders).
func war_score_for(w: War, side: int) -> float:
	var s := war_score(w)
	return s if side == 0 else -s


## War score a province costs in a peace deal.
func province_cost(w: War, pid: int) -> float:
	var p := world.provinces[pid]
	var side := w.side_of(p.owner)
	if side < 0:
		return 999.0
	# relative to the owner's own realm, so taking land from a small
	# member costs more than the same land from a giant
	var owner_dev := float(world.countries[p.owner].total_development(world))
	var side_dev := 0.0
	for ci in w.members(side):
		side_dev += world.countries[ci].total_development(world)
	var share := p.development / maxf(1.0, owner_dev) * 0.6 + p.development / maxf(1.0, side_dev) * 0.6
	if world.countries[p.owner].capital == pid:
		share *= 1.5
	return maxf(1.0, share * 100.0)


## Provinces side 'side' may demand: owned by the other side, held by this side.
func demandable(w: War, side: int) -> Array[int]:
	var out: Array[int] = []
	for ci in w.members(1 - side):
		for pid in world.countries[ci].provinces:
			if w.side_of(world.provinces[pid].controller) == side:
				out.append(pid)
	return out


func peace_cost(w: War, provinces: Array) -> float:
	var t := 0.0
	for pid: int in provinces:
		t += province_cost(w, pid)
	return t


## Would the leader of the side receiving an offer accept it?
func ai_accepts_peace(w: War, from_side: int, provinces: Array, white: bool) -> bool:
	var receiver := 1 - from_side
	var ws_receiver := war_score_for(w, receiver)
	var months := _months_since(w.start)
	if white:
		return ws_receiver <= 5.0 and (months >= 12 or ws_receiver < -10.0)
	var cost := peace_cost(w, provinces)
	if cost <= 0.0:
		return false
	var ws_sender := -ws_receiver
	# exhausted or beaten sides give a little more than strictly earned
	var tolerance := 0.0
	if realm:
		tolerance += realm.war_exhaustion[w.leader(receiver)] * 1.5
	return cost <= ws_sender + tolerance


func _months_since(iso: String) -> int:
	var d := GameDate.parse(iso)
	return (world.date.year - d.year) * 12 + world.date.month - d.month


# --- actions ---------------------------------------------------------------------

func can_improve_relations(a: int, b: int) -> bool:
	return realm.can_spend(a, RealmSystem.DIP, IMPROVE_RELATIONS_COST) and a != b


func improve_relations(a: int, b: int) -> bool:
	if not can_improve_relations(a, b):
		return false
	realm.spend(a, RealmSystem.DIP, IMPROVE_RELATIONS_COST)
	var mult := 1.0 + (realm.mods.country(a, &"improve_relations") if realm.mods else 0.0)
	add_opinion(b, a, IMPROVE_RELATIONS_AMOUNT * maxf(0.1, mult))
	return true


## Changes what 'a' thinks of 'b' (decays over time).
func add_opinion(a: int, b: int, delta: float) -> void:
	var k := a * world.countries.size() + b
	opinion_mod[k] = clampf(opinion_mod.get(k, 0.0) + delta, -200.0, 100.0)


func overlord_of(a: int) -> int:
	return overlord[a]


## "" if b would accept an alliance with a, otherwise the reason.
func alliance_refusal(a: int, b: int) -> String:
	if a == b or is_allied(a, b):
		return "Already allied."
	if at_war(a, b):
		return "You are at war."
	if overlord[b] >= 0 or overlord[a] >= 0:
		return "Subjects follow their overlord."
	var op := opinion(b, a)
	if op < 50.0:
		return "%s's opinion of you is %d (needs 50)." % [world.countries[b].name, roundi(op)]
	return ""


func offer_alliance(a: int, b: int) -> bool:
	if b == world.player:
		# the player always accepts alliances offered by themselves via UI only
		return false
	if alliance_refusal(a, b) != "":
		return false
	alliances[_pair(a, b)] = true
	world.message.emit(a, "%s and %s are now allies." % [world.countries[a].name, world.countries[b].name], &"diplomacy")
	world.war_changed.emit()
	return true


func break_alliance(a: int, b: int) -> void:
	if alliances.erase(_pair(a, b)):
		opinion_mod[b * world.countries.size() + a] = opinion_mod.get(b * world.countries.size() + a, 0.0) - 40.0
		world.message.emit(a, "%s breaks its alliance with %s." % [world.countries[a].name, world.countries[b].name], &"diplomacy")
		world.war_changed.emit()


func declare_war(a: int, b: int, goal := "Conquest") -> War:
	if war_block_reason(a, b) != "":
		return null
	# A subject's overlord leads its defence.
	var target := b
	if overlord[b] >= 0:
		target = overlord[b]
	var w := War.new()
	w.id = _next_war_id
	_next_war_id += 1
	w.goal = goal
	w.start = world.date.to_iso()
	w.attackers.append(a)
	w.defenders.append(target)
	if target != b:
		w.defenders.append(b)
	var ca := world.countries[a]
	var cb := world.countries[b]
	w.name = "%s-%s War" % [ca.adjective, cb.adjective]
	# subjects follow
	for s in subjects(a):
		_join(w, s, 0)
	for s in subjects(target):
		_join(w, s, 1)
	# allies of the defenders answer the call first, then the attacker's
	for ally in allies(target):
		if opinion(ally, target) >= -10.0 and not is_allied(ally, a):
			_join(w, ally, 1)
			for s in subjects(ally):
				_join(w, s, 1)
	for ally in allies(a):
		if w.side_of(ally) < 0 and (opinion(ally, a) >= 25.0 or ally == world.player) \
				and not is_allied(ally, target):
			_join(w, ally, 0)
			for s in subjects(ally):
				_join(w, s, 0)
	wars.append(w)
	_rebuild_war_cache()
	if realm and opinion(target, a) > -50.0:
		realm.add_stability(a, int(realm.cfg["stability"]["on_declare_war_without_claim"]))
	var names := []
	for ci in w.defenders:
		names.append(world.countries[ci].name)
	world.message.emit(a, "%s declares war on %s! (%s)" % [ca.name, ", ".join(names), w.name], &"war")
	world.war_changed.emit()
	return w


func _join(w: War, country: int, side: int) -> void:
	if w.side_of(country) >= 0:
		return
	# never fight your own ally on the other side
	for e in w.members(1 - side):
		if is_allied(country, e):
			return
	if side == 0:
		w.attackers.append(country)
	else:
		w.defenders.append(country)


## Ends a war. The winning side gets the listed provinces (each goes to the
## winning country occupying it, or the winning leader).
func make_peace(w: War, winner_side: int, provinces: Array, white := false) -> void:
	var loser_side := 1 - winner_side
	var taken := []
	if not white:
		for pid: int in provinces:
			var p := world.provinces[pid]
			if w.side_of(p.owner) != loser_side:
				continue
			var to := p.controller if w.side_of(p.controller) == winner_side else w.leader(winner_side)
			world.set_owner(pid, to)
			taken.append(p.name)
	# restore occupations
	for ci in w.participants():
		for pid in world.countries[ci].provinces:
			var p := world.provinces[pid]
			if p.controller != p.owner:
				p.controller = p.owner
				world.province_changed.emit(pid)
	# truces
	var day := _day_number(world.date) + TRUCE_YEARS * 372
	for a in w.attackers:
		for d in w.defenders:
			truces[_pair(a, d)] = day
	wars.erase(w)
	_rebuild_war_cache()
	if realm and not white:
		var rp: Dictionary = realm.cfg["prestige"]
		for ci in w.members(winner_side):
			realm.add_prestige(ci, float(rp["war_won"]) * (1.0 if ci == w.leader(winner_side) else 0.4))
		for ci in w.members(loser_side):
			realm.add_prestige(ci, float(rp["war_lost"]) * (1.0 if ci == w.leader(loser_side) else 0.4))
			if ci == w.leader(loser_side):
				realm.add_stability(ci, int(realm.cfg["stability"]["on_lost_war"]))
	var text: String
	if white:
		text = "The %s ends in a white peace." % w.name
	elif taken.is_empty():
		text = "The %s ends. %s wins." % [w.name, world.countries[w.leader(winner_side)].name]
	else:
		text = "The %s ends. %s wins and takes %s." % [w.name, world.countries[w.leader(winner_side)].name,
			", ".join(taken.slice(0, 6)) + (" and %d more" % (taken.size() - 6) if taken.size() > 6 else "")]
	pending_offers = pending_offers.filter(func(o: Dictionary) -> bool: return o["war"] != w.id)
	if military:
		military.on_peace(w)
	_rebuild_borders()
	world.message.emit(w.leader(winner_side), text, &"peace")
	world.war_changed.emit()


## The player (or anyone) proposes peace. Returns true if it was accepted.
func propose_peace(w: War, from_side: int, provinces: Array, white := false) -> bool:
	var receiver := w.leader(1 - from_side)
	if receiver == world.player:
		pending_offers.append({"war": w.id, "from_side": from_side, "provinces": provinces, "white": white})
		world.message.emit(receiver, "%s offers peace in the %s." % [world.countries[w.leader(from_side)].name, w.name], &"peace_offer")
		world.war_changed.emit()
		return false
	var full := war_score_for(w, from_side) >= 99.0
	if full or ai_accepts_peace(w, from_side, provinces, white):
		if white:
			make_peace(w, from_side, [], true)
		elif provinces.is_empty():
			make_peace(w, 1 - from_side, demandable(w, 1 - from_side).slice(0, 0), false)
		else:
			make_peace(w, from_side, provinces)
		return true
	return false


## Offer to give the other side what they hold (or all listed provinces).
func concede(w: War, side: int, provinces: Array) -> bool:
	# conceding = the other side wins with these provinces; always accepted by AI
	var winner := 1 - side
	if w.leader(winner) == world.player:
		pending_offers.append({"war": w.id, "from_side": side, "provinces": provinces, "white": false, "concede": true})
		world.message.emit(w.leader(winner), "%s offers to concede the %s." % [world.countries[w.leader(side)].name, w.name], &"peace_offer")
		world.war_changed.emit()
		return false
	make_peace(w, winner, provinces)
	return true


func answer_offer(offer: Dictionary, accept: bool) -> void:
	pending_offers.erase(offer)
	var w := get_war(int(offer["war"]))
	if w == null:
		return
	if accept:
		if offer.get("white", false):
			make_peace(w, int(offer["from_side"]), [], true)
		elif offer.get("concede", false):
			make_peace(w, 1 - int(offer["from_side"]), offer["provinces"])
		else:
			make_peace(w, int(offer["from_side"]), offer["provinces"])
	else:
		world.message.emit(world.player, "You refuse the peace offer.", &"peace")
		world.war_changed.emit()


# --- ticks -----------------------------------------------------------------------

func on_month(_date: GameDate) -> void:
	_rebuild_borders()
	for k: int in opinion_mod.keys():
		var v: float = opinion_mod[k]
		if absf(v) <= OPINION_MOD_DECAY:
			opinion_mod.erase(k)
		else:
			opinion_mod[k] = v - signf(v) * OPINION_MOD_DECAY
	# leaders that no longer exist lose their wars
	for w: War in wars.duplicate():
		for s in 2:
			if not world.countries[w.leader(s)].exists():
				make_peace(w, 1 - s, [], true)
				break
	if realm:
		for c in world.countries:
			if c.exists():
				realm.on_war_exhaustion_decay(c.index, is_at_war(c.index))
	for w: War in wars.duplicate():
		_ai_peace(w)
	_ai_declare_wars()


func _ai_peace(w: War) -> void:
	if not wars.has(w):
		return
	var months := _months_since(w.start)
	for side in 2:
		var leader := w.leader(side)
		if leader == world.player:
			continue
		var ws := war_score_for(w, side)
		var other := w.leader(1 - side)
		# Winning: demand what we hold, as much as the score allows.
		if ws >= 25.0 or (ws >= 10.0 and months >= 24):
			var cands := demandable(w, side)
			cands.sort_custom(func(x: int, y: int) -> bool:
				return world.provinces[x].development > world.provinces[y].development)
			var take := []
			var budget := ws
			for pid in cands:
				var cost := province_cost(w, pid)
				if cost <= budget:
					take.append(pid)
					budget -= cost
			if not take.is_empty():
				if other == world.player:
					if months % 6 == 0 and not _has_offer(w, side):
						propose_peace(w, side, take)
				elif propose_peace(w, side, take):
					return
		# Losing badly or a long stalemate: white peace or concede.
		if other != world.player:
			if ws <= -60.0:
				var give := demandable(w, 1 - side)
				if concede(w, side, give.slice(0, 8)):
					return
			elif months >= 60 and absf(ws) < 15.0:
				make_peace(w, side, [], true)
				return
		elif months >= 36 and ws <= 0.0 and months % 12 == 0 and not _has_offer(w, side):
			propose_peace(w, side, [], true)


func _has_offer(w: War, side: int) -> bool:
	for o in pending_offers:
		if o["war"] == w.id and o["from_side"] == side:
			return true
	return false


func _ai_declare_wars() -> void:
	if military == null:
		return
	var ai_wars := 0
	for w in wars:
		if w.attackers[0] != world.player:
			ai_wars += 1
	if ai_wars >= MAX_AI_WARS:
		return
	for c in world.countries:
		var a := c.index
		if a == world.player or not c.exists() or overlord[a] >= 0 or is_at_war(a):
			continue
		if rng.randf() > AI_WAR_CHANCE:
			continue
		if realm and (realm.stability[a] < 0 or realm.war_exhaustion[a] > 4.0):
			continue
		var mine := _coalition_strength(a)
		var best := -1
		var best_score := 0.0
		for b: int in neighbours(a):
			if war_block_reason(a, b) != "":
				continue
			# armies cannot cross oceans on their own yet: only fight near home
			var cb := world.countries[b].capital
			if c.capital == 0 or cb == 0 or \
					world.map_distance(world.provinces[c.capital].center, world.provinces[cb].center) > AI_WAR_RANGE_PX:
				continue
			var op := opinion(a, b)
			if op > 0.0:
				continue
			var theirs := _coalition_strength(overlord[b] if overlord[b] >= 0 else b)
			if theirs <= 0.0 or mine < theirs * 1.6:
				continue
			var score := mine / theirs - op / 50.0
			if score > best_score:
				best_score = score
				best = b
		if best >= 0:
			declare_war(a, best)
			return  # at most one new war a month


func _coalition_strength(c: int) -> float:
	var s := military.land_power(c)
	for ally in allies(c):
		s += military.land_power(ally) * 0.5
	for sub in subjects(c):
		s += military.land_power(sub) * 0.8
	return s


func save_state() -> Dictionary:
	var ws := []
	for w in wars:
		ws.append(w.to_dict())
	var al := []
	for k: int in alliances:
		al.append([world.countries[k / 65536].tag, world.countries[k % 65536].tag])
	var subs := {}
	for i in overlord.size():
		if overlord[i] >= 0:
			subs[world.countries[i].tag] = [world.countries[overlord[i]].tag, subject_type[i]]
	var tr := []
	for k: int in truces:
		tr.append([world.countries[k / 65536].tag, world.countries[k % 65536].tag, truces[k]])
	var n := world.countries.size()
	var om := []
	for k: int in opinion_mod:
		om.append([world.countries[k / n].tag, world.countries[k % n].tag, opinion_mod[k]])
	var offers := []
	for o in pending_offers:
		offers.append(o)
	return {"wars": ws, "next_war": _next_war_id, "alliances": al, "subjects": subs, "truces": tr,
		"opinions": om, "offers": offers}


func load_state(data: Dictionary) -> void:
	var idx := func(tag: String) -> int: return world.tag_to_index.get(tag, -1)
	wars.clear()
	for d: Dictionary in data.get("wars", []):
		wars.append(War.from_dict(d))
	_next_war_id = int(data.get("next_war", 1))
	alliances.clear()
	for p: Array in data.get("alliances", []):
		alliances[_pair(idx.call(p[0]), idx.call(p[1]))] = true
	overlord.fill(-1)
	var subs: Dictionary = data.get("subjects", {})
	for tag: String in subs:
		overlord[idx.call(tag)] = idx.call(subs[tag][0])
		subject_type[idx.call(tag)] = subs[tag][1]
	truces.clear()
	for t: Array in data.get("truces", []):
		truces[_pair(idx.call(t[0]), idx.call(t[1]))] = int(t[2])
	opinion_mod.clear()
	var n := world.countries.size()
	for o: Array in data.get("opinions", []):
		opinion_mod[int(idx.call(o[0])) * n + int(idx.call(o[1]))] = float(o[2])
	pending_offers.clear()
	for o: Dictionary in data.get("offers", []):
		o["war"] = int(o["war"])
		o["from_side"] = int(o["from_side"])
		var provs := []
		for p in o["provinces"]:
			provs.append(int(p))
		o["provinces"] = provs
		pending_offers.append(o)
	_rebuild_war_cache()
	_rebuild_borders()

class_name MapModes
extends RefCounted
## Map modes turn world state into one colour per province.
## To add a mode: add a StringName to ALL, a label to LABELS and a branch in
## color_for(). The renderer only needs the resulting colours.

const POLITICAL := &"political"
const TERRAIN := &"terrain"
const DEVELOPMENT := &"development"
const CULTURE := &"culture"
const RELIGION := &"religion"
const PROVINCES := &"provinces"
const DIPLOMATIC := &"diplomatic"

const ALL: Array[StringName] = [POLITICAL, DIPLOMATIC, TERRAIN, DEVELOPMENT, CULTURE, RELIGION, PROVINCES]
const LABELS := {
	POLITICAL: "Political",
	TERRAIN: "Terrain",
	DEVELOPMENT: "Development",
	CULTURE: "Culture",
	RELIGION: "Religion",
	PROVINCES: "Provinces",
	DIPLOMATIC: "Diplomatic",
}
## Modes whose colours depend on wars, alliances or the player.
const DIPLOMATIC_MODES: Array[StringName] = [DIPLOMATIC]

const DIPLO_SELF := Color("#3f9a4a")
const DIPLO_SUBJECT := Color("#8fcf6a")
const DIPLO_ALLY := Color("#3f7fc8")
const DIPLO_ENEMY := Color("#c8402f")
const DIPLO_TRUCE := Color("#9a8fa8")
const DIPLO_OTHER := Color("#a39a86")
## Modes that read province state that changes during play (refresh monthly).
const DYNAMIC: Array[StringName] = [DEVELOPMENT, CULTURE, RELIGION]

const UNCLAIMED := Color("#b9ad92")
const DEV_RAMP: Array[Color] = [Color("#5a1f1f"), Color("#b5482f"), Color("#e0a53c"),
	Color("#e8e07a"), Color("#7fbf5a"), Color("#2f8a4a")]
const DEV_RAMP_MAX := 30.0


static func color_for(mode: StringName, world: World, p: Province) -> Color:
	if p.is_sea:
		return Color(0, 0, 0, 0)  # alpha 0: plain water
	match mode:
		POLITICAL:
			if p.owner == Province.NO_OWNER:
				return UNCLAIMED
			var c := world.countries[p.owner].color
			# tiny per-province variation so provinces read inside large realms
			var v := (hash(p.id) % 1000) / 1000.0
			return c.lightened(0.04 * v) if v > 0.5 else c.darkened(0.04 * v)
		TERRAIN:
			return world.terrains[p.terrain].color
		DEVELOPMENT:
			return development_color(p.development)
		CULTURE:
			return world.cultures[p.culture].color
		RELIGION:
			return world.religions[p.religion].color
		DIPLOMATIC:
			return diplomatic_color(world, p.owner)
		PROVINCES:
			var h := hash(p.key)
			return Color.from_hsv((h % 360) / 360.0, 0.35 + (h >> 9) % 30 / 100.0,
				0.65 + (h >> 17) % 30 / 100.0)
	return Color.MAGENTA


static func development_color(dev: int) -> Color:
	var t := clampf(sqrt(float(dev - 1) / (DEV_RAMP_MAX - 1.0)), 0.0, 1.0) * (DEV_RAMP.size() - 1)
	var i := mini(int(t), DEV_RAMP.size() - 2)
	return DEV_RAMP[i].lerp(DEV_RAMP[i + 1], t - i)


## Colour of a country relative to the player (or the highlighted country).
static func diplomatic_color(world: World, owner: int) -> Color:
	if owner == Province.NO_OWNER:
		return UNCLAIMED
	var me := world.player
	var dip := Game.diplomacy() if Engine.get_main_loop() else null
	if me < 0 or dip == null:
		return world.countries[owner].color
	if owner == me:
		return DIPLO_SELF
	if dip.at_war(me, owner):
		return DIPLO_ENEMY
	if dip.overlord[owner] == me:
		return DIPLO_SUBJECT
	if dip.is_allied(me, owner) or dip.overlord[me] == owner:
		return DIPLO_ALLY
	if dip.has_truce(me, owner):
		return DIPLO_TRUCE
	return DIPLO_OTHER

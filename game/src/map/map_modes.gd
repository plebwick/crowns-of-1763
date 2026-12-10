class_name MapModes
extends RefCounted
## Map modes turn world state into one colour per province.
## To add a mode: add a StringName to ALL, a label to LABELS and a branch in
## color_for(). The renderer only needs the resulting colours.

const POLITICAL := &"political"
const PROVINCES := &"provinces"
const COASTAL := &"coastal"

const ALL: Array[StringName] = [POLITICAL, PROVINCES, COASTAL]
const LABELS := {
	POLITICAL: "Political",
	PROVINCES: "Provinces",
	COASTAL: "Coastal",
}

const UNCLAIMED := Color("#b9ad92")


static func color_for(mode: StringName, world: World, p: Province) -> Color:
	match mode:
		POLITICAL:
			if p.owner == Province.NO_OWNER:
				return UNCLAIMED
			var c := world.countries[p.owner].color
			# tiny per-province variation so provinces read inside large realms
			var v := (hash(p.id) % 1000) / 1000.0
			return c.lightened(0.04 * v) if v > 0.5 else c.darkened(0.04 * v)
		PROVINCES:
			var h := hash(p.key)
			return Color.from_hsv((h % 360) / 360.0, 0.35 + (h >> 9) % 30 / 100.0,
				0.65 + (h >> 17) % 30 / 100.0)
		COASTAL:
			return Color("#6fa0c0") if p.coastal else Color("#c8b98a")
	return Color.MAGENTA

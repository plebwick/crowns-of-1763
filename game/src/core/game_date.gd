class_name GameDate
extends RefCounted
## A calendar date in the proleptic Gregorian calendar.
## Dates are values: copy() before mutating one that is shared.

const MONTH_NAMES := ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]
const MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]

## Flags returned by advance_day() describing which boundaries were crossed.
const NEW_MONTH := 1
const NEW_YEAR := 2

var year: int
var month: int  # 1..12
var day: int    # 1..31


func _init(y: int = 1763, m: int = 1, d: int = 1) -> void:
	year = y
	month = m
	day = d


static func parse(text: String) -> GameDate:
	var parts := text.split("-")
	assert(parts.size() == 3, "Dates use YYYY-MM-DD")
	return GameDate.new(int(parts[0]), int(parts[1]), int(parts[2]))


static func is_leap_year(y: int) -> bool:
	return (y % 4 == 0 and y % 100 != 0) or y % 400 == 0


static func days_in_month(y: int, m: int) -> int:
	if m == 2 and is_leap_year(y):
		return 29
	return MONTH_DAYS[m - 1]


func copy() -> GameDate:
	return GameDate.new(year, month, day)


## Moves forward one day. Returns a bitmask of NEW_MONTH / NEW_YEAR.
func advance_day() -> int:
	var flags := 0
	day += 1
	if day > days_in_month(year, month):
		day = 1
		month += 1
		flags |= NEW_MONTH
		if month > 12:
			month = 1
			year += 1
			flags |= NEW_YEAR
	return flags


## Sortable integer, e.g. 17630216.
func ordinal() -> int:
	return year * 10000 + month * 100 + day


func is_before(other: GameDate) -> bool:
	return ordinal() < other.ordinal()


func to_iso() -> String:
	return "%04d-%02d-%02d" % [year, month, day]


func to_display() -> String:
	return "%d %s %d" % [day, MONTH_NAMES[month - 1], year]


func _to_string() -> String:
	return to_iso()

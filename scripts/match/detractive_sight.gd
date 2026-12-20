class_name DetractiveSight
extends RefCounted
## Detractive's Path B, in planning (only while a Detractive on that path is placed on your
## board, not the bench):
##   B:  the opponent's last-combat army (the faint units under the fog) gets a dashed
##       magenta outline (and fades) on every unit they've since moved off that hex (benched
##       counts). Positions stay old.
##   B1: those faint units show the upgrades the opponent has now.
##   B2: a tag over the fog names the Ascension they took in the Encounter just before this combat.
## What "now" is: whatever is known of the opponent's current army (the computer's plan once
## it's made; online, their army once they've readied).

const DETRACTIVE := "res://data/units/admonistration/tier 3/detractive/detractive.tres"
const MARK_COLOR := Color(0.95, 0.2, 0.85)


## {} without a placed Detractive B; else {"b1": bool, "b2": bool}.
static func of(army: Array[ArmyUnit]) -> Dictionary:
	var found := {}
	for unit in army:
		if not unit.placed or unit.data == null or unit.data.resource_path != DETRACTIVE:
			continue
		if unit.path.is_empty() or unit.path[0] != 1:
			continue
		if found.is_empty():
			found = {"b1": false, "b2": false}
		if unit.path.size() > 1:
			found["b1"] = found["b1"] or unit.path[1] == 0
			found["b2"] = found["b2"] or unit.path[1] == 1
	return found


## `last` (their last fielded army) with each unit's upgrades as `now` has them (B1).
static func with_current_upgrades(last: Array[ArmyUnit], now: Array[ArmyUnit]) -> Array[ArmyUnit]:
	var by_uid := _by_uid(now)
	var out := ArmyUnit.copy_army(last)
	for unit in out:
		var current: ArmyUnit = by_uid.get(unit.uid)
		if current != null:
			unit.path = current.path.duplicate()
			unit.buffs = current.buffs
	return out


## Whether `entry` (from their last fielded army) is no longer on the same hex in `now`.
## Unknown (`now` empty) or sold: false.
static func moved(entry: ArmyUnit, now: Array[ArmyUnit]) -> bool:
	var current: ArmyUnit = _by_uid(now).get(entry.uid)
	if current == null:
		return false
	return not current.placed or current.cell != entry.cell


## The names of Ascensions in `now` that weren't in `before` (B2).
static func new_ascensions(before: Array[Ascension], now: Array[Ascension]) -> PackedStringArray:
	var known := before.map(func(a): return a.get_key())
	var names := PackedStringArray()
	for ascension in now:
		if not known.has(ascension.get_key()):
			names.append(ascension.get_display_name())
	return names


## Marks a faint enemy unit as moved: fainter, with a dashed magenta outline.
static func mark_moved(unit: BattleUnit) -> void:
	VfxMarkers.dashed_outline(unit, MARK_COLOR)


static func _by_uid(army: Array[ArmyUnit]) -> Dictionary:
	var out := {}
	for unit in army:
		out[unit.uid] = unit
	return out


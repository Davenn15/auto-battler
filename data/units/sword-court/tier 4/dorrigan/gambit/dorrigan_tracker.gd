class_name DorriganTracker
extends Status
## What Dorrigan's Gambits remember this combat: the enemy her pureblade is lodged in, how
## many lodged enemies have died (A1's extra blades), and the ally her soul orb circles (B).

var lodged: BattleUnit = null
var lodged_deaths := 0
var orbed: BattleUnit = null
## Her pureblade while it hurtles from a dead lodged enemy to the next (a SoulBlade), else null.
var jumping = null


## Lasts all combat, so it mustn't block Charge like other Gambit-made statuses.
func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


## `unit`'s tracker, made the first time it's needed.
static func of(unit: BattleUnit) -> DorriganTracker:
	for status in unit.statuses:
		if status is DorriganTracker:
			return status
	var tracker := DorriganTracker.new()
	unit.add_status(tracker)
	return tracker


## The tracker if `unit` has one (null otherwise), without making one.
static func find(unit) -> DorriganTracker:
	if not is_instance_valid(unit):
		return null
	for status in unit.statuses:
		if status is DorriganTracker:
			return status
	return null

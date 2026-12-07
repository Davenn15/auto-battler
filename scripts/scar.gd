class_name Scar
extends Status
## The Scar keyword (Stats.Stat.SCAR, always with a percentage): every Stats.SCAR_INTERVAL
## seconds, a unit with X% Scar heals for X% of the damage it took during that time. Each
## hit counts at the Scar the unit had when it took it. Sources add together (Quickscar,
## M-Path's passive, Quickscar's Health Empower).
##
## Every unit carries one of these from the start of combat; it does nothing without Scar.

const COLOR := Color(0.95, 0.5, 0.55)   # a healing-scar pink

var _seen := 0.0      # the unit's damage_taken already accounted for
var _stored := 0.0    # healing gathered so far this interval
var _timer := 0.0     # seconds into the current interval


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func tick(unit: BattleUnit, delta: float) -> void:
	var lost := unit.damage_taken - _seen
	if lost > 0.0:
		_seen = unit.damage_taken
		var share := unit.get_stat(Stats.Stat.SCAR) / 100.0
		if share > 0.0:
			_stored += lost * share
	if not unit.active:
		return
	_timer += delta
	if _timer < Stats.SCAR_INTERVAL:
		return
	_timer -= Stats.SCAR_INTERVAL
	if _stored <= 0.0:
		return
	var amount := _stored
	_stored = 0.0
	var before := unit.health
	unit.heal(amount, unit.get_instance_id(), true, false, self)
	if unit.health > before:
		KeepsakeVfx.heal_flash(unit)


## Health still waiting to come back, shown on the health bar.
func get_pending_healing(_unit: BattleUnit) -> float:
	return _stored

class_name ReaveStatus
extends Status
## The Reave keyword: the unit receives less healing and shielding for a while. Every unit
## Reaved carries one of these, holding each source's Reave by key (Opportunist's Wrack
## Empowerment, Blizzard's aura, Shred's Rend, Mother-Chip's Monocratic).
##
## Reaves from different sources add together; past SOFT_CAP the rest only cuts into what's
## left, on a smooth curve toward 100% (see total). Reapplying the same key replaces its
## amount and keeps the longer time left. Timed like any debuff: Immovability shortens it,
## and 100 Immovability blocks it.

## Up to this total, Reaves simply add.
const SOFT_CAP := 0.5
## How slowly Reave past SOFT_CAP approaches 100%: bigger is flatter (steeper diminishing).
const FALLOFF := 1.5
## Auras (Blizzard, Rend) and Monocratic keep refreshing their Reave; this is how long it
## lingers once they stop.
const LINGER := 1.0

## key -> [cut, seconds left]
var _reaves := {}


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


## Reaves `target` by `cut` (0.3 = 30%) for `duration` seconds under `key` (one per source).
static func apply(target: BattleUnit, key: String, cut: float, duration: float) -> void:
	if not is_instance_valid(target) or not target.alive or cut <= 0.0:
		return
	var time := duration * target.debuff_multiplier()
	if time <= 0.0:
		return
	var reave: ReaveStatus = null
	for status in target.statuses:
		if status is ReaveStatus:
			reave = status
			break
	if reave == null:
		reave = ReaveStatus.new()
		target.add_status(reave)
	var old: Array = reave._reaves.get(key, [0.0, 0.0])
	reave._reaves[key] = [cut, maxf(old[1], time)]


## The unit's total Reave now (0.45 = 45% less healing and shielding).
func total() -> float:
	var sum := 0.0
	for key in _reaves:
		sum += _reaves[key][0]
	return combine(sum)


## Added-up Reave -> the share actually cut: the same up to SOFT_CAP, then a smooth curve
## toward 100% that never reaches it (60% added -> 53%, 90% -> 62%, 130% -> 71%).
static func combine(sum: float) -> float:
	if sum <= SOFT_CAP:
		return maxf(sum, 0.0)
	var room := 1.0 - SOFT_CAP
	return SOFT_CAP + room * (1.0 - exp(-(sum - SOFT_CAP) / FALLOFF))


## The Reave on `unit` now (0 if none).
static func on(unit: BattleUnit) -> float:
	for status in unit.statuses:
		if status is ReaveStatus:
			return status.total()
	return 0.0


func tick(unit: BattleUnit, delta: float) -> void:
	for key in _reaves.keys():
		_reaves[key][1] -= delta
		if _reaves[key][1] <= 0.0:
			_reaves.erase(key)
	if _reaves.is_empty():
		unit.remove_status(self)


func modify_healing_received(_unit: BattleUnit, amount: float) -> float:
	return amount * (1.0 - total())


func modify_shield_received(_unit: BattleUnit, amount: float) -> float:
	return amount * (1.0 - total())

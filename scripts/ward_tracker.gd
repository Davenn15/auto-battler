class_name WardTracker
extends Status
## Bolster and Break: every in-combat change to a unit's Wards, from any source. Each unit
## carries one of these from the start of combat. Every tick it measures what each of the
## unit's statuses adds to (or takes from) each Ward, flat and percent, and reports changes:
## a status adding more is a Bolster (wards_bolstered), a status taking more is a Break
## (wards_broken). A Bolster wearing off isn't a Break, nor a Break wearing off a Bolster.
##
## Stats from outside combat (Keepsake and Ascension stats, Shard boosts) aren't tracked:
## see Status.is_combat_stat_change. Saps are a Break on the victim and a Bolster on the
## thief through their SappedStatus ledgers.

const WARDS := [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]
## Changes smaller than this aren't reported (rounding, slowly growing Determination).
const MIN_CHANGE := 0.05

## Per tracked status (instance id): [what it adds to each Ward now, in WARDS order].
var contributions := {}
## Per tracked status (instance id): the status itself, so a listener can tell who did it.
var _sources := {}


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func is_combat_stat_change() -> bool:
	return false


## The tracker on `unit`, or null.
static func on(unit: BattleUnit) -> WardTracker:
	for status in unit.statuses:
		if status is WardTracker:
			return status
	return null


## What `status` adds to each Ward of `unit` now (negative: takes), flat plus percent.
static func contribution(unit: BattleUnit, status: Status) -> Array:
	var out := []
	for ward in WARDS:
		var flat := status.modify_stat(unit, ward, 0.0)
		var share := status.ward_percent(unit, ward)
		out.append(flat + (unit.ward_before_percent(ward) * share if share != 0.0 else 0.0))
	return out


func tick(unit: BattleUnit, _delta: float) -> void:
	if not unit.alive:
		return
	var seen := {}
	for status: Status in unit.statuses.duplicate():
		if status == self or not status.counts_as_bolster():
			continue
		if not (Status.overrides(status, &"modify_stat") or Status.overrides(status, &"ward_percent")):
			continue
		var id := status.get_instance_id()
		seen[id] = true
		var now := contribution(unit, status)
		var old: Array = contributions.get(id, [0.0, 0.0, 0.0])
		contributions[id] = now
		_sources[id] = status
		for i in WARDS.size():
			var up := maxf(now[i], 0.0) - maxf(old[i], 0.0)
			if up >= MIN_CHANGE:
				unit.wards_bolstered.emit(unit, WARDS[i], up, status)
			elif up > 0.0:
				now[i] = old[i]   # too small to report yet: let it add up
			var down := minf(old[i], 0.0) - minf(now[i], 0.0)
			if down >= MIN_CHANGE:
				unit.wards_broken.emit(unit, WARDS[i], down, status)
			elif down > 0.0:
				now[i] = old[i]
	for id in contributions.keys():
		if not seen.has(id):
			contributions.erase(id)
			_sources.erase(id)

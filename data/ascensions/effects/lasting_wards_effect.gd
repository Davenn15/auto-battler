class_name LastingWardsEffect
extends Passive
## Grouser's hero Ascension: every Bolster to his Wards, from any source (his A1 Ward Steal,
## an ally's buff, Glory...), lasts the rest of combat, and the Breaks he puts
## on enemies (his passive's shred, A's, Clamp's) never wear off.
##
## Bolsters: his WardTracker measures what each status adds to each Ward. When what it
## adds drops below the most it ever added (it wore off, ended, or he left a bubble), the
## difference is kept for the rest of combat. Reductions: WardShiftStatus.shred checks for
## the marker (has_on).


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(KeepStatus.new())


## True if `grouser` has the Ascension (his shreds then never wear off).
static func has_on(grouser: BattleUnit) -> bool:
	if not is_instance_valid(grouser):
		return false
	for status in grouser.statuses:
		if status is KeepStatus:
			return true
	return false


class KeepStatus extends Status:
	const WARDS := WardTracker.WARDS
	## Per Bolstering status (instance id): [the most it has added to each Ward].
	var _peak := {}
	## What's kept per ward: the sum of every status's peak minus what it adds now.
	var _kept := {Stats.Stat.MIGHT_WARD: 0.0, Stats.Stat.INSIGHT_WARD: 0.0, Stats.Stat.CELERITY_WARD: 0.0}

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## It keeps other Bolsters, it isn't one of its own.
	func counts_as_bolster() -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + _kept.get(stat, 0.0)

	## Reads what the unit's WardTracker measured this tick (it ticks first).
	func tick(unit: BattleUnit, _delta: float) -> void:
		var tracker := WardTracker.on(unit)
		if tracker == null:
			return
		var now: Dictionary = tracker.contributions
		for id in now:
			var peak: Array = _peak.get(id, [0.0, 0.0, 0.0])
			for i in WARDS.size():
				peak[i] = maxf(peak[i], now[id][i])
			_peak[id] = peak
		var kept := {}
		for i in WARDS.size():
			var total := 0.0
			for id in _peak:
				var current: float = maxf(now[id][i], 0.0) if now.has(id) else 0.0
				total += _peak[id][i] - current   # gone: all of its peak is kept
			kept[WARDS[i]] = total
		if kept != _kept:
			_kept = kept

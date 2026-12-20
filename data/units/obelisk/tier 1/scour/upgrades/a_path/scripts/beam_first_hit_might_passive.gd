class_name BeamFirstHitMightPassive
extends Passive
## Scour A1 (user's spec 2026-12-20): the first time his Beam starts damaging each enemy,
## he gains Might Share more Might for Duration seconds. A second new enemy while it lasts
## restarts the timer rather than stacking. Only the Beam's main target counts (not
## ricochets or extra beams).

@export var might_share: float = 0.2   # 0.2 = +20% Might
@export var duration: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(FirstHitWatch.new(self))


class FirstHitWatch extends Status:
	var passive: BeamFirstHitMightPassive
	var _seen := {}          # enemy instance ids the Beam has damaged
	var time_left := 0.0     # seconds the Might bonus has left

	func _init(p_passive: BeamFirstHitMightPassive) -> void:
		passive = p_passive

	func on_beam_tick(_unit: BattleUnit, enemy: BattleUnit) -> void:
		if not is_instance_valid(enemy):
			return
		var id := enemy.get_instance_id()
		if _seen.has(id):
			return
		_seen[id] = true
		time_left = passive.duration

	func tick(_unit: BattleUnit, delta: float) -> void:
		time_left = maxf(time_left - delta, 0.0)

	func modify_final_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.MIGHT and time_left > 0.0:
			return value * (1.0 + passive.might_share)
		return value

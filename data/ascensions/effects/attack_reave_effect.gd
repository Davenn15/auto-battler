class_name AttackReaveEffect
extends Passive
## An Ascension effect (Neutral Slayer): the unit's attacks gain the Hit Effect: Reave the
## target Cut (0.3 = 30%) for Duration seconds (see ReaveStatus). Each unit's Reave is its
## own: reapplying it refreshes it.

@export_range(0.0, 1.0, 0.05) var cut: float = 0.3
@export var duration: float = 2.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ReaveGiverStatus.new(self))


class ReaveGiverStatus extends Status:
	var effect: AttackReaveEffect

	func _init(p_effect: AttackReaveEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return ReaveHit.new("slayer_%d" % unit.get_credit_id(), effect.cut, effect.duration)


class ReaveHit extends HitEffect:
	var key: String
	var cut: float
	var duration: float

	func _init(p_key: String, p_cut: float, p_duration: float) -> void:
		key = p_key
		cut = p_cut
		duration = p_duration

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		ReaveStatus.apply(target, key, cut, duration)

class_name MirroredOnePassive
extends Passive
## The Mirrored One (Challenge: Survive) can't be killed. Its overtime starts Overtime At
## seconds into the fight (see ChallengeSettings): its attributes are multiplied once by
## Overtime Attributes, and all its damage becomes Pure.

const OVERTIME_META := &"mirror_overtime"


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(MirrorStatus.new())


static func in_overtime(unit: BattleUnit) -> bool:
	return unit.get_meta(OVERTIME_META, false)


class MirrorStatus extends Status:
	var _time := 0.0

	func _init() -> void:
		source_name = "The Mirrored One"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, delta: float) -> void:
		_time += delta
		MonolithPassive.refill(unit)   # its health never runs out
		if not MirroredOnePassive.in_overtime(unit) and _time >= Challenge.settings().survive_overtime_at:
			unit.set_meta(OVERTIME_META, true)
			if not SimMode.active:
				unit.show_float_text("Overtime", MirroredOneGambit.COLOR)

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if MirroredOnePassive.in_overtime(unit) and stat in [Stats.Stat.MIGHT, Stats.Stat.CELERITY, Stats.Stat.INSIGHT]:
			return value * Challenge.settings().survive_overtime_attributes
		return value

	func modify_attack_damage_type(unit: BattleUnit, damage_type: int) -> int:
		return Stats.DamageType.PURE if MirroredOnePassive.in_overtime(unit) else damage_type

	func prevents_death(_unit: BattleUnit) -> bool:
		return true

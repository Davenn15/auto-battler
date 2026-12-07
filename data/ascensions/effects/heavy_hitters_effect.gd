class_name HeavyHittersEffect
extends Passive
## Fydd and Fain's hero Ascension (Heavy Hitters): whenever they gain permanent stats, their
## next attack gains Wrack Chance Wrack Chance. Stacks: every gain before that attack adds
## more (past 100% it can roll Hyper and Uber Wracks), and the attack uses it all up.

@export var wrack_chance: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(HeavyHittersStatus.new(self))


class HeavyHittersStatus extends Status:
	const COLOR := Color(0.95, 0.55, 0.3)
	var effect: HeavyHittersEffect
	var stored := 0.0

	func _init(p_effect: HeavyHittersEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_permanent_stats_gained(unit: BattleUnit, _gains: Dictionary) -> void:
		if not unit.alive or not unit.active:
			return
		stored += effect.wrack_chance

	func modify_wrack_chance(_unit: BattleUnit, _target: BattleUnit, chance: float) -> float:
		return chance + stored

	## Runs after the attack's Wrack roll (see BattleUnit._attack), so this attack used it.
	func on_attack(_unit: BattleUnit) -> void:
		stored = 0.0

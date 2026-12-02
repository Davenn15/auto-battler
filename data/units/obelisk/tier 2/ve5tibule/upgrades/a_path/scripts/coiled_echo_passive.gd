class_name CoiledEchoPassive
extends Passive
## Vestibule A2: his attacks' Hit Effects trigger Extra Runs more times against an enemy that
## is Coiled (by anyone) when he attacks it.

@export var extra_runs: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Echo.new(self))


class Echo extends Status:
	var passive: CoiledEchoPassive

	func _init(p_passive: CoiledEchoPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func extra_hit_effect_runs(unit: BattleUnit) -> int:
		var target = unit.attack_target
		if is_instance_valid(target) and target.alive and Coil.on(target) != null:
			return passive.extra_runs
		return 0

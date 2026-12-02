class_name ForcefulBeamsEffect
extends Passive
## Beam's hero Ascension (Forceful Beams): its damaging Beams (its attack, and Focus Beam on
## its B path) gain the Hit Effect: push the enemy Cells hex(es) away from Beam.

@export var cells: int = 1

const PUSH_TIME := 0.15


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(ForcefulStatus.new(self))


class ForcefulStatus extends Status:
	var effect: ForcefulBeamsEffect

	func _init(p_effect: ForcefulBeamsEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return PushHit.new(unit, effect.cells)


class PushHit extends HitEffect:
	var attacker   # untyped: may be freed before the hit lands
	var cells: int

	func _init(p_attacker: BattleUnit, p_cells: int) -> void:
		attacker = p_attacker
		cells = p_cells

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(attacker) or not is_instance_valid(target) or not target.alive:
			return
		var dest := FlexGambit.knockback_destination(attacker, target, cells)
		if dest != target.cell:
			target.lock_for(ForcefulBeamsEffect.PUSH_TIME)
			target.force_move(dest, ForcefulBeamsEffect.PUSH_TIME)

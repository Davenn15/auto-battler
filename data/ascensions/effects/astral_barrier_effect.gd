class_name AstralBarrierEffect
extends Passive
## An Ascension effect (Vere, Astral Barrier): whenever she gains a Shield (from anyone),
## Stars stars appear over random enemies within Radius Cells of her and fall after Drop
## Delay seconds, each an attack from her (at most once every Cooldown seconds). While she
## has a Shield she has Insight Ward Bonus more Insight Ward. Like Starfall's, the stars
## give her no Charge.

@export var stars: int = 2
@export var radius_cells: int = 2
@export var drop_delay: float = 0.5
@export var cooldown: float = 0.5
@export var insight_ward_bonus: float = 60.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(AstralStatus.new(self))


class AstralStatus extends Status:
	var effect: AstralBarrierEffect
	var _ready_in := 0.0

	func _init(p_effect: AstralBarrierEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(_unit: BattleUnit, delta: float) -> void:
		_ready_in = maxf(_ready_in - delta, 0.0)

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.INSIGHT_WARD and unit.get_shield() > 0.0:
			return value + effect.insight_ward_bonus
		return value

	func on_shield_gained(unit: BattleUnit, _amount: float) -> void:
		if _ready_in > 0.0 or not unit.alive:
			return
		_ready_in = effect.cooldown
		var near: Array = []
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy != null and enemy.alive and enemy.team != unit.team and unit._is_valid_target(enemy) \
					and unit.grid.get_distance(unit.cell, enemy.cell) <= effect.radius_cells:
				near.append(enemy)
		if near.is_empty():
			return
		var picked: Array = []
		for i in effect.stars:
			picked.append(CombatRng.pick(near))
		_drop(unit, picked)

	func _drop(unit: BattleUnit, picked: Array) -> void:
		var hanging: Array = []
		for enemy in picked:
			hanging.append(VereStarFx.hang(enemy))
		await unit.get_tree().create_timer(effect.drop_delay, true, true).timeout
		for i in picked.size():
			var enemy = picked[i]
			if not is_instance_valid(unit) or not unit.alive or not is_instance_valid(enemy) or not enemy.alive:
				VereStarFx.fizzle(hanging[i])
				continue
			VereStarFx.fall(hanging[i], enemy)
			var no_charge := StarfallGambit.NoStarCharge.new()
			unit.add_status(no_charge)
			unit.attack_now(enemy)
			unit.remove_status(no_charge)

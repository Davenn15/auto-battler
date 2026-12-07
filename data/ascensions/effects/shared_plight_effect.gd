class_name SharedPlightEffect
extends Passive
## An Ascension effect (Shared Plight): every unit gets Share of each ally's Determination
## bonuses as they are now (each ally's own health decides how much it has to give). Only
## bonuses a unit has itself are shared, never ones shared with it. Worked out every step.

@export var share: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(SharedPlightStatus.new(self))


class SharedPlightStatus extends Status:
	var effect: SharedPlightEffect
	var shared := {}   # DeterminationBonus key -> amount given to this unit now

	func _init(p_effect: SharedPlightEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		shared.clear()
		if not unit.is_inside_tree():
			return
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			for status in ally.statuses:
				if status is DeterminationBonus:
					var now: Dictionary = status.current(ally)
					for key in now:
						shared[key] = shared.get(key, 0.0) + now[key] * effect.share

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + shared.get(stat, 0.0)

	func modify_health_regen(_unit: BattleUnit, regen: float) -> float:
		return regen + shared.get(DeterminationBonus.REGEN, 0.0)

	func try_reflect(unit: BattleUnit, projectile: Projectile) -> bool:
		return DeterminationBonus.parry_shot(unit, projectile, shared.get(DeterminationBonus.PARRY, 0.0))

	func try_parry_melee(unit: BattleUnit, _attacker: BattleUnit) -> bool:
		return DeterminationBonus.parry_swing(unit, shared.get(DeterminationBonus.PARRY, 0.0))

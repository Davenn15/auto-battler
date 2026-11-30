class_name StarcrossedEffect
extends Passive
## An Ascension effect (Starcrossed) for a pair fighting together: the Striker's (Bremes')
## attacks and Gambit damage inflict Starburn like the Star's (Vere's) base passive: a burn
## dealing Burn Share of the damage again over Burn Duration seconds. The first time each
## enemy gets Starburn (from anyone), the Star gains Insight Per Enemy for the rest of combat.

@export var striker: UnitData   # Bremes
@export var star: UnitData      # Vere
@export_range(0.0, 2.0, 0.05) var burn_share: float = 0.4
@export var burn_duration: float = 2.5
@export var insight_per_enemy: float = 15.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.data == striker:
		unit.add_status(StarburnStatus.new(burn_share, burn_duration))   # attacks: the Hit Effect
		unit.add_status(GambitBurnStatus.new(self))
	elif unit.data == star:
		unit.add_status(StarWatchStatus.new(self))


## On the Striker: Gambit damage leaves a Starburn too.
class GambitBurnStatus extends Status:
	var effect: StarcrossedEffect

	func _init(p_effect: StarcrossedEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, amount: float) -> void:
		if is_instance_valid(target) and target.alive and amount > 0.0:
			target.add_status(RampingBurnStatus.new(unit.get_credit_id(), amount * effect.burn_share, effect.burn_duration, 0.0))


## On the Star: each enemy's first Starburn gives her Insight for the rest of combat.
class StarWatchStatus extends Status:
	var effect: StarcrossedEffect
	var _burned := {}   # enemy instance ids already counted

	func _init(p_effect: StarcrossedEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not unit.alive or not unit.is_inside_tree():
			return
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or enemy.team == unit.team or _burned.has(enemy.get_instance_id()):
				continue
			for status in enemy.statuses:
				if status is RampingBurnStatus:
					_burned[enemy.get_instance_id()] = true
					unit.add_status(PermanentStatStatus.new(Stats.Stat.INSIGHT, effect.insight_per_enemy))
					break

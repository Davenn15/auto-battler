class_name RallyCountEffect
extends Passive
## An Ascension effect (Lunck, Voice of the Legion): the unit gains Might and Celerity for
## each ally (summons and copies included, not itself) within its Rally aura's reach
## (RallyPassive.aura_range, so range upgrades count). Counted again every step.

@export var might_per_ally: float = 10.0
@export var celerity_per_ally: float = 10.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LegionStatus.new(self))


class LegionStatus extends Status:
	var effect: RallyCountEffect
	var allies := 0

	func _init(p_effect: RallyCountEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		allies = 0
		var reach := RallyPassive.aura_range(unit)
		if reach < 0 or not unit.is_inside_tree():
			return
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if unit.grid.get_distance(unit.cell, ally.cell) <= reach:
				allies += 1

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.MIGHT:
			return value + effect.might_per_ally * allies
		if stat == Stats.Stat.CELERITY:
			return value + effect.celerity_per_ally * allies
		return value

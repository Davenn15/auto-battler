class_name MoreTheScarierEffect
extends Passive
## Fydd and Fain's hero Ascension (The More the Scarier): they gain Might Per Ally Might for
## each ally (summons and copies included, not themselves) within Radius Cells hexes.
## Counted again every step. After The Feud, Fydd and Fain each have it and count the other.

@export var might_per_ally: float = 8.0
@export var radius_cells: int = 2


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ScarierStatus.new(self))


class ScarierStatus extends Status:
	var effect: MoreTheScarierEffect
	var allies := 0

	func _init(p_effect: MoreTheScarierEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		allies = 0
		if not unit.is_inside_tree():
			return
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if unit.grid.get_distance(unit.cell, ally.cell) <= effect.radius_cells:
				allies += 1

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.MIGHT:
			return value + effect.might_per_ally * allies
		return value

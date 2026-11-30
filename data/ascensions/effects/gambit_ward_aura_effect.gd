class_name GambitWardAuraEffect
extends Passive
## An Ascension effect (Balmede, Emboldening): each time the unit plays its Gambit, it and
## every ally within Radius Cells gain Might Ward and Celerity Ward for the rest of combat
## (stacking; a permanent gain, so effects that copy those see it).

@export var radius_cells: int = 2
@export var might_ward: float = 15.0
@export var celerity_ward: float = 15.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(EmboldenStatus.new(self))


class EmboldenStatus extends Status:
	var effect: GambitWardAuraEffect

	func _init(p_effect: GambitWardAuraEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or not ally.alive or ally.team != unit.team \
					or unit.grid.get_distance(unit.cell, ally.cell) > effect.radius_cells:
				continue
			ally.add_status(PermanentStatStatus.new(Stats.Stat.MIGHT_WARD, effect.might_ward))
			ally.add_status(PermanentStatStatus.new(Stats.Stat.CELERITY_WARD, effect.celerity_ward))
			ally.show_float_text("Emboldened", Color(0.85, 0.85, 0.95))

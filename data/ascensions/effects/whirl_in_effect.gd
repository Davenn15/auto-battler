class_name WhirlInEffect
extends Passive
## An Ascension effect (Glaive's hero Ascension, Whirl In): whenever he plays his Gambit
## (either path), he dashes to the free hex within Range Cells that's next to the most
## enemies (see GlaiveDash), then gains Wards to each Ward for Duration seconds. He gains
## the Wards even when no hex in reach is next to an enemy and he stays put.

@export var range_cells: int = 2
@export var wards: float = 40.0
@export var duration: float = 4.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(WhirlIn.new(self))


class WhirlIn extends Status:
	var effect: WhirlInEffect

	func _init(p_effect: WhirlInEffect) -> void:
		effect = p_effect

	# Before the Gambit runs, so the rotor or spin starts where he lands.
	func on_gambit_played(unit: BattleUnit) -> void:
		GlaiveDash.dash(unit, effect.range_cells)
		for ward in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			unit.add_status(TimedStatStatus.new(ward, effect.wards, effect.duration))

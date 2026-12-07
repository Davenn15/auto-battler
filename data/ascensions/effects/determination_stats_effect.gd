class_name DeterminationStatsEffect
extends Passive
## An Ascension effect: the unit gains these as Determination (nothing at full health, all
## of it at 25% health or below). Under Pressure (Wrack), Final Stand (Wards, and Doubles
## Below Full: every Determination the unit has is doubled below 25% health).
## Named max_* so descriptions don't pick up the Ascension's own stat fields instead.

## Each of the three Wards.
@export var max_wards: float = 0.0
## Shares: 0.4 = 40%.
@export var max_wrack_chance: float = 0.0
@export var max_wrack_damage: float = 0.0
## Final Stand: all the unit's Determination effects are doubled below 25% health.
@export var doubles_below_full := false


func on_battle_start(unit: BattleUnit) -> void:
	var bonuses := {}
	if max_wards != 0.0:
		for stat in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			bonuses[stat] = max_wards
	if max_wrack_chance != 0.0:
		bonuses[Stats.Stat.WRACK_CHANCE] = max_wrack_chance
	if max_wrack_damage != 0.0:
		bonuses[Stats.Stat.WRACK_DAMAGE] = max_wrack_damage
	if not bonuses.is_empty():
		unit.add_status(StatsBonus.new(bonuses))
	if doubles_below_full:
		unit.add_status(DoublingStatus.new())


class StatsBonus extends DeterminationBonus:
	func _init(p_bonuses: Dictionary) -> void:
		bonuses = p_bonuses


## Final Stand's doubling, for as long as the unit has it this combat.
class DoublingStatus extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		unit.set_meta(Determination.DOUBLED_META, true)

	func on_removed(unit: BattleUnit) -> void:
		if unit.has_meta(Determination.DOUBLED_META):
			unit.remove_meta(Determination.DOUBLED_META)

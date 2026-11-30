class_name TotalInfectionEffect
extends Passive
## An Ascension effect (Obelisk, Total Infection; for the whole army): when an enemy with
## Mono-Virus dies, Share of its stacks (rounded down, at least 1) jump to its closest living
## ally. Mono-Virus doesn't spread on its own; this is what spreads it. Several copies (on
## different units) don't add up: the biggest share among the living ones counts.

## 0.25 = a quarter of the stacks jump.
@export_range(0.0, 1.0, 0.05) var share: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(TotalInfectionStatus.new(self))


## The share of `dead`'s stacks that jump: the biggest Total Infection among its living
## enemies, or 0 if none of them has it.
static func share_against(dead: BattleUnit) -> float:
	var best := 0.0
	for node in dead.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == dead.team:
			continue
		for status in unit.statuses:
			if status is TotalInfectionStatus:
				best = maxf(best, status.effect.share)
	return best


class TotalInfectionStatus extends Status:
	var effect: TotalInfectionEffect

	func _init(p_effect: TotalInfectionEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

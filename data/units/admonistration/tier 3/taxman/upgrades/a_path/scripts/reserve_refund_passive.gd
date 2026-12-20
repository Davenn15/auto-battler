class_name ReserveRefundPassive
extends Passive
## Taxman A1: whenever you spend Reserve, each Reserve spent has Chance to come back. Counts
## for a Taxman with A1 anywhere in your army (board or bench); more than one doesn't stack.
## The shop reads it (PlayerState.spent); it does nothing in combat.

@export_range(0.0, 1.0, 0.01) var chance: float = 1.0 / 3.0


## Reserve back from spending `spent`, for an army of `units`.
static func refund(units: Array[ArmyUnit], spent: int) -> int:
	var chance := 0.0
	for unit in units:
		for passive in _upgrade_passives(unit):
			if passive is ReserveRefundPassive:
				chance = maxf(chance, passive.chance)
	if chance <= 0.0:
		return 0
	var back := 0
	for i in spent:
		if randf() < chance:
			back += 1
	return back


## The passives `unit`'s chosen upgrades grant.
static func _upgrade_passives(unit: ArmyUnit) -> Array:
	var found: Array = []
	var choices: Array = unit.data.upgrades
	for index in unit.path:
		if index < 0 or index >= choices.size():
			break
		var upgrade: Upgrade = choices[index]
		found.append_array(upgrade.passives)
		choices = upgrade.next_choices
	return found

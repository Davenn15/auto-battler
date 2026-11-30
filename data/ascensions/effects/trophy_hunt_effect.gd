class_name TrophyHuntEffect
extends Passive
## An Ascension effect (Codger, Trophy Hunt): the first time each combat an enemy dies to
## his Gambit damage, or while it has a debuff his Gambit gave it (see CodgerMark), from
## anyone, he gains Glory, if he's alive.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(TrophyHuntStatus.new())


## Gives `codger` this combat's Glory, if he has Trophy Hunt and hasn't had it yet.
static func claim(codger) -> void:
	if not is_instance_valid(codger) or not codger.alive:
		return
	for status in codger.statuses:
		if status is TrophyHuntStatus:
			status.take(codger)
			return


class TrophyHuntStatus extends Status:
	var claimed := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func take(unit: BattleUnit) -> void:
		if claimed:
			return
		claimed = true
		unit.gain_glory()

	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, _amount: float) -> void:
		if is_instance_valid(target) and not target.alive:
			take(unit)

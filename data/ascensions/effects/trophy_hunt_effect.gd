class_name TrophyHuntEffect
extends Passive
## An Ascension effect (Codger, Trophy Hunt): the first time each combat he gets a Gambit
## Takedown (an enemy dies within BattleUnit.TAKEDOWN_WINDOW seconds of taking damage from
## his Gambit), he gains Glory.


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(TrophyHuntStatus.new())


class TrophyHuntStatus extends Status:
	var claimed := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func take(unit: BattleUnit) -> void:
		if claimed or not unit.alive:
			return
		claimed = true
		unit.gain_glory()

	func on_takedown(unit: BattleUnit, victim: BattleUnit) -> void:
		if victim.taken_down_by(unit, true):
			take(unit)

	## A Gambit hit that kills is noted as Gambit damage only after it lands, after the
	## Takedown was announced, so it's caught here.
	func on_gambit_damage(unit: BattleUnit, target: BattleUnit, _amount: float) -> void:
		if is_instance_valid(target) and not target.alive:
			take(unit)

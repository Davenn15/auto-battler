class_name ReserveSapPassive
extends Passive
## Taxman: the first time he plays his Gambit each combat (any Gambit, Bribe included), he
## Saps Amount Reserve from the enemy player's bank into yours (ArmySpawner.sap_reserve).
## A2 adds a second one with a bigger Amount; only the biggest counts.

@export var amount: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	for other in unit.passives:
		if other is ReserveSapPassive and other != self and other.amount > amount:
			return   # A2's bigger Sap replaces this one
	unit.add_status(SapStatus.new(amount))


class SapStatus extends Status:
	var amount: int
	var _done := false

	func _init(p_amount: int) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		if _done:
			return
		_done = true
		ArmySpawner.sap_reserve(unit, amount)

class_name BankStatPassive
extends Passive
## Taxman A: gains Might Per Reserve Might and Health Per Reserve max health for each Reserve
## in your bank as the fight starts (BattleUnit.bank_reserve).

@export var might_per_reserve: float = 2.0
@export var health_per_reserve: float = 15.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.bank_reserve <= 0:
		return
	unit.add_status(BankStatus.new(might_per_reserve * unit.bank_reserve))
	unit.resize_health(unit.max_health + health_per_reserve * unit.bank_reserve,
			unit.health + health_per_reserve * unit.bank_reserve)


class BankStatus extends Status:
	var might: float

	func _init(p_might: float) -> void:
		might = p_might

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + might if stat == Stats.Stat.MIGHT else value

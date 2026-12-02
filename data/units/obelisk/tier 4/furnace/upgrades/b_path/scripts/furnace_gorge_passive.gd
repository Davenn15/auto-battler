class_name FurnaceGorgePassive
extends Passive
## Furnace B2: Health per Keepsake and Vampirism per Keepsake for each Keepsake it has eaten
## this game, counting those eaten before it took B2 (FurnacePassive.eaten_count). One
## eaten mid-combat counts at once.

@export var health_per_keepsake: float = 50.0
@export_range(0.0, 1.0, 0.01) var vampirism_per_keepsake: float = 0.02


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Gorged.new(self))


class Gorged extends Status:
	var passive: FurnaceGorgePassive
	var _health_given := 0.0

	func _init(p_passive: FurnaceGorgePassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_catch_up(unit)

	## FurnacePassive.eat calls this after each Keepsake eaten.
	func on_keepsake_eaten(unit: BattleUnit) -> void:
		_catch_up(unit)

	func _catch_up(unit: BattleUnit) -> void:
		var owed := FurnacePassive.eaten_count(unit) * passive.health_per_keepsake - _health_given
		if owed > 0.0:
			_health_given += owed
			unit.resize_health(unit.max_health + owed, unit.health + owed)

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.VAMPIRISM:
			return value + FurnacePassive.eaten_count(unit) * passive.vampirism_per_keepsake
		return value

class_name BloodFrenzyPassive
extends Passive
## Petrikor A1: while below Threshold of its max health, gains Wrack Chance and Spellwrack.

@export_range(0.0, 1.0, 0.01) var threshold: float = 0.5
@export_range(0.0, 1.0, 0.01) var wrack_chance: float = 0.3


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(FrenzyStatus.new(self))


class FrenzyStatus extends Status:
	var passive: BloodFrenzyPassive
	var _spellwrack: Status = null   # the Spellwrack instance it granted, while below

	func _init(p_passive: BloodFrenzyPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func is_combat_stat_change() -> bool:
		return false

	func _below(unit: BattleUnit) -> bool:
		return unit.health < unit.max_health * passive.threshold

	func modify_stat(unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.WRACK_CHANCE and _below(unit):
			return value + passive.wrack_chance
		return value

	func tick(unit: BattleUnit, _delta: float) -> void:
		var below := unit.alive and _below(unit)
		if below and _spellwrack == null:
			_spellwrack = Spellwrack.SpellwrackStatus.new()
			unit.add_status(_spellwrack)
		elif not below and _spellwrack != null:
			unit.remove_status(_spellwrack)
			_spellwrack = null

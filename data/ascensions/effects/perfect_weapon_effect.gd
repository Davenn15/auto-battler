class_name PerfectWeaponEffect
extends Passive
## An Ascension effect (The Perfect Weapon) for Frame and Column fighting together: Column
## gains Dodge Chance, and every attack's worth Column fires gives Frame Celerity for the
## rest of combat. An attack's worth: each Beam once per attack interval, each timed weapon
## once per shot, the Gatling Cannon once per attack interval of shooting.

@export var frame: UnitData
@export var column: UnitData
## Column's extra chance to dodge (0.15 = 15%).
@export_range(0.0, 1.0, 0.01) var dodge_chance: float = 0.15
## Celerity Frame gains per attack's worth, for the rest of combat.
@export var celerity_per_attack: float = 2.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon or unit.data != column:
		return
	unit.add_status(ColumnStatus.new(self))


## On Column: its dodge, and counting its attacks for Frame.
class ColumnStatus extends Status:
	var effect: PerfectWeaponEffect
	var _worth := 0.0   # attacks' worth fired, not yet paid out

	func _init(p_effect: PerfectWeaponEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_dodge_chance(_unit: BattleUnit, chance: float) -> float:
		return chance + effect.dodge_chance

	## Beams: once per attack interval each (Column never makes normal attacks).
	func on_attack(unit: BattleUnit) -> void:
		on_column_fired(unit, 1.0)

	## Timed weapons and the Gatling Cannon (see ColumnWeapon.report_fired).
	func on_column_fired(unit: BattleUnit, worth: float) -> void:
		_worth += worth
		if _worth < 1.0:
			return
		var attacks := floori(_worth)
		_worth -= attacks
		var target := PartnerSupportEffect.ally_of(unit, effect.frame)
		if target != null:
			FrameGainStatus.grow(target, effect.celerity_per_attack * attacks)


## On Frame: the Celerity it's gained, for the rest of combat (one status that grows).
class FrameGainStatus extends Status:
	var amount := 0.0

	static func grow(unit: BattleUnit, more: float) -> void:
		for status in unit.statuses:
			if status is FrameGainStatus:
				status.amount += more
				unit.gain_permanent_stats({Stats.Stat.CELERITY: more})
				return
		var gain := FrameGainStatus.new()
		gain.amount = more
		gain.source_name = "The Perfect Weapon"
		unit.add_status(gain)

	func is_permanent_stat_gain() -> bool:
		return true

	func get_permanent_stat_gains() -> Dictionary:
		return {Stats.Stat.CELERITY: amount}

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		return value + amount if which == Stats.Stat.CELERITY else value

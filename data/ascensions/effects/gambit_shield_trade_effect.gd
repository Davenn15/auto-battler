class_name GambitShieldTradeEffect
extends Passive
## An Ascension effect (Garth, Timed Block): every Shield the unit's own Gambit gives it
## (Garth's Shield or B's Cleave) is Shield Multiplier times as big and lasts Duration
## Multiplier times as long.

@export var shield_multiplier: float = 2.5
@export var duration_multiplier: float = 0.5


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(TimedBlockStatus.new(self))


class TimedBlockStatus extends Status:
	var effect: GambitShieldTradeEffect

	func _init(p_effect: GambitShieldTradeEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_outgoing_support(unit: BattleUnit, target: BattleUnit, amount: float, is_shield: bool, from_gambit: bool) -> float:
		return amount * effect.shield_multiplier if is_shield and from_gambit and target == unit else amount

	func modify_support_duration(unit: BattleUnit, target: BattleUnit, duration: float, from_gambit: bool) -> float:
		return duration * effect.duration_multiplier if from_gambit and target == unit else duration

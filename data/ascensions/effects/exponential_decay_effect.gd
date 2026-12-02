class_name ExponentialDecayEffect
extends Passive
## Injector's hero Ascension (Exponential Decay): every time it plays its Gambit, its max
## Charge drops by Reduction for the rest of combat, but never below Floor.

@export var reduction: float = 10.0
@export var floor_charge: float = 20.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(DecayStatus.new(self))


class DecayStatus extends Status:
	var effect: ExponentialDecayEffect

	func _init(p_effect: ExponentialDecayEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		if unit.max_charge > effect.floor_charge:
			unit.set_max_charge(maxf(unit.max_charge - effect.reduction, effect.floor_charge))

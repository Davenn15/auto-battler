class_name CometStrikesEffect
extends Passive
## An Ascension effect (Sword Court, Comet Strikes): whenever the unit inflicts Bleed, it
## also inflicts Starburn worth Share of that Bleed, burning over Duration seconds.

@export_range(0.0, 2.0, 0.05) var share: float = 0.5
@export var duration: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(CometStrikesStatus.new(self))


class CometStrikesStatus extends Status:
	var effect: CometStrikesEffect

	func _init(p_effect: CometStrikesEffect) -> void:
		effect = p_effect

	func on_bleed_inflicted(unit: BattleUnit, target: BattleUnit, amount: float) -> void:
		if target.alive and amount * effect.share > 0.0:
			target.add_status(RampingBurnStatus.new(unit.get_credit_id(), amount * effect.share, effect.duration))

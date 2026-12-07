class_name ShadowEffect
extends Passive
## An Ascension effect (Neutral Shadow; a chosen unit): whenever the unit gets a Kill, it
## turns Untargetable for Duration seconds. Another Kill meanwhile restarts the time.

@export var duration: float = 0.5


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ShadowStatus.new(self))


class ShadowStatus extends Status:
	var effect: ShadowEffect

	func _init(p_effect: ShadowEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_kill(unit: BattleUnit, _victim: BattleUnit) -> void:
		for status in unit.statuses:
			if status is ShadowVanish:
				status.time_left = maxf(status.time_left, effect.duration)
				return
		var vanish := ShadowVanish.new(effect.duration)
		vanish.source_name = "Neutral Shadow"
		unit.add_status(vanish)


## The Untargetable spell itself, told apart from other Untargetable statuses so a second
## Kill refreshes it rather than stacking a second one.
class ShadowVanish extends UntargetableStatus:
	func _init(p_duration: float) -> void:
		super(p_duration)

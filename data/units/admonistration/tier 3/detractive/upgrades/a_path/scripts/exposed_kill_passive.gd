class_name ExposedKillPassive
extends Passive
## Detractive A1: whenever an exposed target dies, he gains Celerity and Insight for the rest
## of the match (see ExposeGambit.ExposedStatus.on_death).

@export var celerity: float = 3.0
@export var insight: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ExposedKillStatus.new(celerity, insight))


class ExposedKillStatus extends Status:
	var celerity: float
	var insight: float

	func _init(p_celerity: float, p_insight: float) -> void:
		celerity = p_celerity
		insight = p_insight

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

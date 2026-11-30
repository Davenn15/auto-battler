class_name VereGambitShieldPassive
extends Passive
## Vere B2: each time she plays her Gambit she gains a Shield of Shield + Insight Scaling x
## Insight for Shield Duration seconds (about Starfall's channel).

@export var shield: float = 150.0
@export var insight_scaling: float = 1.0
@export var shield_duration: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(GambitShieldStatus.new(self))


class GambitShieldStatus extends Status:
	var passive: VereGambitShieldPassive

	func _init(p_passive: VereGambitShieldPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		var amount := Stats.scaled(passive.shield, passive.insight_scaling, unit.get_stat(Stats.Stat.INSIGHT))
		unit.add_shield(amount, passive.shield_duration, unit.get_instance_id(), false, false, self)

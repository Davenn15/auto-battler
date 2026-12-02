class_name UnsettlingPresenceEffect
extends Passive
## Gormant's hero Ascension (Unsettling Presence): whenever an enemy attacks him (hit or
## dodged), it's Hindered by Share for Duration seconds.

@export_range(0.0, 1.0, 0.05) var share: float = 0.1
@export var duration: float = 2.0


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(UnsettlingStatus.new(self))


class UnsettlingStatus extends Status:
	var effect: UnsettlingPresenceEffect

	func _init(p_effect: UnsettlingPresenceEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_attacked(unit: BattleUnit, attacker: BattleUnit, _dealt: float) -> void:
		if is_instance_valid(attacker) and attacker.alive and attacker.team != unit.team:
			HinderStatus.hinder(attacker, effect.share, effect.duration, true)

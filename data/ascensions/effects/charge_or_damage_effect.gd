class_name ChargeOrDamageEffect
extends Passive
## An Ascension effect (Trompero, Wisened): his attacks gain the Hit Effect: gain Charge
## Gain Charge. If he can't gain Charge right then (his Charge is already full, or he's
## casting, or his Gambit is still running), the hit deals Damage + Insight Scaling x
## Insight more Insight damage instead.

@export var charge_gain: float = 7.0
@export var damage: float = 50.0
@export var insight_scaling: float = 0.3


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(WisenedStatus.new(self))


## True if `unit` couldn't take Charge now: full, casting, or its Gambit still running
## (a status its Gambit gave it that stops Charge). Silence doesn't count.
static func charge_blocked(unit: BattleUnit) -> bool:
	if unit.charge >= unit.max_charge or unit._casting:
		return true
	for status in unit.statuses:
		if status.from_gambit and status.blocks_charge_gain(unit):
			return true
	return false


class WisenedStatus extends Status:
	var effect: ChargeOrDamageEffect

	func _init(p_effect: ChargeOrDamageEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return WisenedHit.new(unit, effect)


class WisenedHit extends HitEffect:
	var attacker   # untyped: may be freed before a projectile lands
	var effect: ChargeOrDamageEffect

	func _init(p_attacker: BattleUnit, p_effect: ChargeOrDamageEffect) -> void:
		attacker = p_attacker
		effect = p_effect

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(attacker) or not attacker.alive:
			return
		if not ChargeOrDamageEffect.charge_blocked(attacker):
			attacker.charge = minf(attacker.charge + effect.charge_gain, attacker.max_charge)
			attacker._update_charge_bar()
			return
		if not is_instance_valid(target) or not target.alive:
			return
		var amount := Stats.scaled(effect.damage, effect.insight_scaling, attacker.get_stat(Stats.Stat.INSIGHT))
		var dealt := target.take_damage(BattleUnit.damage_bonus(attacker, target, amount), 0, Stats.DamageType.INSIGHT, false, attacker)
		target.get_tree().call_group("damage_tracker", "record_damage", attacker.get_instance_id(), dealt, true, self)

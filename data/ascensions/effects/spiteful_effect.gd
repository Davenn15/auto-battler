class_name SpitefulEffect
extends Passive
## Mallet's hero Ascension (Spiteful): the first time it dies each combat, it Revives (with
## Health Share of its max health, decaying as Revives do) for one last attack: that attack
## deals Damage Multiplier times its damage, and once it lands Mallet dies for good.

@export var health_share: float = 0.3
@export var damage_multiplier: float = 3.0

const COLOR := Color(0.85, 0.25, 0.2)


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	unit.add_status(SpiteStatus.new(self))


class SpiteStatus extends Status:
	var effect: SpitefulEffect
	var _used := false
	var _armed := false     # revived, the last attack still to come
	var _swinging := false  # that attack is on its way

	func _init(p_effect: SpitefulEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func prevents_death(unit: BattleUnit) -> bool:
		if _used:
			return false
		_used = true
		_armed = true
		Revive.start(unit, unit.max_health * effect.health_share)
		unit._attack_timer = 0.0   # the last attack comes at once, not after a full wind-up
		unit.show_float_text("Spiteful", SpitefulEffect.COLOR)
		KeepsakeVfx.spite_ghost(unit)
		return true

	func modify_outgoing_damage(_unit: BattleUnit, damage: float) -> float:
		if not _armed:
			return damage
		_armed = false
		_swinging = true
		return damage * effect.damage_multiplier

	func on_attack_hit(unit: BattleUnit, target: BattleUnit, _dealt: float) -> void:
		if _swinging:
			_swinging = false
			KeepsakeVfx.spite_cracks(target)
			unit.kill.call_deferred()   # its last attack has landed

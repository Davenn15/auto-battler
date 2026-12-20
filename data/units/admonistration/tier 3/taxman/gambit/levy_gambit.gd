class_name LevyGambit
extends Gambit
## Taxman's Gambit: gains a Shield + Shield Might Scaling x Might shield for Shield Duration,
## and his next Attacks attacks gain the Hit Effect: deal Max Health Share of the target's
## max health as Might damage.

@export var shield: float = 250.0
@export var shield_might_scaling: float = 1.0
@export var shield_duration: float = 6.0
@export var attacks: int = 3
@export_range(0.0, 1.0, 0.01) var max_health_share: float = 0.1


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	caster.add_shield(Stats.scaled(shield, shield_might_scaling, caster.get_stat(Stats.Stat.MIGHT)),
			shield_duration, caster.get_instance_id(), true, true, caster)
	for status in caster.statuses.duplicate():
		if status is LevyStatus:
			caster.remove_status(status)   # a recast starts the count again
	caster.add_status(LevyStatus.new(attacks, max_health_share))


class LevyStatus extends Status:
	var attacks_left: int
	var share: float

	func _init(p_attacks: int, p_share: float) -> void:
		attacks_left = p_attacks
		share = p_share

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return LevyHit.new(unit, share)

	func on_attack(unit: BattleUnit) -> void:
		attacks_left -= 1
		if attacks_left <= 0:
			unit.remove_status(self)


class LevyHit extends HitEffect:
	var shooter_id: int
	var share: float

	func _init(shooter: BattleUnit, p_share: float) -> void:
		shooter_id = shooter.get_instance_id()
		share = p_share

	func apply(target: BattleUnit, dealt: float, _wrack_level: int) -> void:
		if dealt <= 0.0 or not target.alive:
			return   # dodged
		var shooter := instance_from_id(shooter_id) as BattleUnit
		var hit := target.take_damage(BattleUnit.damage_bonus(shooter_id, target, target.max_health * share),
				0, Stats.DamageType.MIGHT, false, shooter)
		target.get_tree().call_group("damage_tracker", "record_damage", shooter_id, hit, true, self)

class_name BiteGambit
extends Gambit
## Petrikor's Gambit: bites its current target for Damage + Might Scaling x Might, raised
## by Missing Scale x the share of health the target is missing (1.0: a target at 40%
## health takes 1.6x).
## A (Heal Share above 0): heals for that share of the damage dealt.
## A2 (Break above 0): the bite lowers all the target's Wards by Break for Break Duration.

@export var damage: float = 120.0
@export var might_scaling: float = 0.6
@export var missing_scale: float = 1.0
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 0
@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.0
@export var ward_break: float = 0.0
@export var break_duration: float = 0.0

const BITE_COLOR := Color(0.55, 0.05, 0.15)


func can_use(caster: BattleUnit) -> bool:
	return _target_in_range(caster)


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not _target_in_range(caster):
		return
	var target := caster.target
	var missing := 1.0 - clampf(target.health / target.max_health, 0.0, 1.0)
	var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT)) * (1.0 + missing_scale * missing)
	var wrack := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	KeepsakeVfx.burst(target, BITE_COLOR)
	BattleUnit.gambit_hit_next(caster, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
	BattleUnit.gambit_damage_dealt(caster, target, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	if heal_share > 0.0 and dealt > 0.0:
		caster.heal(dealt * heal_share, caster.get_credit_id(), true, true, self)
	if ward_break > 0.0 and dealt > 0.0 and target.alive:
		BiteBreakStatus.apply(target, ward_break, break_duration)


func _target_in_range(caster: BattleUnit) -> bool:
	var target := caster.target
	return is_instance_valid(target) and target.alive \
			and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range


## A2: all three Wards lowered for a while. A new bite keeps the stronger values.
class BiteBreakStatus extends Status:
	var amount: float
	var time_left: float

	func _init(p_amount: float, p_duration: float) -> void:
		amount = p_amount
		time_left = p_duration

	static func apply(target: BattleUnit, p_amount: float, p_duration: float) -> void:
		for status in target.statuses:
			if status is BiteBreakStatus:
				status.amount = maxf(status.amount, p_amount)
				status.time_left = maxf(status.time_left, p_duration * target.debuff_multiplier())
				return
		target.add_status(BiteBreakStatus.new(p_amount, p_duration))

	func on_applied(unit: BattleUnit) -> void:
		time_left *= unit.debuff_multiplier()

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value - amount if Stats.is_ward(stat) else value

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)

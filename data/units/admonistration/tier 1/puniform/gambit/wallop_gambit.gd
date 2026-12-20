class_name WallopGambit
extends Gambit
## Puniform's Gambit: wallops a random enemy within its attack range, dealing Damage +
## Might Scaling x Might and stunning it for Stun Time.
## A1 (Reave Share above 0): the damage also Reaves the target.

@export var damage: float = 130.0
@export var might_scaling: float = 0.65
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 0
@export var stun_time: float = 1.5
## A1: the share of healing and shielding the target loses (0.3 = 30%), for Reave Duration.
@export_range(0.0, 1.0, 0.01) var reave_share: float = 0.0
@export var reave_duration: float = 0.0

const SLAM_COLOR := Color(0.95, 0.85, 0.7)


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var targets := _targets(caster)
	if targets.is_empty():
		return
	var target: BattleUnit = CombatRng.pick(targets)
	var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT))
	var wrack := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	KeepsakeVfx.burst(target, SLAM_COLOR)
	BattleUnit.gambit_hit_next(caster, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
	BattleUnit.gambit_damage_dealt(caster, target, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
	if not target.alive:
		return
	target.stun(stun_time, caster)
	if reave_share > 0.0 and dealt > 0.0:
		ReaveStatus.apply(target, "puniform_wallop", reave_share, reave_duration)


## Enemies within its attack range that can be targeted.
func _targets(caster: BattleUnit) -> Array:
	var found: Array = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= caster.attack_range:
			found.append(unit)
	return found

class_name FeralSlashGambit
extends Gambit
## Ravall B (Feral)'s Gambit: slashes his target for Slash Damage (+ Slash Might Scaling x Might)
## Might damage, then a moment later leaps and slashes down on it for Overhead Damage
## (+ Overhead Might Scaling x Might) Might damage and inflicts Bleed.

@export var slash_damage: float = 60.0
@export var slash_might_scaling: float = 0.6       # times his Might
@export var overhead_damage: float = 120.0
@export var overhead_might_scaling: float = 1.0    # times his Might
@export var bleed: float = 80.0
## Seconds between the slash and the overhead slash (the leap).
@export var leap_time: float = 0.35


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not _alive(caster):
		return
	var enemy := _target(caster)
	if enemy == null:
		return
	RavallFx.slash(enemy)
	_strike(caster, enemy, Stats.scaled(slash_damage, slash_might_scaling, caster.get_stat(Stats.Stat.MIGHT)))
	caster.lock_for(leap_time + 0.05)   # mid-leap: no attacking or moving
	RavallFx.hop(caster, enemy, leap_time)
	await caster.get_tree().create_timer(leap_time, true, true).timeout
	if not _alive(caster) or not caster.active or not _alive(enemy):
		return
	RavallFx.chop(enemy)
	_strike(caster, enemy, Stats.scaled(overhead_damage, overhead_might_scaling, caster.get_stat(Stats.Stat.MIGHT)))
	Bleed.apply(enemy, bleed, caster)


## His target, if it's in his attack range.
func _target(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if caster._is_valid_target(target) and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range:
		return target
	return null


## Gambit damage: it can Wrack as Gambit damage and counts for "Gambit damage dealt".
func _strike(caster: BattleUnit, enemy: BattleUnit, amount: float) -> void:
	var wrack := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	amount *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	BattleUnit.gambit_hit_next(caster, enemy)   # can be Parried (Counterspell)
	var dealt := enemy.take_damage(amount, wrack, Stats.DamageType.MIGHT, false, caster)
	BattleUnit.gambit_damage_dealt(caster, enemy, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)


## Untyped: the unit may have been freed. Off the board counts as gone.
func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive and unit.is_inside_tree()

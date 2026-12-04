class_name LodgeGambit
extends Gambit
## Dorrigan's First Gambit: throws her pureblade into her target, dealing Insight damage and
## lodging it there: the enemy takes Extra Pure of every hit again as Pure damage until it
## dies. Later casts strike the lodged enemy again. When it dies the pureblade hurtles into
## its nearest ally and lodges there (no damage; DorriganFx.jump_pureblade); with no ally
## left, the next cast lodges into her current target. One lodged enemy at a time.

@export var damage: float = 120.0
@export var scaling: float = 0.6   # times her Insight
## Share of each hit the lodged enemy takes again as Pure damage (0.15 = 15%).
@export var extra_pure: float = 0.15
## A (Torrential): the lodged enemy is Reaved this much (0.5 = 50%) while the blade is in.
@export var reave: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var target := _target(caster)
	if target == null:
		return
	var hit := Stats.scaled(damage, scaling, caster.get_stat(Stats.Stat.INSIGHT))
	var tracker := DorriganTracker.of(caster)
	var first := tracker.lodged != target
	tracker.lodged = target
	var land := func(enemy: BattleUnit) -> void:
		if not is_instance_valid(caster):
			return
		DorriganFx.strike(caster, enemy, hit, Stats.DamageType.INSIGHT, self)
		if first and enemy.alive and not _is_lodged(enemy):
			enemy.add_status(LodgedStatus.new(caster, extra_pure, reave, self))
	DorriganFx.fire_blade(caster, DorriganFx.orb_point(caster), target, land, 0.0, true)


## The lodged enemy while it lives, otherwise her current target if it's in attack range.
func _target(caster: BattleUnit) -> BattleUnit:
	var tracker := DorriganTracker.find(caster)
	if tracker != null and is_instance_valid(tracker.lodged) and tracker.lodged.alive:
		return tracker.lodged
	var target := caster.target
	if caster._is_valid_target(target) and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range:
		return target
	return null


static func _is_lodged(unit: BattleUnit) -> bool:
	for status in unit.statuses:
		if status is LodgedStatus:
			return true
	return false

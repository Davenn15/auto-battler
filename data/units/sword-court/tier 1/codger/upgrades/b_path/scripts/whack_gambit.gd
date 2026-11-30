class_name WhackGambit
extends Gambit
## Codger B: whacks an enemy in attack range with his crookblade Hits times, Interval
## seconds apart, each for Damage + Might Scaling x Might (his passive stuns on each). The
## last whack Hinders it by Hinder Share for Hinder Duration seconds.
##   B1: the last whack gets Last Wrack Chance extra Wrack Chance (1 = +100%).
##   B2: the last whack also stuns for Last Stun seconds, and the Hinder lasts longer.

@export var damage: float = 60.0
@export var might_scaling: float = 0.4
@export_enum("Might", "Insight", "Celerity") var damage_type: int = 0
@export var hits: int = 3
@export var interval: float = 0.25
@export var hinder_share: float = 0.2
@export var hinder_duration: float = 4.0
## B1: extra Wrack Chance for the last whack (it can Wrack even though Gambit damage can't).
@export var last_wrack_chance: float = 0.0
## B2: seconds the last whack stuns for.
@export var last_stun: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return _pick_target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not _alive(caster):
		return
	var target := _pick_target(caster)
	if target == null:
		BladehookGambit.refund(caster)   # its target died or left reach during the wind-up
		return
	for i in hits:
		if i > 0:
			await caster.get_tree().create_timer(interval, true, true).timeout
			if not _alive(caster) or not _alive(target):
				return
		var last := i == hits - 1
		CodgerFx.bonk(target, last)
		var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT))
		var wrack := 0
		if last and last_wrack_chance > 0.0:
			wrack = Stats.roll_wrack(caster.get_stat(Stats.Stat.WRACK_CHANCE) + last_wrack_chance)
			hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE, true)
		else:
			wrack = caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
			hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
		var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
		BattleUnit.gambit_damage_dealt(caster, target, dealt)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_instance_id(), dealt, true, self)
		if not target.alive:
			return
		if last:
			HinderStatus.hinder(target, hinder_share, hinder_duration)
			for status in target.statuses:
				if status is HinderStatus:
					CodgerMark.note(target, caster, status.time_left)
			if last_stun > 0.0:
				target.stun(last_stun, caster)
				CodgerMark.note(target, caster, target._stunned_time)


## His target if it's in attack range, otherwise the nearest enemy in attack range.
func _pick_target(caster: BattleUnit) -> BattleUnit:
	if caster._is_valid_target(caster.target) and caster.grid.get_distance(caster.cell, caster.target.cell) <= caster.attack_range:
		return caster.target
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or not caster._is_valid_target(enemy):
			continue
		var distance := caster.grid.get_distance(caster.cell, enemy.cell)
		if distance <= caster.attack_range and (best == null or distance < caster.grid.get_distance(caster.cell, best.cell)):
			best = enemy
	return best


func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive

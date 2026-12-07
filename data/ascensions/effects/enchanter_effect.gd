class_name EnchanterEffect
extends Passive
## An Ascension effect (Neutral Enchanter; a chosen unit): Hit Effect: a spectral butterfly
## flies from the unit to an ally (not itself) within its attack range and heals and
## Shields it. It goes to the injured ally with the lowest health %; with none injured, to
## the ally the most enemies are targeting; with none targeted either, nowhere.

const SOURCE := "Neutral Enchanter"

@export var heal: float = 20.0
## Extra heal per point of the unit's Insight (0.3 = 30% of its Insight).
@export var insight_scaling: float = 0.3
@export var shield: float = 30.0
@export var shield_duration: float = 3.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(EnchanterStatus.new(self))


class EnchanterStatus extends Status:
	var effect: EnchanterEffect

	func _init(p_effect: EnchanterEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return ButterflyHit.new(unit, effect)


class ButterflyHit extends HitEffect:
	var caster_id: int
	var effect: EnchanterEffect

	func _init(p_caster: BattleUnit, p_effect: EnchanterEffect) -> void:
		caster_id = p_caster.get_instance_id()
		effect = p_effect

	func apply(_target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		var caster := instance_from_id(caster_id) as BattleUnit
		if caster == null or not caster.alive or not caster.is_inside_tree():
			return
		var ally := EnchanterEffect.pick_ally(caster)
		if ally == null:
			return
		var amount := Stats.scaled(effect.heal, effect.insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
		SpectralButterfly.launch(caster, ally, amount, effect.shield, effect.shield_duration)


## The ally the butterfly goes to (see the class comment), or null.
static func pick_ally(caster: BattleUnit) -> BattleUnit:
	var in_range: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally == null or ally == caster or not ally.alive or not ally.active or ally.team != caster.team:
			continue
		if caster.grid.get_distance(caster.cell, ally.cell) <= caster.attack_range:
			in_range.append(ally)
	var best: BattleUnit = null
	var best_share := 1.0
	for ally in in_range:
		if ally.max_health <= 0.0 or ally.health >= ally.max_health - 0.01:
			continue
		var share := ally.health / ally.max_health
		if best == null or share < best_share - 0.0001 or (absf(share - best_share) <= 0.0001 and _nearer(caster, ally, best)):
			best = ally
			best_share = share
	if best != null:
		return best
	var counts := {}
	for node in caster.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy != null and enemy.alive and enemy.team != caster.team and is_instance_valid(enemy.target):
			counts[enemy.target] = counts.get(enemy.target, 0) + 1
	var best_count := 0
	for ally in in_range:
		var count: int = counts.get(ally, 0)
		if count > best_count or (count == best_count and count > 0 and _nearer(caster, ally, best)):
			best = ally
			best_count = count
	return best


## Ties go to the nearer ally, then the lower instance id.
static func _nearer(caster: BattleUnit, a: BattleUnit, b: BattleUnit) -> bool:
	if b == null:
		return true
	var da := caster.grid.get_distance(caster.cell, a.cell)
	var db := caster.grid.get_distance(caster.cell, b.cell)
	return da < db or (da == db and a.get_instance_id() < b.get_instance_id())

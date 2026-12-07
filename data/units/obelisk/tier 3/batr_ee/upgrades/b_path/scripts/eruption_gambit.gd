class_name EruptionGambit
extends Gambit
## Battery B (Volatile): erupts with volatile electricity, dealing Insight damage to every
## enemy within Range Cells and Silencing them for Silence Time seconds. A jagged purple
## lightning bolt jumps from Battery to each enemy hit. It doesn't spend Voltage itself; its
## stacks clear after the Gambit as usual (B's Shield counts that).
## Damage = Damage + Insight Scaling x Insight.

@export var damage: float = 100.0
@export var insight_scaling: float = 0.8
@export var range_cells: int = 2
@export var silence_time: float = 1.5

## Battery's purples (see RailgunGambit).
const COLOR := RailgunGambit.COLOR
const CORE := RailgunGambit.CORE


func can_use(caster: BattleUnit) -> bool:
	return not _enemies_in_range(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var amount := Stats.scaled(damage, insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	var tree := caster.get_tree()
	for enemy in _enemies_in_range(caster):
		if KeepsakeVfx.enabled():
			var bolt := Bolt.new()
			bolt.z_index = 14
			bolt.to = enemy.global_position - caster.global_position
			caster.get_parent().add_child(bolt)
			bolt.global_position = caster.global_position
		var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
		var hit := amount * caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE)
		BattleUnit.gambit_hit_next(caster, enemy)   # can be Parried (Counterspell)
		var dealt := enemy.take_damage(hit, level, Stats.DamageType.INSIGHT, false, caster)
		BattleUnit.gambit_damage_dealt(caster, enemy, dealt)
		tree.call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
		if enemy.alive:
			Silence.apply(enemy, silence_time, caster)
	caster.show_float_text("Eruption", CORE)


func _enemies_in_range(caster: BattleUnit) -> Array[BattleUnit]:
	var found: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= range_cells:
			found.append(unit)
	return found


## A jagged lightning bolt from Battery to one enemy, fading fast (looks only).
class Bolt extends Node2D:
	const LIFE := 0.3
	const KINKS := 7
	var to := Vector2.ZERO
	var _age := 0.0
	var _points := PackedVector2Array()

	func _ready() -> void:
		var side := to.orthogonal().normalized()
		for i in KINKS + 1:
			var t := float(i) / KINKS
			var wobble := 0.0 if i == 0 or i == KINKS else randf_range(-9.0, 9.0)
			_points.append(to * t + side * wobble)

	func _process(delta: float) -> void:
		_age += delta
		if _age >= LIFE:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0 - _age / LIFE
		draw_polyline(_points, Color(EruptionGambit.COLOR, 0.7 * fade), 6.0 * fade + 1.0, true)
		draw_polyline(_points, Color(EruptionGambit.CORE, fade), 2.0, true)

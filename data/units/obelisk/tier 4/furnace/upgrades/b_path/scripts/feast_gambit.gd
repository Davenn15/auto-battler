class_name FeastGambit
extends Gambit
## Furnace B: for Duration seconds Furnace gains Celerity Celerity, Wards of each Ward and
## Might Might, and moves Speed Multiplier times as fast. It marks the enemy with the most
## Keepsakes (ties go to the closer one) until that enemy dies, and rushes it: while the
## boost lasts it keeps the marked enemy as its target. The first time each combat Furnace
## gets a Takedown on an enemy it marked, it eats that enemy's rightmost item: the enemy loses it for the
## rest of the game, and Furnace gains its stats for the rest of the game. While the boost
## lasts, every attack is a compacting bite, dealing Bite Share of the target's max health
## as extra Might damage (FurnacePassive.FurnaceBite).

const FEASTED_META := "furnace_feasted"

@export var duration: float = 6.0
@export var celerity: float = 60.0
@export var wards: float = 30.0
@export var might: float = 40.0
@export var speed_multiplier: float = 2.0
@export_range(0.0, 1.0, 0.01) var bite_share: float = 0.1


func can_use(caster: BattleUnit) -> bool:
	return _pick(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var mark := _pick(caster)
	if mark == null:
		return
	for status in mark.statuses.duplicate():
		if status is Marked and status.furnace_id == caster.get_instance_id():
			mark.remove_status(status)
	mark.add_status(Marked.new(caster))
	for status in caster.statuses.duplicate():
		if status is Frenzy:
			caster.remove_status(status)   # a fresh boost replaces the old one
	caster.add_status(Frenzy.new(self, mark))
	caster.target = mark
	caster.show_float_text("Feeding Frenzy", FurnacePassive.LIGHT)


## The enemy with the most Keepsakes, the closest of those on ties.
func _pick(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_count := -1
	var best_distance := 999999
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		var count := unit.keepsakes.size()
		var distance := caster.grid.get_distance(caster.cell, unit.cell)
		if count > best_count or (count == best_count and distance < best_distance):
			best = unit
			best_count = count
			best_distance = distance
	return best


## On Furnace while the boost lasts: the stats, the speed, the rush, and afterimages.
class Frenzy extends Status:
	var gambit: FeastGambit
	var mark   # untyped: may be freed
	var time_left: float
	var _speed_given := 0.0
	var _trail: Afterimages

	func _init(p_gambit: FeastGambit, p_mark: BattleUnit) -> void:
		gambit = p_gambit
		mark = p_mark
		time_left = p_gambit.duration

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return FurnacePassive.FurnaceBite.new(unit, gambit.bite_share)

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		match stat:
			Stats.Stat.CELERITY:
				return value + gambit.celerity
			Stats.Stat.MIGHT:
				return value + gambit.might
			Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD:
				return value + gambit.wards
		return value

	func on_applied(unit: BattleUnit) -> void:
		_speed_given = unit.move_speed * (gambit.speed_multiplier - 1.0)
		unit.move_speed += _speed_given
		if KeepsakeVfx.enabled():
			_trail = Afterimages.new()
			_trail.unit = unit
			_trail.z_index = 0
			unit.get_parent().add_child(_trail)
			_trail.global_position = Vector2.ZERO

	func on_removed(unit: BattleUnit) -> void:
		unit.move_speed -= _speed_given
		_speed_given = 0.0
		if is_instance_valid(_trail):
			_trail.stop()

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)
			return
		if is_instance_valid(mark) and mark.alive and mark.is_targetable() and unit.target != mark:
			unit.target = mark


## On the marked enemy: a rotating red crosshair. If Furnace gets a Takedown on it (its first
## such Takedown this combat), Furnace eats its rightmost item.
class Marked extends Status:
	var furnace   # untyped: may be freed
	var furnace_id: int
	var _sight: Crosshair

	func _init(p_furnace: BattleUnit) -> void:
		furnace = p_furnace
		furnace_id = p_furnace.get_instance_id()

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		unit.died.connect(_on_died)
		if KeepsakeVfx.enabled():
			_sight = Crosshair.new()
			_sight.z_index = 13
			unit.add_child(_sight)

	func on_removed(unit: BattleUnit) -> void:
		if unit.died.is_connected(_on_died):
			unit.died.disconnect(_on_died)
		if is_instance_valid(_sight):
			_sight.queue_free()

	func _on_died(dead: BattleUnit) -> void:
		if not is_instance_valid(furnace) or not furnace.alive or not dead.taken_down_by(furnace):   # a Takedown
			return
		if furnace.get_meta(FeastGambit.FEASTED_META, false) or dead.keepsakes.is_empty():
			return
		furnace.set_meta(FeastGambit.FEASTED_META, true)
		FurnacePassive.eat(furnace, dead, dead.keepsakes[-1])


class Crosshair extends Node2D:
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2(0, -6), _time * 1.5)
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 32, FurnacePassive.COLOR, 2.0, true)
		for i in 4:
			var dir := Vector2.from_angle(i * PI / 2.0)
			draw_line(dir * 12.0, dir * 22.0, FurnacePassive.COLOR, 2.0, true)
		draw_set_transform(Vector2.ZERO)


## Fading copies of Furnace's sprite along the way it rushes.
class Afterimages extends Node2D:
	const EVERY := 0.06
	const LIFE := 0.3
	var unit   # untyped
	var _ghosts: Array = []   # [position, age]
	var _timer := 0.0
	var _stopping := false

	func stop() -> void:
		_stopping = true

	func _process(delta: float) -> void:
		for ghost in _ghosts:
			ghost[1] += delta
		_ghosts = _ghosts.filter(func(g): return g[1] < LIFE)
		if not _stopping and is_instance_valid(unit) and unit.alive:
			_timer -= delta
			if _timer <= 0.0 and unit._moving:
				_timer = EVERY
				_ghosts.append([unit.global_position, 0.0])
		elif _ghosts.is_empty():
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(unit) or unit.sprite == null or unit.sprite.texture == null:
			return
		var texture: Texture2D = unit.sprite.texture
		var size: Vector2 = texture.get_size() * unit.sprite.global_scale
		for ghost in _ghosts:
			var alpha: float = 0.35 * (1.0 - ghost[1] / LIFE)
			var at: Vector2 = ghost[0] + unit.sprite.position - size / 2.0
			draw_texture_rect(texture, Rect2(at, size), false, Color(1.0, 0.55, 0.65, alpha))

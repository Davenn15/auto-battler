class_name NearbyEnemyStatEffect
extends Passive
## An Ascension effect (Immovable): enemies within Radius Cells of the unit have Amount less
## of Stat while they stay that close. Rechecked a few times a second; wears off a moment
## after they leave. Weaker on enemies that resist debuffs.
## Shown as a faint ring of Color around the unit (out to Radius Cells) and, on each enemy it
## slows, sinking chevrons and a shadow at its feet. A Color with no alpha shows nothing.

@export var stat: Stats.Stat = Stats.Stat.CELERITY
## Taken off the stat (20 = -20).
@export var amount: float = 20.0
@export var radius_cells: int = 2
@export var color: Color = Color("61adad")   # Balmede's teal


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(AuraSource.new(self))


## On the unit: finds the enemies in range and refreshes their debuff.
class AuraSource extends Status:
	const RECHECK := 0.2
	var effect: NearbyEnemyStatEffect
	var _timer := 0.0

	func _init(p_effect: NearbyEnemyStatEffect) -> void:
		effect = p_effect

	var _ring: Node2D

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if KeepsakeVfx.enabled() and effect.color.a > 0.0 and unit.grid != null:
			_ring = AuraRing.new()
			_ring.unit = unit
			_ring.color = effect.color
			_ring.radius = (effect.radius_cells + 0.5) * unit.grid.hex_size * BattleGrid.SQRT3
			KeepsakeVfx._ground(unit).add_child(_ring)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_ring):
			_ring.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive:
			return
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy != null and enemy.alive and enemy.team != unit.team \
					and unit.grid.get_distance(unit.cell, enemy.cell) <= effect.radius_cells:
				AuraDebuff.refresh_on(enemy, unit.get_instance_id(), effect)


## On an enemy near the source: the stat cut, gone a moment after its last refresh.
## One per source, so two sources stack.
class AuraDebuff extends Status:
	const LINGER := 0.3
	var source_id: int
	var effect: NearbyEnemyStatEffect
	var _left := LINGER
	var _strength := 1.0

	static func refresh_on(enemy: BattleUnit, p_source_id: int, p_effect: NearbyEnemyStatEffect) -> void:
		for status in enemy.statuses:
			if status is AuraDebuff and status.source_id == p_source_id:
				status._left = LINGER
				return
		var debuff := AuraDebuff.new()
		debuff.source_id = p_source_id
		debuff.effect = p_effect
		enemy.add_status(debuff)

	var _marks: Node2D

	func on_applied(unit: BattleUnit) -> void:
		_strength = unit.debuff_strength()
		if KeepsakeVfx.enabled() and effect.color.a > 0.0:
			_marks = SlowMarks.new()
			_marks.color = effect.color
			unit.add_child(_marks)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_marks):
			_marks.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		_left -= delta
		if _left <= 0.0:
			unit.remove_status(self)

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == effect.stat:
			return value - effect.amount * _strength
		return value


## The aura's reach: a faint ring on the ground around the unit, following it. Gone with it.
class AuraRing extends Node2D:
	var unit: BattleUnit
	var color: Color
	var radius := 60.0

	func _process(_delta: float) -> void:
		if not is_instance_valid(unit) or not unit.alive:
			queue_free()
			return
		global_position = unit.global_position
		queue_redraw()

	func _draw() -> void:
		draw_circle(Vector2.ZERO, radius, Color(color, 0.07))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(color, 0.35), 1.0, true)


## On a slowed enemy: a soft shadow at its feet and two chevrons sinking below it, over and over.
class SlowMarks extends Node2D:
	const FEET := 10.0   # pixels below the unit's centre
	var color: Color
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		var shadow := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			shadow.append(Vector2(cos(a) * 11.0, FEET + sin(a) * 3.5))
		draw_colored_polygon(shadow, Color(color, 0.25))
		for i in 2:
			var o := fmod(_time * 0.8 + i * 0.5, 1.0)
			var y := FEET + 3.0 + o * 9.0
			var points := PackedVector2Array([Vector2(-5, y), Vector2(0, y + 4), Vector2(5, y)])
			draw_polyline(points, Color(color, 0.9 * (1.0 - o)), 2.0, true)

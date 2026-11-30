class_name MagmaticEffect
extends Passive
## An Ascension effect (Geomond, Magmatic): the first area his Gambit strikes each time he
## plays it (the slam's line; Rock Armor's first wave) leaves a Magma pool for Duration
## seconds that deals Damage + Insight Scaling x Insight Insight damage per second to
## enemies standing in it (Insight Ward reduces it).

@export var damage: float = 20.0
@export var insight_scaling: float = 0.15
@export var duration: float = 3.0

const TICK := 0.5


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(MagmaticStatus.new(self))


class MagmaticStatus extends Status:
	var effect: MagmaticEffect
	var _armed := false

	func _init(p_effect: MagmaticEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(_unit: BattleUnit) -> void:
		_armed = true

	func on_gambit_area(unit: BattleUnit, cells: Array[Vector2i]) -> void:
		if not _armed or cells.is_empty():
			return
		_armed = false
		var pool := MagmaPool.new()
		pool.source = unit
		pool.source_id = unit.get_instance_id()
		pool.grid = unit.grid
		pool.team = unit.team
		pool.cells = cells
		pool.dps = Stats.scaled(effect.damage, effect.insight_scaling, unit.get_stat(Stats.Stat.INSIGHT))
		pool.time_left = effect.duration
		pool.z_index = -1   # on the ground, under the units
		unit.get_parent().add_child(pool)


## The pool: lava glow over its cells with embers rising, hurting enemies on them.
class MagmaPool extends Node2D:
	var source   # untyped: may be freed (the damage is still credited by id)
	var source_id: int
	var grid: BattleGrid
	var team: int
	var cells: Array[Vector2i] = []
	var dps: float
	var time_left: float
	var _tick := 0.0
	var _time := 0.0

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(grid):
			queue_free()
			return
		time_left -= delta
		_tick += delta
		if _tick >= MagmaticEffect.TICK:
			_tick -= MagmaticEffect.TICK
			_burn(dps * MagmaticEffect.TICK)
		if time_left <= 0.0:
			queue_free()

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _burn(amount: float) -> void:
		for node in get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or not enemy.alive or enemy.team == team or not cells.has(enemy.cell):
				continue
			var dealt := enemy.take_damage(BattleUnit.damage_bonus(source_id, enemy, amount), 0, Stats.DamageType.INSIGHT, false, null, false)
			enemy.add_running_damage("magma", dealt, Color(1.0, 0.45, 0.15))
			get_tree().call_group("damage_tracker", "record_damage", source_id, dealt, true, self)

	func _draw() -> void:
		if not KeepsakeVfx.enabled():
			return
		var fade := clampf(time_left / 0.4, 0.0, 1.0)
		var glow := 0.3 + 0.12 * sin(_time * 3.0)
		for i in cells.size():
			var corners := grid.hex_corners_world(cells[i])
			var local := PackedVector2Array()
			for p in corners:
				local.append(to_local(p))
			draw_colored_polygon(local, Color(1.0, 0.36, 0.12, glow * fade))
			var centre := to_local(grid.cell_to_world(cells[i]))
			for e in 2:   # embers drifting up
				var k := fmod(_time * 0.7 + i * 0.37 + e * 0.5, 1.0)
				draw_circle(centre + Vector2(-6.0 + e * 10.0, -k * 26.0), 1.6, Color(1.0, 0.78, 0.35, (1.0 - k) * fade))

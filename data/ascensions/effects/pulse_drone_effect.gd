class_name PulseDroneEffect
extends Passive
## Controller's hero Ascension: the first time each combat it drops below Health Trigger of its
## max health, it launches a pulse drone that flies over the spot catching the most enemies
## and detonates: every enemy within Radius Cells is stunned for Stun seconds, and every
## ally there gains a Shield of Shield for Shield Duration seconds.

@export var health_trigger: float = 0.5
@export var radius_cells: int = 2
@export var stun: float = 1.0
@export var shield: float = 150.0
@export var shield_duration: float = 4.0

const SPEED := 260.0


func on_battle_start(unit: BattleUnit) -> void:
	var status := WatchStatus.new()
	status.effect = self
	unit.add_status(status)
	unit.set_health_marker("pulse_drone", health_trigger, CtrlDrones.COLOR)   # fades once it launches


class WatchStatus extends Status:
	var effect: PulseDroneEffect
	var used := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if used or not unit.alive or not unit.active or unit.max_health <= 0.0:
			return
		if unit.health / unit.max_health >= effect.health_trigger:
			return
		used = true
		unit.clear_health_marker("pulse_drone")
		var spot: Variant = _best_spot(unit)
		if spot == null:
			return
		var drone := PulseDrone.new()
		drone.effect = effect
		drone.owner_id = unit.get_instance_id()
		drone.team = unit.team
		drone.grid = unit.grid
		drone.target_cell = spot
		unit.get_parent().add_child(drone)
		drone.global_position = unit.global_position
		unit.show_float_text("Pulse Drone", CtrlDrones.LIGHT)

	## The enemy cell whose blast would catch the most enemies (nearest to Controller on ties),
	## or null if there are no enemies.
	func _best_spot(unit: BattleUnit) -> Variant:
		var enemies: Array = []
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other != null and other.alive and other.team != unit.team:
				enemies.append(other)
		var best: Variant = null
		var best_count := -1
		var best_distance := 0
		for center in enemies:
			var count := 0
			for other in enemies:
				if unit.grid.get_distance(center.cell, other.cell) <= effect.radius_cells:
					count += 1
			var distance: int = unit.grid.get_distance(unit.cell, center.cell)
			if count > best_count or (count == best_count and distance < best_distance):
				best = center.cell
				best_count = count
				best_distance = distance
		return best


## The drone (a small quad-rotor in Controller's orange): flies to its spot, hovers there
## charging up for Charge Time (its core brightens, a ring closes in on it), then bursts in
## two shockwave rings that rush out over the ground.
class PulseDrone extends Node2D:
	const CHARGE_TIME := 0.6
	const RING_TIME := 0.5     # each ring's spread
	const RING_DELAY := 0.18   # the second ring follows the first
	const BODY := Color(0.16, 0.16, 0.18)
	var effect: PulseDroneEffect
	var owner_id := 0
	var team := 0
	var grid: BattleGrid
	var target_cell := Vector2i.ZERO
	var _time := 0.0
	var _charge := -1.0   # >= 0 once it has arrived: how long it has been charging
	var _burst := -1.0    # >= 0 once it has burst: the rings' age

	func _ready() -> void:
		z_index = 20

	func _physics_process(delta: float) -> void:
		if _burst >= 0.0:
			return
		if _charge >= 0.0:
			_charge += delta
			if _charge >= CHARGE_TIME:
				_detonate()
			return
		var goal := grid.cell_to_world(target_cell) + Vector2(0, -18)
		var to_goal := goal - global_position
		var step := PulseDroneEffect.SPEED * delta
		if to_goal.length() <= step:
			global_position = goal
			_charge = 0.0
		else:
			global_position += to_goal.normalized() * step

	func _detonate() -> void:
		_burst = 0.0
		var source := instance_from_id(owner_id) as BattleUnit if is_instance_id_valid(owner_id) else null
		for node in get_tree().get_nodes_in_group("units"):
			var unit := node as BattleUnit
			if unit == null or not unit.alive or grid.get_distance(target_cell, unit.cell) > effect.radius_cells:
				continue
			if unit.team == team:
				unit.add_shield(effect.shield, effect.shield_duration, owner_id, false, false, self)
			else:
				unit.stun(effect.stun, source)

	func _process(delta: float) -> void:
		_time += delta
		if _burst >= 0.0:
			_burst += delta
			if _burst >= RING_DELAY + RING_TIME:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		if _burst >= 0.0:
			# Two shockwave rings, flat on the ground under the drone, rushing out to the
			# edge of the blast.
			var reach := (effect.radius_cells + 0.5) * grid.cell_spacing()
			draw_set_transform(Vector2(0, 18), 0.0, Vector2(1.0, 0.55))
			for ring in [[0.0, 3.0], [RING_DELAY, 2.0]]:
				var t: float = (_burst - ring[0]) / RING_TIME
				if t <= 0.0 or t >= 1.0:
					continue
				draw_circle(Vector2.ZERO, reach * t, Color(CtrlDrones.COLOR, 0.16 * (1.0 - t)))
				draw_arc(Vector2.ZERO, reach * t, 0.0, TAU, 48, Color(CtrlDrones.LIGHT, 0.9 * (1.0 - t)), ring[1], true)
			draw_set_transform(Vector2.ZERO)
			return
		var charge := clampf(_charge / CHARGE_TIME, 0.0, 1.0) if _charge >= 0.0 else 0.0
		var bob := Vector2(0, sin(_time * 8.0) * 1.2) if _charge >= 0.0 else Vector2.ZERO   # hovering
		# The body, with four rotors spinning at its corners.
		draw_rect(Rect2(bob + Vector2(-6, -4), Vector2(12, 8)), BODY)
		draw_rect(Rect2(bob + Vector2(-6, -4), Vector2(12, 8)), CtrlDrones.COLOR, false, 1.0)
		var blade := Vector2(cos(_time * 30.0) * 4.0, sin(_time * 30.0) * 1.5)
		for hub in [Vector2(-8, -6), Vector2(8, -6), Vector2(-8, 6), Vector2(8, 6)]:
			draw_line(bob + hub - blade, bob + hub + blade, Color(CtrlDrones.LIGHT, 0.8), 1.5, true)
		# Its core, brightening as it charges, and a ring closing in on it.
		draw_circle(bob, 2.0 + charge * 2.0, Color(1.0, 0.78, 0.47, 0.5 + 0.5 * charge))
		if charge > 0.0:
			draw_arc(bob, 14.0 * (1.0 - charge) + 3.0, 0.0, TAU, 24, Color(CtrlDrones.LIGHT, charge * 0.6), 1.0, true)

class_name FirewallZoneGambit
extends Gambit
## Firewall B: creates a firewall zone lasting Duration seconds on the cell of the enemy that
## has dealt the most damage this combat (the nearest enemy if none has dealt any yet).
## Whenever an enemy standing in one of Firewall's zones deals damage, Firewall gains
## Shield Share of it as shield, lasting until it breaks. An enemy standing in two zones
## still feeds it only once.
##   B1: Zones 2: a second zone, on the second most damaging enemy.
##   B2: Permanent: zones last the rest of combat.

@export var zones: int = 1
@export var radius_cells: int = 0
@export_range(0.0, 1.0, 0.05) var shield_share: float = 0.5
## Seconds a zone lasts. (Named `duration` so effects that lengthen a Gambit's duration
## lengthen it.)
@export var duration: float = 8.0
## B2: zones last the rest of combat instead.
@export var permanent: bool = false


func can_use(caster: BattleUnit) -> bool:
	return not _ranked_enemies(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var ranked := _ranked_enemies(caster)
	if ranked.is_empty():
		return
	var feed := ZoneFeed.on(caster)
	feed.share = shield_share
	for i in mini(zones, ranked.size()):
		var zone := Zone.new()
		zone.grid = caster.grid
		zone.center = ranked[i].cell
		zone.radius_cells = radius_cells
		zone.life = -1.0 if permanent else duration
		zone.z_index = -1
		caster.get_parent().add_child(zone)
		zone.global_position = caster.grid.cell_to_world(zone.center)
		feed.zones.append(zone)
	caster.show_float_text("Firewall Zone", FirewallPassive.LIGHT)


## Living enemies, most damage dealt first; with nobody having dealt any, nearest first.
func _ranked_enemies(caster: BattleUnit) -> Array[BattleUnit]:
	var enemies: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable():
			enemies.append(unit)
	var anyone := enemies.any(func(e): return e.damage_dealt > 0.0)
	if anyone:
		enemies.sort_custom(func(a, b): return a.damage_dealt > b.damage_dealt)
	else:
		enemies.sort_custom(func(a, b): return caster.grid.get_distance(caster.cell, a.cell) < caster.grid.get_distance(caster.cell, b.cell))
	return enemies


## On Firewall (once it has zones): its zones, the shield they feed, and a listener on
## the battle's damage reports.
class ZoneFeed extends Status:
	var zones: Array = []
	var share := 0.3
	var shield := 0.0
	var _listener: Listener
	var _glint := 0.0

	static func on(unit: BattleUnit) -> ZoneFeed:
		for status in unit.statuses:
			if status is ZoneFeed:
				return status
		var feed := ZoneFeed.new()
		unit.add_status(feed)
		unit.place_own_shield(feed)
		return feed

	## Lasts the rest of combat, even though a Gambit made it.
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func is_own_shield(_unit: BattleUnit) -> bool:
		return true

	func get_shield(_unit: BattleUnit) -> float:
		return shield

	func modify_incoming_damage(_unit: BattleUnit, damage: float) -> float:
		var absorbed := minf(shield, damage)
		shield -= absorbed
		return damage - absorbed

	func on_applied(unit: BattleUnit) -> void:
		_listener = Listener.new()
		_listener.feed = self
		_listener.firewall = unit
		unit.get_parent().add_child(_listener)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_listener):
			_listener.queue_free()

	func tick(_unit: BattleUnit, delta: float) -> void:
		_glint = maxf(_glint - delta, 0.0)

	## An enemy in a zone dealt `amount`: shield for Firewall, with a pulse and a glint.
	func feed_from(unit: BattleUnit, source: BattleUnit, amount: float) -> void:
		var inside: Array = []
		for zone in zones:
			if is_instance_valid(zone) and zone.covers(source.cell):
				inside.append(zone)
		if inside.is_empty():
			return
		var gained := amount * share
		for status in unit.statuses:
			gained = status.modify_shield_received(unit, gained)
		if gained <= 0.0:
			return
		shield += gained
		unit.get_tree().call_group("damage_tracker", "record_shielding", unit.get_instance_id(), gained, self)
		if KeepsakeVfx.enabled():
			for zone in inside:
				zone.pulse()
			if _glint <= 0.0:
				_glint = 0.3
				var glint := Glint.new()
				glint.z_index = 3
				unit.add_child(glint)


## Hears every damage report in the battle (it's in the "damage_tracker" group).
class Listener extends Node:
	var feed: ZoneFeed
	var firewall   # untyped: may be freed

	func _ready() -> void:
		add_to_group("damage_tracker")

	func _physics_process(_delta: float) -> void:
		var manager := get_tree().get_first_node_in_group("battle_manager") as BattleManager
		if manager == null or manager.phase != BattleManager.Phase.COMBAT:
			queue_free()

	func record_damage(unit_id: int, amount: float, _lifesteal: bool = true, _source = null) -> void:
		if amount <= 0.0 or not is_instance_valid(firewall) or not firewall.alive or unit_id == 0:
			return
		var source := instance_from_id(unit_id) as BattleUnit
		if source == null or not source.alive or source.team == firewall.team:
			return
		feed.feed_from(firewall, source, amount)

	func record_taken(_unit_id: int, _amount: float, _damage_type: int) -> void:
		pass

	func record_healing(_unit_id: int, _amount: float, _source = null) -> void:
		pass

	func record_shielding(_unit_id: int, _amount: float, _source = null) -> void:
		pass


## A firewall zone on the ground: its cells in a pale blue scanning grid, pulsing when it
## feeds Firewall. Lasts its life in seconds (or the rest of combat when that's negative),
## even if Firewall dies, fading out over its last half second.
class Zone extends Node2D:
	const FADE := 0.5
	var grid: BattleGrid
	var center := Vector2i.ZERO
	var radius_cells := 0
	var life := -1.0
	var _time := 0.0
	var _pulse := 0.0
	var _cells: Array = []

	func covers(cell: Vector2i) -> bool:
		return grid.get_distance(center, cell) <= radius_cells

	func pulse() -> void:
		_pulse = 1.0

	func _ready() -> void:
		for cell in grid.all_cells():
			if covers(cell):
				_cells.append(cell)

	func _process(delta: float) -> void:
		_time += delta
		_pulse = maxf(_pulse - delta * 3.0, 0.0)
		queue_redraw()

	## Gone once its time is up or the fight is over.
	func _physics_process(delta: float) -> void:
		var manager := get_tree().get_first_node_in_group("battle_manager") as BattleManager
		if manager == null or manager.phase != BattleManager.Phase.COMBAT:
			queue_free()
			return
		if life >= 0.0:
			life -= delta
			modulate.a = clampf(life / FADE, 0.0, 1.0)
			if life <= 0.0:
				queue_free()

	func _draw() -> void:
		for cell in _cells:
			var hexagon := PackedVector2Array()
			for corner in grid.hex_corners_world(cell):
				hexagon.append(to_local(corner))
			draw_colored_polygon(hexagon, Color(FirewallPassive.COLOR, 0.13 + 0.25 * _pulse))
			var middle := to_local(grid.cell_to_world(cell))
			var size := grid.cell_spacing() * 0.45
			for i in 5:
				var x := middle.x - size + i * size * 0.5
				draw_line(Vector2(x, middle.y - size * 0.8), Vector2(x, middle.y + size * 0.8), Color(FirewallPassive.COLOR, 0.35), 1.0)
			var scan := middle.y - size * 0.8 + fposmod(_time * 20.0, size * 1.6)
			draw_line(Vector2(middle.x - size, scan), Vector2(middle.x + size, scan), Color(FirewallPassive.LIGHT, 0.8), 1.5)
			hexagon.append(hexagon[0])
			draw_polyline(hexagon, Color(FirewallPassive.COLOR, 0.8), 1.5, true)


## A quick blue glint ring on Firewall as a zone feeds it.
class Glint extends Node2D:
	const TIME := 0.35
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _age / TIME
		draw_arc(Vector2(0, -6), 16.0 + 8.0 * t, 0.0, TAU, 28, Color(FirewallPassive.COLOR, 1.0 - t), 2.0, true)

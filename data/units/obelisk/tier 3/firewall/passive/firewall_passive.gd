class_name FirewallPassive
extends Passive
## Firewall's passive: it starts combat with a Start Shield shield (lasting until it
## breaks). While Firewall has any shield, it takes Share of the damage dealt to each ally
## within Range Cells (no limit with A, FirewallReachPassive), before that ally's own
## shields. The share it takes goes through Firewall's own shields and statuses.

## Firewall's pale steel blue, from its sprite's face, and a bright near-white blue.
const COLOR := Color("7fb2ff")
const LIGHT := Color("d6e6ff")
## Its B zones' burning orange.
const ZONE_COLOR := Color("ff5a2a")

@export var start_shield: float = 500.0
@export_range(0.0, 1.0, 0.05) var share: float = 0.3
@export var range_cells: int = 3


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(GuardSource.new(self))
	if unit.is_inside_tree():
		unit.add_shield(start_shield, INF, unit.get_instance_id(), false, false, self)


static func of(unit: BattleUnit) -> GuardSource:
	for status in unit.statuses:
		if status is GuardSource:
			return status
	return null


## On Firewall: puts a Guard on every ally (summons too, as they arrive), and draws its
## code dome and range ring while it's shielded.
class GuardSource extends Status:
	const RECHECK := 0.25
	var passive: FirewallPassive
	var _recheck := 0.0
	var _dome: Dome
	var _ring: RangeRing

	func _init(p_passive: FirewallPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled():
			return
		_dome = Dome.new()
		_dome.z_index = 2
		unit.add_child(_dome)
		_ring = RangeRing.new()
		_ring.z_index = -1
		unit.add_child(_ring)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_dome):
			_dome.queue_free()
		if is_instance_valid(_ring):
			_ring.queue_free()

	## True if Firewall's reach covers `ally` right now.
	func covers(unit: BattleUnit, ally: BattleUnit) -> bool:
		if unlimited(unit):
			return true
		return unit.grid.get_distance(unit.cell, ally.cell) <= passive.range_cells

	func unlimited(unit: BattleUnit) -> bool:
		return unit.statuses.any(func(s): return s is FirewallReachPassive.Reach)

	func tick(unit: BattleUnit, delta: float) -> void:
		var shielded := unit.alive and unit.get_shield() > 0.0
		if is_instance_valid(_dome):
			_dome.visible = shielded
		if is_instance_valid(_ring):
			_ring.visible = shielded and not unlimited(unit)
			_ring.radius = (passive.range_cells + 0.5) * unit.grid.cell_spacing()
		if not unit.active:
			return
		_recheck -= delta
		if _recheck > 0.0:
			return
		_recheck = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally == null or ally == unit or not ally.alive or ally.team != unit.team:
				continue
			if not ally.statuses.any(func(s): return s is Guard and s.firewall == unit):
				var guard := Guard.new(unit, passive.share)
				ally.add_status(guard)
				ally.move_status_to_front(guard)   # before the ally's own shields


## On an ally: Firewall takes its share of each hit while Firewall is shielded and in reach.
class Guard extends Status:
	## True while a Guard is passing damage on, so two Firewalls can't bounce it forever.
	static var passing := false
	var firewall   # untyped: may be freed
	var share: float

	func _init(p_firewall: BattleUnit, p_share: float) -> void:
		firewall = p_firewall
		share = p_share

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_incoming_damage(unit: BattleUnit, damage: float) -> float:
		if passing or damage <= 0.0 or not is_instance_valid(firewall) or not firewall.alive:
			return damage
		var source := FirewallPassive.of(firewall)
		if source == null or firewall.get_shield() <= 0.0 or not source.covers(firewall, unit):
			return damage
		var taken := damage * share
		passing = true
		firewall.take_warded_damage(taken, false, unit.incoming_damage_type)
		passing = false
		return damage - taken

	func tick(unit: BattleUnit, _delta: float) -> void:
		if not is_instance_valid(firewall) or not firewall.alive:
			unit.remove_status(self)


## The code dome over Firewall while it's shielded: a pale blue bubble with rows of 0s and
## 1s scrolling across it.
class Dome extends Node2D:
	const RADIUS := 22.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if visible:
			queue_redraw()

	func _draw() -> void:
		var center := Vector2(0, -6)
		draw_circle(center, RADIUS, Color(FirewallPassive.COLOR, 0.12))
		var font := ThemeDB.fallback_font
		var scroll := fposmod(_time * 15.0, 10.0)
		for row in 6:
			var y := -RADIUS + 6.0 + row * 7.0
			var half := sqrt(maxf(RADIUS * RADIUS - y * y, 0.0)) - 3.0
			var x := -half - scroll + (5.0 if row % 2 == 1 else 0.0)
			var k := row
			while x < half - 3.0:
				if x > -half:
					draw_string(font, center + Vector2(x, y + 3.0), "1" if (k % 3) != 1 else "0",
							HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(FirewallPassive.LIGHT, 0.45))
				x += 5.0
				k += 1
		draw_arc(center, RADIUS, 0.0, TAU, 32, Color(FirewallPassive.COLOR, 0.8), 1.5, true)


## A faint dashed ring showing how far its passive reaches, while it's shielded.
class RangeRing extends Node2D:
	var radius := 100.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if visible:
			queue_redraw()

	func _draw() -> void:
		var alpha := 0.16 + 0.06 * sin(_time * 2.0)
		var dashes := 48
		for i in dashes:
			if i % 2 == 0:
				draw_arc(Vector2.ZERO, radius, TAU * i / dashes, TAU * (i + 1) / dashes, 3, Color(FirewallPassive.COLOR, alpha), 1.5, true)

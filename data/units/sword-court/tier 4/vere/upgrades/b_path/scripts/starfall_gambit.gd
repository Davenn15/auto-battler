class_name StarfallGambit
extends Gambit
## Vere B: gains Ward Bonus Celerity Ward and Insight Ward and channels Starfall for Channel
## Time seconds over the circle (Radius Cells, centred within Cast Range Cells) with the most
## enemies, rooted and not attacking; it can't be interrupted. Every Star Interval seconds a
## star appears over a random enemy in the circle. When the channel ends the stars drop one
## after another (Drop Interval apart), each an attack from Vere on its enemy (a star whose
## enemy has died falls on another enemy in the circle; with none left it fizzles). The
## stars give her no Charge, so she can't recast straight away.

const CIRCLE_COLOR := Color(0.65, 0.75, 1.0, 0.7)   # starlight

@export var cast_range_cells: int = 5
@export var radius_cells: int = 2
@export var channel_time: float = 3.0
@export var star_interval: float = 0.25
@export var drop_interval: float = 0.15
@export var ward_bonus: float = 60.0


## Only casts if some circle would have an enemy in it.
func can_use(caster: BattleUnit) -> bool:
	return _best_center(caster)["count"] > 0


func execute(caster: BattleUnit) -> void:
	if not _alive(caster):
		return
	var spot := _best_center(caster)
	if spot["count"] == 0:
		return
	var center: Vector2i = spot["cell"]
	var circle := _draw_circle(caster, center)
	var wards := ChannelWards.new(ward_bonus)
	caster.add_status(wards)
	var glow := VereStarFx.glow(caster)
	var stars: Array = []   # [star node or null, enemy]
	var nodes: Array = []
	var lines := VereStarFx.constellation(caster.get_tree().current_scene, nodes)
	var count := int(round(channel_time / star_interval))
	for i in count:
		if not _alive(caster) or not caster.active:
			break
		caster.lock_for(channel_time - i * star_interval + 0.05)   # rooted, not attacking
		var inside := _enemies_in_circle(caster, center)
		if not inside.is_empty():
			var enemy: BattleUnit = CombatRng.pick(inside)
			var node := VereStarFx.hang(enemy)
			stars.append([node, enemy])
			if node != null:
				nodes.append(node)
		await caster.get_tree().create_timer(star_interval, true, true).timeout
	if is_instance_valid(caster):
		caster.remove_status(wards)
	if is_instance_valid(glow):
		glow.queue_free()
	if is_instance_valid(lines):
		lines.queue_free()
	# The drops, one after another.
	for entry in stars:
		var node = entry[0]
		var enemy = entry[1]
		if not _alive(caster) or not caster.active:
			VereStarFx.fizzle(node)
			continue
		if not _alive(enemy):
			var inside := _enemies_in_circle(caster, center)
			enemy = CombatRng.pick(inside) if not inside.is_empty() else null
		if enemy == null:
			VereStarFx.fizzle(node)
			continue
		VereStarFx.fall(node, enemy)
		var no_charge := NoStarCharge.new()
		caster.add_status(no_charge)
		caster.attack_now(enemy)
		caster.remove_status(no_charge)
		if not _alive(caster):
			continue   # the rest fizzle on the next pass
		await caster.get_tree().create_timer(drop_interval, true, true).timeout
	_fade(circle)


## The enemy cell, within cast range, that has the most enemies within the circle's
## radius. Ties go to the nearest. Returns {"cell": Vector2i, "count": enemies inside}.
func _best_center(caster: BattleUnit) -> Dictionary:
	var grid := caster.grid
	var enemies := _living_enemies(caster)
	var best := {"cell": caster.cell, "count": 0}
	var best_dist := INF
	for candidate in enemies:
		var dist := grid.get_distance(caster.cell, candidate.cell)
		if dist > cast_range_cells:
			continue
		var count := enemies.filter(func(e): return grid.get_distance(candidate.cell, e.cell) <= radius_cells).size()
		if count > best["count"] or (count == best["count"] and dist < best_dist):
			best = {"cell": candidate.cell, "count": count}
			best_dist = dist
	return best


func _enemies_in_circle(caster: BattleUnit, center: Vector2i) -> Array[BattleUnit]:
	return _living_enemies(caster).filter(
			func(e): return caster.grid.get_distance(center, e.cell) <= radius_cells)


func _living_enemies(caster: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	if not caster.is_inside_tree():
		return result
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and caster._is_valid_target(unit):
			result.append(unit)
	return result


## A starlit ring on the ground marking the circle.
func _draw_circle(caster: BattleUnit, center: Vector2i) -> Line2D:
	if not KeepsakeVfx.enabled():
		return null
	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = CIRCLE_COLOR
	ring.z_index = -1   # on the ground, under the units
	var r := (radius_cells + 0.5) * caster.grid.cell_spacing()
	var points := PackedVector2Array()
	for i in 33:   # 32 segments, closing back on the first point
		points.append(Vector2.from_angle(TAU * i / 32.0) * r)
	ring.points = points
	caster.get_tree().current_scene.add_child(ring)
	ring.global_position = caster.grid.cell_to_world(center)
	return ring


func _fade(ring) -> void:   # untyped: the ring may already be gone if the battle was cleared
	if not is_instance_valid(ring):
		return
	var tween: Tween = ring.create_tween()
	tween.tween_property(ring, "modulate:a", 0.0, 0.4)
	tween.tween_callback(ring.queue_free)


## Untyped on purpose: the unit may have been freed by the time this is called. Off the
## board counts as gone too (new teams rolled mid-channel): it has no tree to wait on.
func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive and unit.is_inside_tree()


## On her only while a star strikes: that attack gives her no Charge.
class NoStarCharge extends Status:
	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_own_attack_charge(_unit: BattleUnit, _amount: float) -> float:
		return 0.0


## Her Celerity Ward and Insight Ward bonus while she channels.
class ChannelWards extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.CELERITY_WARD or stat == Stats.Stat.INSIGHT_WARD:
			return value + amount
		return value

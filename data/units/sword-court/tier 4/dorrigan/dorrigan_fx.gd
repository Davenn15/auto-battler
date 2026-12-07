class_name DorriganFx
extends RefCounted
## Dorrigan's shared pieces: her turquoise, the damage her blades deal, and the pictures:
##   - SoulBlade: a thin turquoise blade streaking to its enemy (Torrent, A2, the Lodge throw)
##   - LodgedBlade: her pureblade stuck glowing in an enemy (First Gambit)
##   - SoulOrb: the glowing turquoise orb, by her side (Torrent) or orbiting an ally (B)
##   - HoverBlade: the pureblade hanging over the orbed ally's head, then sinking (B)

const COLOR := Color("2fe0d0")          # bright turquoise
const LIGHT := Color("bafff6")
const GLOW := Color(0.18, 0.88, 0.82, 0.35)


## Deals `amount` of `type` damage from `caster` to `target`, credited to `source` on the
## damage meter. Gambit damage (`gambit`) can Wrack as Gambit damage and tells the caster's
## statuses (BattleUnit.gambit_damage_dealt). Returns what landed.
static func strike(caster, target: BattleUnit, amount: float, type: int, source, gambit := true) -> float:
	if not is_instance_valid(target) or not target.alive:
		return 0.0
	var unit := caster as BattleUnit if is_instance_valid(caster) else null
	var wrack := 0
	if unit != null and gambit:
		wrack = unit.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
		amount *= unit.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	if gambit:
		BattleUnit.gambit_hit_next(unit, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(BattleUnit.damage_bonus(unit, target, amount), wrack, type)
	if unit != null:
		if gambit:
			BattleUnit.gambit_damage_dealt(unit, target, dealt)
		unit.get_tree().call_group("damage_tracker", "record_damage", unit.get_credit_id(), dealt, true, source)
	return dealt


## The unit's body, local to it: {x: width, y: foot line, z: height}.
static func body_of(unit: BattleUnit) -> Vector3:
	var foot := unit.sprite_foot()
	var height := 40.0
	if unit.sprite != null and unit.sprite.texture != null:
		height = unit.sprite.texture.get_height() * absf(unit.rest_sprite_scale().y)
	return Vector3(foot.x, foot.y, height)


## Fires a soul blade from `from` (world) at `target`; `on_land` (target) runs when it arrives.
## `launch_dir` (if given) is the way it sets off; it then curves round onto its enemy.
static func fire_blade(caster: BattleUnit, from: Vector2, target: BattleUnit, on_land: Callable,
		delay := 0.0, big := false, launch_dir := Vector2.ZERO) -> SoulBlade:
	var blade := SoulBlade.new()
	blade.caster_id = caster.get_instance_id()
	blade.target = target
	blade.on_land = on_land
	blade.delay = delay
	blade.big = big
	if launch_dir != Vector2.ZERO:
		blade.curving = true
		blade._dir = launch_dir.normalized()
	blade.z_index = 12
	caster.get_tree().current_scene.add_child(blade)
	blade.global_position = from
	blade.last_pos = target.global_position
	return blade


## Her pureblade hurtling out of `dead` (the lodged enemy, just killed) into its nearest
## living ally, where it lodges again (no damage). If that one dies first it carries on to
## the nearest ally of that one. Soul blades whose enemy dies meanwhile trail it, then strike
## the enemy it lodges in. With no ally left it's gone.
static func jump_pureblade(caster: BattleUnit, dead: BattleUnit, lodge: Callable) -> void:
	var tracker := DorriganTracker.find(caster)
	var next := nearest_ally_of(dead)
	if tracker == null or next == null:
		return
	tracker.lodged = next   # not lodged until it lands (Torrent waits meanwhile)
	var land := func(enemy: BattleUnit) -> void:
		lodge.call(enemy)
	var blade := fire_blade(caster, dead.global_position + Vector2(0, -14), next, land, 0.0, true)
	blade.curving = true
	blade._dir = Vector2.UP   # hurled up out of the body, then arcing down
	blade.retarget = func(gone) -> BattleUnit:   # untyped: may be freed
		var t := DorriganTracker.find(caster)
		var after := nearest_ally_of(gone) if is_instance_valid(gone) else null
		if t != null:
			t.lodged = after
		return after
	tracker.jumping = blade


## The living unit on `unit`'s team nearest it (not itself), or null.
static func nearest_ally_of(unit: BattleUnit) -> BattleUnit:
	if not is_instance_valid(unit) or not unit.is_inside_tree():
		return null
	var best: BattleUnit = null
	var best_dist := INF
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other == null or other == unit or not other.alive or not other.active or other.team != unit.team:
			continue
		var dist := other.global_position.distance_squared_to(unit.global_position)
		if dist < best_dist:
			best = other
			best_dist = dist
	return best


## The middle of the soul orb she holds, in her sprite's texture pixels (assets/dorrigan.png).
const ORB_PIXEL := Vector2(6.5, 20.0)


## Where her held orb is on her sprite (world), the blades' starting point when it isn't
## orbiting. Follows the sprite's bob, scale and knock-ups.
static func orb_point(caster: BattleUnit) -> Vector2:
	var sprite := caster.sprite
	if sprite != null and sprite.texture != null:
		var local := ORB_PIXEL + sprite.offset
		if sprite.centered:
			local -= sprite.texture.get_size() / 2.0
		return sprite.to_global(local)
	var body := body_of(caster)
	return caster.global_position + Vector2(-body.x * 0.4, body.y - body.z * 0.7)


## Draws one soul blade on `canvas` at `at` (canvas-local), pointing along `dir`.
static func draw_blade(canvas: CanvasItem, at: Vector2, dir: Vector2, big := false, alpha := 1.0) -> void:
	var length := 16.0 if big else 11.0
	var width := 2.6 if big else 1.6
	var side := dir.orthogonal()
	canvas.draw_line(at - dir * length, at + dir * length * 0.4, Color(DorriganFx.GLOW, DorriganFx.GLOW.a * alpha), width * 4.0, true)
	canvas.draw_colored_polygon(PackedVector2Array([at + dir * length * 0.5, at - dir * length * 0.6 + side * width,
			at - dir * length * 0.6 - side * width]), Color(DorriganFx.COLOR, alpha))
	canvas.draw_line(at - dir * length * 0.4, at + dir * length * 0.4, Color(DorriganFx.LIGHT, alpha), 1.0, true)


## A thin turquoise blade flying at its enemy, with a short glowing trail: straight, or
## (curving) setting off its own way and bending round onto the enemy. Lands its callback
## on arrival. If its enemy dies first: `retarget` (if set) picks a new one; otherwise, while
## her pureblade is hurtling to a new enemy, it falls in behind the pureblade and then
## strikes the enemy it lodges in; failing both it fizzles.
class SoulBlade extends Node2D:
	const SPEED := 560.0
	const CATCH_UP := 760.0  # how fast a blade trailing the pureblade moves to its place
	const TRAIL := 6
	const TURN := 5.0        # radians per second a curving blade turns at first...
	const TURN_GAIN := 30.0  # ...plus this much more per second it has flown, so it always lands
	var target   # untyped: may be freed
	var caster_id := 0
	var on_land: Callable
	var retarget: Callable   # (dead enemy) -> the next enemy, or null
	var _follow   # untyped: the pureblade this blade is trailing
	var delay := 0.0
	var big := false
	var curving := false
	var _flown := 0.0
	var last_pos := Vector2.ZERO
	var _dir := Vector2.RIGHT
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		visible = delay <= 0.0

	func _physics_process(delta: float) -> void:
		if delay > 0.0:
			delay -= delta
			visible = delay <= 0.0
			return
		if _follow != null:
			if is_instance_valid(_follow) and not _follow.is_queued_for_deletion():
				_trail_pureblade(delta)
				return
			_follow = null   # it has landed: on to the enemy it lodged in
			target = _lodged_now()
			curving = true
			_flown = 0.0
		if not (is_instance_valid(target) and target.alive):
			var next = retarget.call(target) if retarget.is_valid() else null
			if next != null:
				target = next
			else:
				var jump = _jumping_pureblade()
				if jump == null:
					queue_free()   # its enemy is gone: it fades away
					return
				_follow = jump
				_trail_pureblade(delta)
				return
		last_pos = target.global_position + Vector2(0, -14)
		var to := last_pos - global_position
		var step := SPEED * delta
		if to.length() <= step:
			if on_land.is_valid():
				on_land.call(target)
			queue_free()
			return
		if curving:
			_flown += delta
			var turn := (TURN + TURN_GAIN * _flown) * delta
			var off := _dir.angle_to(to)
			_dir = _dir.rotated(clampf(off, -turn, turn))
		else:
			_dir = to.normalized()
		global_position += _dir * step

	## Her pureblade, if it's hurtling to a new enemy right now (and this isn't it).
	func _jumping_pureblade():
		var tracker := DorriganTracker.find(instance_from_id(caster_id))
		if tracker == null or tracker.jumping == self:
			return null
		var jump = tracker.jumping
		if is_instance_valid(jump) and not jump.is_queued_for_deletion():
			return jump
		return null

	## The living enemy her pureblade is lodged in now, or null.
	func _lodged_now():
		var tracker := DorriganTracker.find(instance_from_id(caster_id))
		if tracker != null and is_instance_valid(tracker.lodged) and tracker.lodged.alive:
			return tracker.lodged
		return null

	## Falls in behind the pureblade: each blade has its own place in its wake.
	func _trail_pureblade(delta: float) -> void:
		var slot := get_instance_id() % 5
		var back: Vector2 = -_follow._dir
		var spot: Vector2 = _follow.global_position + back * (16.0 + slot * 7.0) \
				+ back.orthogonal() * (5.0 if slot % 2 == 0 else -5.0)
		var to := spot - global_position
		var step := CATCH_UP * delta
		if to.length() > 0.5:
			_dir = _dir.slerp((spot + _follow._dir * 30.0 - global_position).normalized(), minf(1.0, 12.0 * delta))
		global_position += to.limit_length(step)

	func _process(_delta: float) -> void:
		if not visible:
			return
		_trail.push_front(global_position)
		if _trail.size() > TRAIL:
			_trail.pop_back()
		queue_redraw()

	func _draw() -> void:
		if not visible:
			return
		var width := 2.6 if big else 1.6
		for i in range(1, _trail.size()):
			var fade := 1.0 - float(i) / TRAIL
			draw_line(to_local(_trail[i - 1]), to_local(_trail[i]), Color(DorriganFx.COLOR, 0.5 * fade), width * 1.4, true)
		DorriganFx.draw_blade(self, Vector2.ZERO, _dir, big)


## Torrent's blades forming one by one in a slowly turning ring around her held orb while
## she casts, pointing outward. launch() sends them off one after another, each setting off
## outward from its place in the ring and curving onto the enemy. If the cast never plays
## (she dies, combat ends), the ring fades away.
class BladeHalo extends Node2D:
	const SPIN := 0.6            # radians per second the ring turns
	const APPEAR := 0.25         # seconds a blade takes to form
	const RADIUS := 24.0
	var unit: BattleUnit
	var count := 8
	var form_time := 0.6         # seconds until the last blade has started forming
	var _time := 0.0
	var _launching := false
	var _launch_time := 0.0
	var _gap := 0.06
	var _sent := 0
	var _target
	var _on_land: Callable
	var _fade := 1.0

	## Where blade `i` sits now (world) and the way it points (outward).
	func blade_place(i: int) -> Array:
		var angle := TAU * i / count + _time * SPIN - PI / 2.0
		var dir := Vector2.from_angle(angle)
		var radius := RADIUS + maxf(0.0, count - 8) * 1.2   # more blades, a wider ring
		return [global_position + dir * radius, dir]

	## Sends the blades (`total` of them, adding any not yet in the ring) at `target`, `gap` apart.
	func launch(target: BattleUnit, total: int, gap: float, on_land: Callable) -> void:
		count = maxi(total, 1)
		_launching = true
		_launch_time = _time
		_gap = gap
		_target = target
		_on_land = on_land

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(unit):
			queue_free()
			return
		global_position = DorriganFx.orb_point(unit)
		if _launching:
			while _sent < count and _time - _launch_time >= _sent * _gap:
				if is_instance_valid(_target) and _target.alive:
					var place := blade_place(_sent)
					DorriganFx.fire_blade(unit, place[0], _target, _on_land, 0.0, false, place[1])
				_sent += 1
			if _sent >= count:
				queue_free()
				return
		elif not unit.alive or not unit._casting:
			_fade -= delta / 0.25   # the cast was cut short
			if _fade <= 0.0:
				queue_free()
				return
		queue_redraw()

	func _draw() -> void:
		for i in range(_sent, count):
			var born := form_time * i / maxf(count - 1, 1)
			var grown := clampf((_time - born) / APPEAR, 0.0, 1.0) if not _launching else 1.0
			if grown <= 0.0:
				continue
			var place := blade_place(i)
			var at := to_local(place[0])
			DorriganFx.draw_blade(self, at, place[1], false, grown * _fade)
			if grown < 1.0:   # a flash where it forms
				draw_circle(at, 1.0 + 5.0 * (1.0 - grown), Color(DorriganFx.LIGHT, 0.6 * (1.0 - grown) * _fade))


## Her pureblade stuck slanting into an enemy's upper body, pulsing with a turquoise glow.
class LodgedBlade extends Node2D:
	var unit: BattleUnit
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(unit):
			return
		var body := DorriganFx.body_of(unit)
		var at := Vector2(body.x * 0.12, body.y - body.z * 0.62)   # where it went in
		var dir := Vector2(0.55, -0.85).normalized()                 # the hilt end sticks out up-right
		var side := dir.orthogonal()
		var pulse := 0.5 + 0.5 * sin(_time * 5.0)
		draw_circle(at, 7.0 + 2.0 * pulse, Color(DorriganFx.COLOR, 0.25 + 0.15 * pulse))
		var tip := at + dir * 15.0
		draw_line(at, tip, Color(DorriganFx.COLOR, 0.35), 6.0, true)
		draw_colored_polygon(PackedVector2Array([at - dir * 2.0, tip + side * 1.8, tip - side * 1.8]), DorriganFx.COLOR)
		draw_line(at, tip, DorriganFx.LIGHT, 1.0, true)
		draw_line(tip + side * 4.0, tip - side * 4.0, DorriganFx.LIGHT, 2.0, true)   # crossguard
		draw_line(tip, tip + dir * 5.0, Color(DorriganFx.COLOR, 0.9), 2.0, true)   # grip


## The soul orb: a glowing turquoise ball. Orbits `unit` (B), or hangs beside it for a
## moment (`lifetime` > 0, Torrent) and fades.
class SoulOrb extends Node2D:
	var unit: BattleUnit
	var orbit := true
	var lifetime := 0.0
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if lifetime > 0.0 and _time >= lifetime:
			queue_free()
			return
		if not is_instance_valid(unit):
			queue_free()
			return
		var body := DorriganFx.body_of(unit)
		if orbit:
			var a := _time * 2.6
			position = Vector2(cos(a) * body.x * 0.55, body.y - body.z * 0.5 + sin(a) * body.x * 0.18)
			z_index = 5 if sin(a) > 0.0 else -1   # passes in front of and behind the ally
		else:
			global_position = DorriganFx.orb_point(unit)   # glows over the orb in her hand
			z_index = 5
		queue_redraw()

	func _draw() -> void:
		var fade := 1.0
		if lifetime > 0.0:
			fade = clampf(minf(_time / 0.12, (lifetime - _time) / 0.25), 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(_time * 6.0)
		draw_circle(Vector2.ZERO, 9.0 + 2.0 * pulse, Color(DorriganFx.COLOR, 0.18 * fade))
		draw_circle(Vector2.ZERO, 6.0, Color(DorriganFx.COLOR, 0.45 * fade))
		draw_circle(Vector2.ZERO, 3.6, Color(DorriganFx.COLOR, fade))
		draw_circle(Vector2(-1.2, -1.2), 1.4, Color(DorriganFx.LIGHT, fade))


## The pureblade hanging point-down over `unit`'s head while Dorrigan channels; sink()
## sends it down into an enemy.
class HoverBlade extends Node2D:
	const GLIDE := 10.0   # how quickly it glides over to a new unit
	var unit   # untyped: may be freed. The unit it hangs over; change it to send it elsewhere
	var _time := 0.0
	var _sinking := false
	var _placed := false

	## Where it hangs over `over` (world).
	static func hang_point(over: BattleUnit, bob: float) -> Vector2:
		var body := DorriganFx.body_of(over)
		return over.global_position + Vector2(0, body.y - body.z - 20.0 + bob)

	func _process(delta: float) -> void:
		_time += delta
		if not _sinking and is_instance_valid(unit):   # no unit: it waits where it is
			var to := hang_point(unit, sin(_time * 3.0) * 2.0)
			global_position = to if not _placed else global_position.lerp(to, 1.0 - exp(-GLIDE * delta))
			_placed = true
		queue_redraw()

	## Drops onto `enemy` (world position) and fades.
	func sink(enemy_pos: Vector2, enemy_top: float) -> void:
		_sinking = true
		var tween := create_tween()
		tween.tween_property(self, "global_position", enemy_pos + Vector2(0, enemy_top - 18.0), 0.12)
		tween.tween_property(self, "global_position", enemy_pos + Vector2(0, enemy_top + 10.0), 0.1)
		tween.tween_property(self, "modulate:a", 0.0, 0.25)
		tween.tween_callback(queue_free)

	func _draw() -> void:
		var glow := 0.5 + 0.5 * sin(_time * 5.0)
		draw_line(Vector2(0, -16), Vector2(0, 12), Color(DorriganFx.COLOR, 0.25 + 0.2 * glow), 9.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 14), Vector2(2.5, -6), Vector2(-2.5, -6)]), DorriganFx.COLOR)
		draw_line(Vector2(0, -6), Vector2(0, 12), DorriganFx.LIGHT, 1.0, true)
		draw_line(Vector2(-6, -7), Vector2(6, -7), DorriganFx.LIGHT, 2.0, true)   # crossguard
		draw_line(Vector2(0, -8), Vector2(0, -15), Color(DorriganFx.COLOR, 0.9), 2.5, true)   # grip

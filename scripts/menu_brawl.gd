class_name MenuBrawl
extends Control
## The main menu's background: random pairs of units fighting on the floor along the bottom of
## the screen, two fights at a time (staggered), never the same unit twice on screen at once.
## Scripted, not real battles: each fighter is just its sprite with a few timers, so it costs
## next to nothing. The fight:
##   - Both walk in from the screen edges to their spots. Ranged units (attack range 2 or
##     more) stand back and shoot small bolts; melee units close in and lunge.
##   - Units show up by tier: TIER_WEIGHTS makes higher tiers rarer.
##   - The winner is decided as the pair is picked (TIER_WIN_ODDS: the higher tier is more
##     likely to win), then the fight plays out to it: hits make the target flinch, and the
##     chosen winner never drops below 1 health.
##   - The loser topples over (Sword Court and anyone else) or shatters into pixels
##     (Obelisk); the winner leaves one of four ways, picked at random each time: runs to
##     the nearest edge, hops twice and runs on, strolls off, or dashes off kicking dust.
## Everything is drawn by this one node at 30 updates a second, and it stops updating while
## `paused` returns true (the main menu passes one) or the window isn't focused.

const SPRITE_SCALE := 0.78125   # the size units are in battle
const TINT := Color(0.58, 0.58, 0.64)   # dimmed, so it stays in the background
const STEP := 1.0 / 30.0
## Space kept clear for the floor along the bottom (the main menu leaves it free).
const FLOOR_HEIGHT := 90.0
const FLOOR_MARGIN := 6.0
const K := 1.5625   # pixel distances below were tuned for sprites at half scale
const WALK_IN := 220.0
const STEP_BACK := 70.0
const BOLT_SPEED := 265.0
const DEATH_TIME := 0.9
const GAP := 1.2   # after a winner leaves, before the next pair comes
const EXITS := ["near", "hop", "walk", "dash"]
## How often each tier shows up, relative to the others (tiers 1, 2, 3, 4).
const TIER_WEIGHTS := [6.0, 4.0, 2.0, 1.0]
## The higher-tier unit's chance to win, by how many tiers apart they are (0 = same tier).
const TIER_WIN_ODDS := [0.5, 0.6, 0.7, 0.8]

## Returns true while the background should hold still (something covers the menu).
var paused: Callable

var _roster: Array[UnitData] = []
var _arenas: Array[Arena] = []
var _particles: Array[Dictionary] = []
var _images := {}   # UnitData -> Image, for shatter colours (loaded on first shatter)
var _acc := 0.0
var _time := 0.0   # for the hover bob

## Hovering units (UnitData.hovers) float like they do in battle (BattleUnit.HoverBob):
## lifted off the floor, bobbing slowly, over a shadow that shrinks as they rise.
const HOVER_LIFT := 10.0
const HOVER_BOB := 3.0
const HOVER_SPEED := 2.2
## Units whose attack is a Beam by default (Beam.has_beam's attack passives) fire a beam:
## it stays on its target for BEAM_TIME, hitting BEAM_HITS times.
const BEAM_TIME := 0.45
const BEAM_HITS := 4


class Fighter:
	var data: UnitData
	var tex: Texture2D
	var size: Vector2
	var side := -1   # -1 = the left one
	var x := 0.0
	var stand := 0.0
	var hp := 100.0
	var fated := false   # the one picked to win: never drops below 1 health
	var ranged := false
	var hovers := false
	var bob_phase := 0.0
	var beam := false
	# The beam it's firing (beam_left > 0): who at, and the hits still to land.
	var beam_target: Fighter
	var beam_left := 0.0
	var beam_hits := 0
	var beam_damage := 0.0
	var attack_in := 0.0
	var lunge := 0.0
	var flinch := 0.0
	var hop := 0.0
	var alpha := 1.0
	var rot := 0.0
	var hidden := false
	# Leaving:
	var exit_kind := ""
	var dir := 1.0
	var speed := 0.0
	var exit_time := 0.0
	var dust_in := 0.0


class Arena:
	var center := 0.25   # as a share of the screen width
	var state := "gap"
	var timer := 0.0
	var fighters: Array[Fighter] = []
	var leavers: Array[Fighter] = []
	var bolts: Array[Dictionary] = []
	var loser: Fighter
	var winner: Fighter

	func _init(p_center: float, delay: float) -> void:
		center = p_center
		timer = delay


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster = MatchRules.roster().filter(func(d: UnitData): return d.sprite != null)
	_arenas = [Arena.new(0.25, randf_range(0.2, 0.8)), Arena.new(0.75, randf_range(2.0, 2.8))]


func _process(delta: float) -> void:
	if (paused.is_valid() and paused.call()) or not get_window().has_focus():
		return
	_acc += delta
	if _acc < STEP:
		return
	var dt := minf(_acc, 0.1)
	_acc = 0.0
	_time += dt
	for arena in _arenas:
		_update(arena, dt)
	_update_particles(dt)
	queue_redraw()


func _floor_y() -> float:
	return size.y - FLOOR_MARGIN


# ---------- Picking and spawning ----------

func _spawn(arena: Arena) -> void:
	var used: Array = []
	for a in _arenas:
		for f in a.fighters + a.leavers:
			used.append(f.data)
	var left := _pick(used)
	if left != null:
		used.append(left)
	var right := _pick(used)
	if left == null or right == null:
		arena.timer = 0.5   # not enough free units right now; try again shortly
		return
	arena.fighters = [_fighter(arena, left, -1), _fighter(arena, right, 1)]
	arena.fighters[0 if _left_wins(left, right) else 1].fated = true
	arena.bolts.clear()
	arena.state = "enter"


func _pick(exclude: Array) -> UnitData:
	var options := _roster.filter(func(d): return not exclude.has(d))
	var total := 0.0
	for data in options:
		total += _tier_weight(data)
	var roll := randf() * total
	for data in options:
		roll -= _tier_weight(data)
		if roll < 0.0:
			return data
	return options.back() if not options.is_empty() else null


static func _tier_weight(data: UnitData) -> float:
	return TIER_WEIGHTS[clampi(data.tier, 1, TIER_WEIGHTS.size()) - 1]


## True if the left unit should win against the right one: the higher tier wins with
## TIER_WIN_ODDS for their tier gap, same tiers are a coin flip.
static func _left_wins(left: UnitData, right: UnitData) -> bool:
	var gap := clampi(absi(left.tier - right.tier), 0, TIER_WIN_ODDS.size() - 1)
	var higher_wins: bool = randf() < TIER_WIN_ODDS[gap]
	if left.tier == right.tier:
		return higher_wins
	return higher_wins == (left.tier > right.tier)


func _fighter(arena: Arena, data: UnitData, side: int) -> Fighter:
	var f := Fighter.new()
	f.data = data
	f.tex = data.sprite
	f.size = f.tex.get_size() * SPRITE_SCALE
	f.side = side
	f.ranged = data.attack_range_cells >= 2
	f.hovers = data.hovers
	f.bob_phase = randf() * TAU
	f.beam = _has_beam_attack(data)
	f.attack_in = randf_range(0.3, 0.8)
	f.x = -f.size.x if side < 0 else size.x + f.size.x   # in from its own edge of the screen
	var center := size.x * arena.center
	var reach := minf(size.x * 0.25 * 0.75, 46.0 * K) if f.ranged else maxf(9.0 * K, f.size.x * 0.42)
	f.stand = center + side * reach
	return f


# ---------- Updating ----------

func _update(arena: Arena, dt: float) -> void:
	arena.leavers = arena.leavers.filter(func(f: Fighter):
		_leave(f, dt)
		return f.x > -f.size.x * 1.5 and f.x < size.x + f.size.x * 1.5)
	match arena.state:
		"gap":
			if not arena.leavers.is_empty():
				return   # the last winner is still on its way off
			arena.timer -= dt
			if arena.timer <= 0.0:
				_spawn(arena)
		"enter":
			var arrived := true
			for f in arena.fighters:
				if not _walk_to_stand(f, WALK_IN * dt):
					arrived = false
			if arrived:
				arena.state = "fight"
		"fight":
			_fight(arena, dt)
		"death":
			_dying(arena, dt)


## Steps `f` toward its spot; true once it's there.
func _walk_to_stand(f: Fighter, step: float) -> bool:
	var gap := f.stand - f.x
	if absf(gap) <= 1.0:
		f.hop = 0.0
		return true
	f.x += signf(gap) * minf(absf(gap), step)
	f.hop = 0.0 if f.hovers else absf(sin(f.x * 0.25 / K)) * 1.5 * K   # a little bob as it walks (floaters just glide)
	return false


func _fight(arena: Arena, dt: float) -> void:
	for f in arena.fighters:
		f.flinch = maxf(f.flinch - dt, 0.0)
		f.lunge = maxf(f.lunge - dt, 0.0)
	for f in arena.fighters:
		if not _walk_to_stand(f, STEP_BACK * dt):
			continue
		var target: Fighter = arena.fighters[1] if f == arena.fighters[0] else arena.fighters[0]
		f.attack_in -= dt
		if f.attack_in > 0.0:
			continue
		f.attack_in = randf_range(0.65, 1.15)
		if f.beam:
			f.beam_target = target
			f.beam_left = BEAM_TIME
			f.beam_hits = BEAM_HITS
			f.beam_damage = randf_range(10.0, 22.0) / BEAM_HITS
		elif f.ranged:
			arena.bolts.append({"pos": _body_point(f), "to": target,
					"from": f, "damage": randf_range(10.0, 22.0)})
		else:
			f.lunge = 0.2
			_hit(arena, target, f, randf_range(10.0, 24.0))
			if arena.state != "fight":
				return
	# Beams: each hit lands as its share of the beam's time passes.
	for f in arena.fighters:
		if f.beam_left <= 0.0:
			continue
		f.beam_left = maxf(f.beam_left - dt, 0.0)
		var elapsed := BEAM_TIME - f.beam_left
		var due := mini(floori(elapsed / (BEAM_TIME / BEAM_HITS)) + 1, BEAM_HITS)   # hits at 0, 1/4, 2/4, 3/4
		while BEAM_HITS - f.beam_hits < due:
			f.beam_hits -= 1
			_hit(arena, f.beam_target, f, f.beam_damage)
			if arena.state != "fight":
				return
	for bolt in arena.bolts.duplicate():
		var to: Fighter = bolt["to"]
		var aim := _body_point(to)
		var pos: Vector2 = bolt["pos"]
		if pos.distance_to(aim) <= BOLT_SPEED * dt:
			arena.bolts.erase(bolt)
			_hit(arena, to, bolt["from"], bolt["damage"])
			if arena.state != "fight":
				return
		else:
			bolt["pos"] = pos.move_toward(aim, BOLT_SPEED * dt)


func _hit(arena: Arena, target: Fighter, attacker: Fighter, damage: float) -> void:
	target.hp -= damage
	if target.fated:
		target.hp = maxf(target.hp, 1.0)
	target.flinch = 0.15
	if target.hp > 0.0:
		return
	arena.state = "death"
	arena.timer = DEATH_TIME
	arena.loser = target
	arena.winner = attacker
	arena.bolts.clear()
	for f in arena.fighters:
		f.beam_left = 0.0
	attacker.lunge = 0.0
	target.flinch = 0.0
	if _shatters(target):
		_shatter(target)


func _shatters(f: Fighter) -> bool:
	return MatchRules.faction_of(f.data) == "Obelisk"


## True if the unit's attack is a Beam with no upgrades (Scour, Beam, Column).
static func _has_beam_attack(data: UnitData) -> bool:
	for passive in data.passives:
		if passive is BeamPassive or passive is BeamngPassive or passive is ColumnBeamWeapon or passive is MotherBeamPassive:
			return true
	return false


## How far a hovering unit floats off the floor right now (0 for the others).
func _lift(f: Fighter) -> float:
	return HOVER_LIFT + HOVER_BOB * sin(_time * HOVER_SPEED + f.bob_phase) if f.hovers else 0.0


## Where shots leave from and land: a little above the middle of the unit's body.
func _body_point(f: Fighter) -> Vector2:
	return Vector2(f.x, _floor_y() - f.size.y * 0.55 - _lift(f))


func _dying(arena: Arena, dt: float) -> void:
	arena.timer -= dt
	arena.winner.flinch = maxf(arena.winner.flinch - dt, 0.0)
	var f := arena.loser
	var q := 1.0 - maxf(arena.timer, 0.0) / DEATH_TIME
	if not f.hidden:   # toppling: tips away from the winner, then fades
		f.rot = f.side * minf(q * 2.0, 1.0) * 1.45
		f.alpha = 1.0 if q < 0.5 else 1.0 - (q - 0.5) * 2.0
	if arena.timer > 0.0:
		return
	var w := arena.winner
	arena.fighters.clear()
	arena.leavers.append(w)
	w.hop = 0.0
	w.exit_kind = EXITS.pick_random()
	var nearest := -1.0 if w.x < size.x * 0.5 else 1.0
	match w.exit_kind:
		"near":
			w.dir = nearest
			w.speed = 110.0 * K
		"hop":
			w.dir = -w.side
			w.speed = 100.0 * K
		"walk":
			w.dir = -w.side
			w.speed = 32.0 * K
		"dash":
			w.dir = nearest
			w.speed = 175.0 * K
	arena.state = "gap"
	arena.timer = GAP


func _leave(f: Fighter, dt: float) -> void:
	f.exit_time += dt
	if f.exit_kind == "hop" and f.exit_time < 0.8:   # two victory hops first
		f.hop = absf(sin(f.exit_time / 0.4 * PI)) * 8.0 * K
		return
	f.x += f.dir * f.speed * dt
	f.hop = 0.0 if f.hovers else absf(sin(f.x * (0.3 if f.speed > 100.0 * K else 0.15) / K)) * 2.0 * K
	if f.exit_kind == "dash":
		f.dust_in -= dt
		if f.dust_in <= 0.0:
			f.dust_in = 0.05
			_particles.append({"kind": "dust", "pos": Vector2(f.x - f.dir * f.size.x * 0.3, _floor_y() - 2.0),
					"vel": Vector2(-f.dir * 20.0, -8.0) * K, "t": 0.4, "life": 0.4})


# ---------- Shattering and particles ----------

## Breaks `f` into pixels of its own sprite's colours.
func _shatter(f: Fighter) -> void:
	f.hidden = true
	var image := _image(f.data)
	var top_left := Vector2(f.x - f.size.x * 0.5, _floor_y() - f.size.y - _lift(f))
	for i in 24:
		var at := Vector2(randf() * f.size.x, randf() * f.size.y)
		var color := Color(0.5, 0.5, 0.55)
		if image != null:
			for attempt in 8:   # look for a pixel that isn't see-through
				var pixel := Vector2i(at / SPRITE_SCALE).clamp(Vector2i.ZERO, image.get_size() - Vector2i.ONE)
				var sample := image.get_pixelv(pixel)
				if sample.a > 0.5:
					color = sample
					break
				at = Vector2(randf() * f.size.x, randf() * f.size.y)
		_particles.append({"kind": "shard", "pos": top_left + at, "color": color * TINT,
				"vel": Vector2(randf_range(-30.0, 30.0) + f.side * 20.0, -randf() * 60.0) * K,
				"gravity": 170.0 * K, "t": DEATH_TIME, "life": DEATH_TIME})


func _image(data: UnitData) -> Image:
	if not _images.has(data):
		var image := data.sprite.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		_images[data] = image
	return _images[data]


func _update_particles(dt: float) -> void:
	var floor_y := _floor_y()
	for p in _particles:
		p["t"] -= dt
		var pos: Vector2 = p["pos"]
		var vel: Vector2 = p["vel"]
		pos += vel * dt
		if p.has("gravity"):
			vel.y += p["gravity"] * dt
			if pos.y > floor_y - 3.0:   # bounce a little, then settle
				pos.y = floor_y - 3.0
				vel = Vector2(vel.x * 0.6, -vel.y * 0.3)
		p["pos"] = pos
		p["vel"] = vel
	_particles = _particles.filter(func(p): return p["t"] > 0.0)


# ---------- Drawing ----------

func _draw() -> void:
	var floor_y := _floor_y()
	draw_line(Vector2(0, floor_y), Vector2(size.x, floor_y), Color(1, 1, 1, 0.04), 2.0)
	for arena in _arenas:
		for f in arena.fighters:
			_draw_fighter(f, floor_y)
		for f in arena.leavers:
			_draw_fighter(f, floor_y)
		for bolt in arena.bolts:
			var from: Fighter = bolt["from"]
			draw_rect(Rect2(bolt["pos"] - Vector2(2.5, 1.5), Vector2(5, 3)), _shot_color(from) * TINT)
		for f in arena.fighters:   # beams, drawn like the battle's (glow, core, white centre)
			if f.beam_left <= 0.0 or f.beam_target == null:
				continue
			var from_point := _body_point(f)
			var to_point := _body_point(f.beam_target)
			var color := _shot_color(f) * TINT
			var fade := minf(f.beam_left / 0.08, 1.0)   # snaps off at the end
			draw_line(from_point, to_point, Color(color, 0.18 * fade), 7.0, true)
			draw_line(from_point, to_point, Color(color, 0.65 * fade), 2.5, true)
			draw_line(from_point, to_point, Color(TINT, 0.45 * fade), 1.0, true)
	for p in _particles:
		var fade: float = p["t"] / p["life"]
		if p["kind"] == "shard":
			draw_rect(Rect2(p["pos"], Vector2(3, 3)), Color(p["color"], fade))
		else:
			draw_circle(p["pos"], (2.0 + (1.0 - fade) * 2.5) * K, Color(0.33, 0.33, 0.37, fade * 0.5))


## The colour of a unit's shots and beams: blue on the left, red on the right.
static func _shot_color(f: Fighter) -> Color:
	return Color("9db8ff") if f.side < 0 else Color("ffb0a0")


func _draw_fighter(f: Fighter, floor_y: float) -> void:
	if f.hidden:
		return
	var shift := 0.0
	if f.lunge > 0.0:
		shift += sin((1.0 - f.lunge / 0.2) * PI) * 6.0 * K * -f.side
	if f.flinch > 0.0:
		shift += sin(f.flinch * 90.0) * 1.5 * K
	var lift := _lift(f)
	if f.hovers:   # the shadow on the floor, smaller and fainter as it rises
		var k := 1.0 - 0.25 * (lift - (HOVER_LIFT - HOVER_BOB)) / (2.0 * HOVER_BOB)
		var radius := f.size.x * 0.21 * k
		draw_set_transform(Vector2(f.x + shift, floor_y), 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, radius, Color(0, 0, 0, 0.19 * k * f.alpha))
		draw_circle(Vector2.ZERO, radius * 0.7, Color(0, 0, 0, 0.32 * k * f.alpha))
	draw_set_transform(Vector2(roundf(f.x + shift), roundf(floor_y - f.hop - lift)), f.rot)
	draw_texture_rect(f.tex, Rect2(-f.size.x * 0.5, -f.size.y, f.size.x, f.size.y), false, Color(TINT, f.alpha))
	draw_set_transform(Vector2.ZERO)

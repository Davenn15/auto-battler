class_name KeywordFx
extends Node2D
## The shared look of four keywords on a unit, whatever causes them:
##   - Bolster: chevrons in the Ward's colour rise beside the unit (each Bolster)
##   - Break: a crack flashes across the unit in the Ward's colour and shards fall (each Break)
##   - Hinder: purple wisps drag at the unit's feet (while Hindered)
##   - Reave: a red dashed ring turns under the unit (while Reaved)
## Every unit gets two (see attach): one under its body (ring, wisps), one over it
## (chevrons, cracks, shards). Bolster and Break come from WardTracker's signals; a Ward
## that keeps changing (a growing aura) shows at most once per REPEAT_GAP seconds.
## Pictures only: never in sims or headless runs.

const REPEAT_GAP := 0.7
const BOLSTER_TIME := 0.8
const BREAK_TIME := 0.7
const CRACK_TIME := 0.35
const RISE := 22.0             # pixels the chevrons rise
const HINDER_COLOR := HinderStatus.TINT
const REAVE_COLOR := Color("e05068")
const WARD_TYPE := {
	Stats.Stat.MIGHT_WARD: Stats.DamageType.MIGHT,
	Stats.Stat.INSIGHT_WARD: Stats.DamageType.INSIGHT,
	Stats.Stat.CELERITY_WARD: Stats.DamageType.CELERITY,
}

var unit: BattleUnit
var front := false   # true: the one over the body
var _time := 0.0
var _last_shown := {}   # "b"/"k" + ward -> _time it last showed
## Running bursts: {kind: "bolster"/"break", color, age, side offset, shards}
var _bursts: Array = []
var _hindered := false
var _rng := RandomNumberGenerator.new()   # its own, so pictures never touch combat rolls
var _reave := 0.0


## Gives `unit` its two KeywordFx nodes: under the body (after its ground shadow) and over it.
static func attach(p_unit: BattleUnit, body: Node) -> void:
	if not KeepsakeVfx.enabled():
		return
	for over in [false, true]:
		var fx := KeywordFx.new()
		fx.name = "KeywordFxFront" if over else "KeywordFxBack"
		fx.unit = p_unit
		fx.front = over
		p_unit.add_child(fx)
		if over:
			fx.z_index = 5
		elif body != null:
			p_unit.move_child(fx, body.get_index())   # under the body
	p_unit.wards_bolstered.connect(func(_u, stat, _amount, _source): _burst(p_unit, "bolster", stat))
	p_unit.wards_broken.connect(func(_u, stat, _amount, _source): _burst(p_unit, "break", stat))


static func _burst(p_unit: BattleUnit, kind: String, stat: Stats.Stat) -> void:
	var fx := p_unit.get_node_or_null("KeywordFxFront") as KeywordFx
	if fx != null:
		fx.add_burst(kind, stat)


func add_burst(kind: String, stat: Stats.Stat) -> void:
	var key := kind + str(stat)
	if _time - float(_last_shown.get(key, -INF)) < REPEAT_GAP:
		return
	_last_shown[key] = _time
	var color: Color = Stats.DAMAGE_TYPE_COLORS[WARD_TYPE[stat]]
	# Several Wards at once sit side by side.
	var same_moment := _bursts.filter(func(b): return b["kind"] == kind and b["age"] < 0.05).size()
	var burst := {"kind": kind, "color": color.lightened(0.25), "age": 0.0,
			"offset": same_moment * 5.0, "shards": []}
	if kind == "break":
		for i in 4:
			var a := -PI / 2.0 + (i - 1.5) * 0.7 + _rng.randf() * 0.3
			burst["shards"].append({"v": Vector2(cos(a), sin(a)) * (40.0 + 20.0 * _rng.randf()),
					"spin": (_rng.randf() - 0.5) * 10.0})
	_bursts.append(burst)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(unit):
		return
	if front:
		if _bursts.is_empty():
			return
		for burst in _bursts:
			burst["age"] += delta
		_bursts = _bursts.filter(func(b): return b["age"] < maxf(BOLSTER_TIME, BREAK_TIME))
		queue_redraw()   # once more after the last one ends, which clears it
		return
	_hindered = false
	_reave = 0.0
	if unit.alive:
		for status in unit.statuses:
			if status is HinderStatus:
				_hindered = true
			elif status is ReaveStatus:
				_reave = status.total()
	queue_redraw()


## The unit's body box, local: {x: width, y: foot line, z: height}.
func _body() -> Vector3:
	var foot := unit.sprite_foot()
	var height := 0.0
	if unit.sprite != null and unit.sprite.texture != null:
		height = unit.sprite.texture.get_height() * absf(unit.rest_sprite_scale().y)
	return Vector3(foot.x, foot.y, height)


func _draw() -> void:
	if not is_instance_valid(unit):
		return
	var body := _body()
	if body.x <= 0.0:
		return
	if front:
		for burst in _bursts:
			if burst["kind"] == "bolster":
				_draw_bolster(burst, body)
			else:
				_draw_break(burst, body)
		return
	if _reave > 0.0:
		_draw_reave(body)
	if _hindered:
		_draw_hinder(body)


## Two chevrons a side, rising and fading.
func _draw_bolster(burst: Dictionary, body: Vector3) -> void:
	var t: float = burst["age"] / BOLSTER_TIME
	if t >= 1.0:
		return
	var alpha := sin(t * PI)
	var color := Color(burst["color"], 0.9 * alpha)
	var half: float = body.x * 0.32 + 6.0 + burst["offset"]
	for side in [-1.0, 1.0]:
		for step in 2:
			var y: float = body.y - body.z * (0.25 + 0.22 * step) - RISE * t
			var x: float = side * half
			draw_polyline(PackedVector2Array([Vector2(x - 4.0, y + 4.0), Vector2(x, y), Vector2(x + 4.0, y + 4.0)]),
					color, 2.0, true)


## A crack across the body that flashes, and shards flying out and falling.
func _draw_break(burst: Dictionary, body: Vector3) -> void:
	var age: float = burst["age"]
	if age >= BREAK_TIME:
		return
	var center := Vector2(burst["offset"], body.y - body.z * 0.5)
	if age < CRACK_TIME:
		var a := 1.0 - age / CRACK_TIME
		var h := body.z * 0.32
		var crack := PackedVector2Array([center + Vector2(-2, -h), center + Vector2(3, -h * 0.4),
				center + Vector2(-3, h * 0.1), center + Vector2(2, h * 0.6), center + Vector2(-1, h)])
		draw_polyline(crack, Color(burst["color"], a), 2.0, true)
	var fade := 1.0 - age / BREAK_TIME
	for shard in burst["shards"]:
		var at: Vector2 = center + shard["v"] * age + Vector2(0, 90.0 * age * age)
		var turn: float = shard["spin"] * age
		var points := PackedVector2Array()
		for corner in [Vector2(0, -3), Vector2(2.5, 2), Vector2(-2.5, 2)]:
			points.append(at + corner.rotated(turn))
		draw_colored_polygon(points, Color(burst["color"], fade))


## A dashed ellipse under the unit, slowly turning; stronger Reave, brighter ring.
func _draw_reave(body: Vector3) -> void:
	var radius := Vector2(body.x * 0.42, body.x * 0.42 * 0.32)
	var color := Color(REAVE_COLOR, 0.45 + 0.45 * clampf(_reave / ReaveStatus.SOFT_CAP, 0.0, 1.0))
	var dashes := 14
	for i in dashes:
		var a0 := _time * 0.6 + TAU * i / dashes
		var a1 := a0 + TAU / dashes * 0.55
		var arc := PackedVector2Array()
		for k in 5:
			var a := lerpf(a0, a1, k / 4.0)
			arc.append(Vector2(cos(a) * radius.x, body.y + sin(a) * radius.y))
		draw_polyline(arc, color, 2.0, true)


## Three purple wisps curling up from the feet, swaying.
func _draw_hinder(body: Vector3) -> void:
	for i in 3:
		var x := (i - 1) * body.x * 0.22
		var sway := sin(_time * 3.0 + i * 2.1) * 3.0
		var points := PackedVector2Array()
		for k in 6:
			var t := k / 5.0
			points.append(Vector2(x + sway * t + sin(t * 4.0 + _time * 4.0 + i) * 2.5 * (1.0 - t),
					body.y + 2.0 - body.z * 0.28 * t))
		var color := Color(HINDER_COLOR.lightened(0.2), 0.75)
		draw_polyline(points, color, 2.0, true)

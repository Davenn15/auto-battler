class_name ElectromiteSwarm
extends Node2D
## Electro-Hive's Electromites: a cluster of tiny flickering lightning bolts in Voltage's
## colours that flies from the unit to an enemy, then settles on it as an Electromites
## debuff (ElectromiteStatus) dealing its damage as Celerity damage over time.

const SPEED := 420.0          # pixels per second
const HIT_DISTANCE := 10.0
const RISE := Vector2(0, -16)   # from a unit's feet to its middle
const BOLTS := [Vector2(0, 0), Vector2(9, 4), Vector2(-8, 3), Vector2(3, -9), Vector2(-4, -6)]
const FLICKER := 14.0        # blinks per second

var source_id := 0
var target_id := 0
var amount := 0.0
var duration := 0.0
var _time := 0.0


## Sends `p_amount` of damage (dealt over `p_duration` seconds once it lands) from `unit` at
## `target`. The unit's damage bonuses against the target apply now, like Bleed's.
static func launch(unit: BattleUnit, target: BattleUnit, p_amount: float, p_duration: float) -> void:
	var swarm := ElectromiteSwarm.new()
	swarm.source_id = unit.get_credit_id()
	swarm.target_id = target.get_instance_id()
	swarm.amount = BattleUnit.damage_bonus(swarm.source_id, target, p_amount)
	swarm.duration = p_duration
	swarm.z_index = 12
	unit.get_parent().add_child(swarm)
	swarm.global_position = unit.global_position + RISE


func _physics_process(delta: float) -> void:
	var target := instance_from_id(target_id) as BattleUnit
	if target == null or not target.alive:
		queue_free()
		return
	_time += delta
	var aim := target.global_position + RISE
	var step := SPEED * delta
	if global_position.distance_to(aim) <= maxf(step, HIT_DISTANCE):
		ElectromiteStatus.apply(target, amount, duration, source_id)
		queue_free()
		return
	global_position += (aim - global_position).normalized() * step
	queue_redraw()


func _draw() -> void:
	ElectromiteSwarm.draw_bolts(self, _time, 1.0)


## The swarm's look, drawn on `canvas` around its origin: small zig-zag bolts in Voltage's
## colours, each blinking and jittering on its own beat. `scale_by` shrinks it (the settled
## swarm on a unit is smaller).
static func draw_bolts(canvas: CanvasItem, time: float, scale_by: float) -> void:
	for i in BOLTS.size():
		var beat := time * FLICKER + i * 1.7
		var lit := fmod(beat, 2.0) < 1.3
		var jitter := Vector2(sin(beat * 3.1) * 2.0, cos(beat * 2.3) * 2.0)
		var at: Vector2 = (BOLTS[i] + jitter) * scale_by
		var color := VoltageStatus.LIGHT if lit else Color(VoltageStatus.COLOR, 0.55)
		var s := 5.0 * scale_by
		var points := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s * 0.5, 0), at + Vector2(-s * 0.2, 0), at + Vector2(s * 0.3, s)])
		canvas.draw_polyline(points, color, 1.5, true)

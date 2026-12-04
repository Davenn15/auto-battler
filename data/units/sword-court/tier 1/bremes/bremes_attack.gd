class_name BremesAttack
extends AttackAnimation
## Bremes' attack: she leans back, snaps in leaving a faint trail of afterimages, and a
## pale crescent sweeps across her target, then she drifts back.

const COLOR := Color(0.75, 1.0, 0.86)
const LEAN := 8.0       # pixels she leans back
const REACH := 32.0     # pixels she snaps in
const TIME := 0.4       # the whole move at full length
const MAX_SHARE := 0.45 # at most this share of her time between attacks
const GHOSTS := 3


## The lean back and the snap in come before the hit, so she reaches her enemy as it lands.
func wind_up_time(interval: float) -> float:
	return (0.12 + 0.06) * _squeeze(interval)


func wind_up(unit: BattleUnit, _target: BattleUnit, aim: float, interval: float) -> void:
	if unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	tween.tween_property(unit.melee_motion, "position", -dir * LEAN, 0.12 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_snap_in(unit, tween, dir, k)
	# No hit came (stunned, target lost): drift back after a moment. The hit's own tween
	# replaces this one, so normally it never gets here.
	tween.tween_interval(0.15)
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.22 * k) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## At the hit: the crescent, and she drifts back. Without a wind-up she snaps in first.
func play(unit: BattleUnit, target: BattleUnit, aim: float, interval: float, _color: Color, wound_up: bool) -> void:
	if not KeepsakeVfx.enabled() or unit.melee_motion == null:
		return
	var k := _squeeze(interval)
	var dir := Vector2.from_angle(aim - unit.global_rotation)
	var tween := KeepsakeVfx.attack_tween(unit)
	if not wound_up:
		_snap_in(unit, tween, dir, k)
	tween.tween_callback(_crescent.bind(unit, target, aim))
	tween.tween_property(unit.melee_motion, "position", Vector2.ZERO, 0.22 * k) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _snap_in(unit: BattleUnit, tween: Tween, dir: Vector2, k: float) -> void:
	tween.tween_callback(_ghost_trail.bind(unit, 0.06 * k))
	tween.tween_property(unit.melee_motion, "position", dir * REACH, 0.06 * k) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Shorter for fast attackers: the whole move fits in Max Share of her time between attacks.
func _squeeze(interval: float) -> float:
	return minf(1.0, interval * MAX_SHARE / TIME)


## Afterimages left behind as she snaps in: copies of her sprite that fade.
func _ghost_trail(unit: BattleUnit, snap_time: float) -> void:
	for i in GHOSTS:
		unit.get_tree().create_timer(snap_time * i / GHOSTS, false).timeout.connect(_ghost.bind(unit, i))


func _ghost(unit: BattleUnit, i: int) -> void:
	if not is_instance_valid(unit) or unit.sprite == null or not unit.is_inside_tree():
		return
	var ghost := Sprite2D.new()
	ghost.texture = unit.sprite.texture
	ghost.flip_h = unit.sprite.flip_h
	ghost.offset = unit.sprite.offset
	ghost.centered = unit.sprite.centered
	ghost.modulate = Color(COLOR, 0.35 * (1.0 - float(i) / (GHOSTS + 1)))
	ghost.z_index = unit.z_index
	unit.get_parent().add_child(ghost)
	unit.get_parent().move_child(ghost, unit.get_index())   # just behind her
	ghost.global_transform = unit.sprite.global_transform
	var tween := ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tween.tween_callback(ghost.queue_free)


## The crescent: an arc sweeping across the target from her side.
func _crescent(unit: BattleUnit, target: BattleUnit, aim: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	var arc := Crescent.new()
	arc.aim = aim
	arc.z_index = 12
	unit.get_tree().current_scene.add_child(arc)
	arc.global_position = target.global_position + Vector2(0, -14) - Vector2.from_angle(aim) * 30.0


class Crescent extends Node2D:
	const TIME := 0.18
	const RADIUS := 34.0
	var aim := 0.0
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var f := _age / TIME
		var sweep := 2.2 * minf(f * 2.0, 1.0)
		draw_arc(Vector2.ZERO, RADIUS, aim - 1.1, aim - 1.1 + sweep, 18, Color(BremesAttack.COLOR, 1.0 - f), 3.0, true)

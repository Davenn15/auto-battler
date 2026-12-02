class_name ClampGambit
extends Gambit
## Grouser B (Clamped): Grouser wraps itself around its target for Duration seconds, Coiling
## it and lowering each of its Wards by Ward Shred for as long. While wrapped he stays on
## that target (no walking away, no switching), and his attacks on it are constricting
## squeezes: Hit Effects dealing Squeeze Share of its max health as extra Might damage.
## The wrap ends early if either of them dies.
##   B1: he gains a shield as he casts.
##   B2: if the target dies while wrapped, he heals Heal On Kill of his max health.

@export var duration: float = 6.0
## Taken from each of the target's Wards for the wrap's duration.
@export var ward_shred: float = 15.0
## Extra Might damage per squeeze, as a share of the target's max health.
@export_range(0.0, 1.0, 0.01) var squeeze_share: float = 0.15
## B1: shield as a share of his max health, and how long it lasts. 0 = none.
@export_range(0.0, 1.0, 0.05) var shield_share: float = 0.0
@export var shield_duration: float = 4.0
## B2: share of his max health healed when the wrapped target dies. 0 = none.
@export_range(0.0, 1.0, 0.05) var heal_on_kill: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var target := _target(caster)
	if target == null:
		return
	if shield_share > 0.0:
		caster.add_shield(caster.max_health * shield_share, shield_duration, caster.get_instance_id(), true, true, self)
	Coil.apply(target, duration, caster)
	for stat in WardShiftStatus.WARDS:
		WardShiftStatus.shred(caster, target, stat, ward_shred, duration)
	for status in caster.statuses.duplicate():
		if status is Wrapped:
			caster.remove_status(status)   # a fresh wrap replaces the old one
	caster.add_status(Wrapped.new(self, target))
	caster.target = target
	caster.show_float_text("Constrict", WardShiftStatus.COLOR)


## His current target if it's alive and within his attack range.
func _target(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if is_instance_valid(target) and target.alive and target.is_targetable() \
			and caster.grid.get_distance(caster.cell, target.cell) <= caster.attack_range:
		return target
	return null


## On Grouser while he's wrapped around his target: keeps him on it, turns his attacks on it
## into squeezes, draws the wrap, and (B2) heals him if it dies.
class Wrapped extends Status:
	var gambit: ClampGambit
	var target   # untyped: may be freed
	var time_left: float
	var _grouser   # untyped: may be freed
	var _hold: ClampHold

	func _init(p_gambit: ClampGambit, p_target: BattleUnit) -> void:
		gambit = p_gambit
		target = p_target
		time_left = p_gambit.duration

	func on_applied(unit: BattleUnit) -> void:
		_grouser = unit
		target.died.connect(_on_target_died)
		if KeepsakeVfx.enabled():
			_hold = ClampHold.new()
			_hold.grouser = unit
			_hold.target = target
			_hold.z_index = 12
			unit.get_tree().current_scene.add_child(_hold)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(target) and target.died.is_connected(_on_target_died):
			target.died.disconnect(_on_target_died)
		if is_instance_valid(_hold):
			_hold.queue_free()

	func _wrapping() -> bool:
		return is_instance_valid(target) and target.alive

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0 or not _wrapping():
			unit.remove_status(self)
			return
		if unit.target != target and target.is_targetable():
			unit.target = target

	## He stays put while it's within reach; if something knocks it out of reach, he follows.
	func blocks_movement(unit: BattleUnit) -> bool:
		return _wrapping() and unit.grid.get_distance(unit.cell, target.cell) <= unit.attack_range

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		if _wrapping() and unit.attack_target == target:
			return Squeeze.new(unit, gambit.squeeze_share)
		return null

	func _on_target_died(_dead: BattleUnit) -> void:
		if gambit.heal_on_kill > 0.0 and is_instance_valid(_grouser) and _grouser.alive:
			_grouser.heal(_grouser.max_health * gambit.heal_on_kill, _grouser.get_instance_id(), true, true, gambit)


## A constricting squeeze: extra Might damage equal to Share of the target's max health.
class Squeeze extends HitEffect:
	var grouser   # untyped: may be freed
	var credit_id: int
	var share: float

	func _init(p_grouser: BattleUnit, p_share: float) -> void:
		grouser = p_grouser
		credit_id = p_grouser.get_credit_id()
		share = p_share

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(target) or not target.alive or share <= 0.0:
			return
		var attacker := grouser as BattleUnit if is_instance_valid(grouser) else null
		var dealt := target.take_damage(target.max_health * share, 0, Stats.DamageType.MIGHT, false, attacker)
		target.get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, self)
		Coil.flash(target, WardShiftStatus.COLOR)   # the bands light up in his yellow


## Draws the wrap for as long as it lasts (Wrapped frees it): a dark segmented cable from
## Grouser to the target's Coil bands, straining a little.
class ClampHold extends Node2D:
	const DARK := Coil.Bands.DARK
	const CABLE := Coil.Bands.CABLE
	const SEGMENT := 8.0
	const GAP := 3.0
	var grouser   # untyped: either may be freed
	var target
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		if not is_instance_valid(grouser) or not is_instance_valid(target):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if not is_instance_valid(grouser) or not is_instance_valid(target):
			return
		var shake := Vector2(sin(_time * 40.0), cos(_time * 37.0)) * 1.0   # straining
		var from := to_local(grouser.global_position) + Vector2(0, -10)
		var to := to_local(target.global_position) + Vector2(0, -12) + shake
		var dir := (to - from).normalized()
		to -= dir * 14.0   # ends at the bands, not the target's middle
		draw_line(from, to, DARK, 6.0, true)
		var length := from.distance_to(to)
		var at := 0.0
		while at < length:
			var end := minf(at + SEGMENT, length)
			draw_line(from + dir * at, from + dir * end, CABLE, 4.0, true)
			at = end + GAP

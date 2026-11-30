class_name QuakingEffect
extends Passive
## An Ascension effect (Geomond, Quaking): after he plays his Gambit, his next Attacks
## attacks each send a surging quake Length Cells forward (toward his target, one cell
## wide): enemies it passes have Ward Change less of each Ward, and allies it passes Ward
## Change more, for Duration seconds (a new quake refreshes it rather than stacking).
## While those attacks are waiting, he has Range Bonus more attack range.

@export var attacks: int = 3
@export var length_cells: int = 3
@export var ward_change: float = 20.0
@export var duration: float = 4.0
@export var range_bonus: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(QuakingStatus.new(self))


class QuakingStatus extends Status:
	var effect: QuakingEffect
	var _left := 0

	func _init(p_effect: QuakingEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		if _left <= 0:
			unit.attack_range += effect.range_bonus   # the buffed attacks reach farther
		_left = effect.attacks

	func on_attack(unit: BattleUnit) -> void:
		if _left <= 0 or not is_instance_valid(unit.target):
			return
		_left -= 1
		if _left == 0:
			unit.attack_range -= effect.range_bonus
		var origin := unit.global_position
		var dir := (unit.target.global_position - origin).normalized()
		if dir == Vector2.ZERO:
			return
		var spacing := unit.grid.cell_spacing()
		var length := effect.length_cells * spacing + spacing * 0.5
		var half := spacing * 0.5
		QuakeArcs.play(unit, dir, length)
		for node in unit.get_tree().get_nodes_in_group("units"):
			var other := node as BattleUnit
			if other == null or other == unit or not other.alive \
					or not SlamGambit.in_rectangle(other.global_position, origin, dir, length, half):
				continue
			var change := effect.ward_change if other.team == unit.team else -effect.ward_change
			var time := effect.duration if other.team == unit.team else effect.duration * other.debuff_multiplier()
			QuakeWards.give(other, unit.get_instance_id(), change, time)


## Each Ward changed by `change` for a while; one per unit per Geomond, refreshed by a new quake.
class QuakeWards extends Status:
	var source_id: int
	var change: float
	var time_left: float

	static func give(unit: BattleUnit, p_source_id: int, p_change: float, p_time: float) -> void:
		for status in unit.statuses:
			if status is QuakeWards and status.source_id == p_source_id:
				status.change = p_change
				status.time_left = maxf(status.time_left, p_time)
				return
		var wards := QuakeWards.new()
		wards.source_id = p_source_id
		wards.change = p_change
		wards.time_left = p_time
		unit.add_status(wards)

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.MIGHT_WARD or stat == Stats.Stat.INSIGHT_WARD or stat == Stats.Stat.CELERITY_WARD:
			return value + change
		return value

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)


## The quake: shockwave arcs rolling forward along the line, then fading.
class QuakeArcs extends Node2D:
	var dir := Vector2.RIGHT
	var length := 100.0
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()

	static func play(unit: BattleUnit, p_dir: Vector2, p_length: float) -> void:
		if not KeepsakeVfx.enabled() or not unit.is_inside_tree():
			return
		var arcs := QuakeArcs.new()
		arcs.dir = p_dir
		arcs.length = p_length
		arcs.z_index = 12
		unit.get_parent().add_child(arcs)
		arcs.global_position = unit.global_position
		var tween := arcs.create_tween()
		tween.tween_property(arcs, "progress", 1.0, 0.35)
		tween.tween_callback(arcs.queue_free)

	func _draw() -> void:
		var angle := dir.angle()
		for i in 3:
			var at := length * progress - i * 16.0
			if at < 12.0:
				continue
			var alpha := (0.9 - i * 0.3) * (1.0 - progress * 0.5)
			draw_arc(dir * (at - 14.0), 16.0, angle - 0.9, angle + 0.9, 12, Color(0.9, 0.78, 0.55, alpha), 2.5, true)

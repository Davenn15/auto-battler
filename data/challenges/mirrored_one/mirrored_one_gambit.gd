class_name MirroredOneGambit
extends Gambit
## The Mirrored One's Gambit (Challenge: Survive). Each cast plays the next of three, then
## it starts over:
##   1. A cone toward its target: Cone Damage, split evenly between every enemy it hits.
##   2. Rapid attacks on its target, each Breaking the target's Wards.
##   3. A channel firing shadowed glass shards at random enemies, ending with a power-up:
##      its attributes (Might, Celerity, Insight) rise by Power Up for the rest of combat,
##      compounding.
## In its overtime (see MirroredOnePassive) all of its damage is Pure.

@export_group("1: Cone")
## Total damage, split between every enemy hit.
@export var cone_damage: float = 1200.0
@export var cone_might_scaling: float = 4.0
@export var cone_range: int = 3
@export_range(10.0, 360.0, 1.0) var cone_angle: float = 100.0

@export_group("2: Rapid attacks")
@export var flurry_hits: int = 6
## Seconds between hits.
@export var flurry_interval: float = 0.12
@export var flurry_damage: float = 60.0
@export var flurry_might_scaling: float = 0.6
## Each hit Breaks each of the target's Wards by this much, for Break Duration seconds.
@export var flurry_break: float = 8.0
@export var flurry_break_duration: float = 6.0

@export_group("3: Glass shards")
@export var shards: int = 12
## Seconds between shards.
@export var shard_interval: float = 0.2
@export var shard_damage: float = 80.0
@export var shard_insight_scaling: float = 0.6
## When the channel ends: attributes x(1 + Power Up), compounding with each.
@export var power_up: float = 0.3

const COLOR := Color(0.85, 0.87, 1.0)
const CYCLE_META := &"mirror_cycle"


## The next of its three Gambits (0, 1 or 2).
static func step_of(caster: BattleUnit) -> int:
	return int(caster.get_meta(CYCLE_META, 0)) % 3


func can_use(caster: BattleUnit) -> bool:
	return _nearest_enemy(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var step := step_of(caster)
	caster.set_meta(CYCLE_META, step + 1)
	match step:
		0:
			_cone(caster)
		1:
			caster.add_status(FlurryStatus.new(self))
		2:
			caster.add_status(ShardChannel.new(self))


## Pure in overtime, Might otherwise (Insight for the shards).
static func damage_type(caster: BattleUnit, normal: int) -> int:
	return Stats.DamageType.PURE if MirroredOnePassive.in_overtime(caster) else normal


# ---------- 1: Cone ----------

func _cone(caster: BattleUnit) -> void:
	var target := caster.target if caster._is_valid_target(caster.target) else _nearest_enemy(caster)
	if target == null:
		return
	var aim := (target.global_position - caster.global_position).normalized()
	if aim == Vector2.ZERO:
		aim = Vector2.DOWN
	var hit: Array[BattleUnit] = []
	var half := deg_to_rad(cone_angle / 2.0)
	for unit in _enemies(caster):
		var to := unit.global_position - caster.global_position
		if caster.grid.get_distance(caster.cell, unit.cell) <= cone_range \
				and (to.length() < 1.0 or absf(aim.angle_to(to)) <= half):
			hit.append(unit)
	_cone_visual(caster, aim)
	if hit.is_empty():
		return
	var total := Stats.scaled(cone_damage, cone_might_scaling, caster.get_stat(Stats.Stat.MIGHT))
	var each := total / hit.size()
	for unit in hit:
		_hit(caster, unit, each, damage_type(caster, Stats.DamageType.MIGHT))


func _cone_visual(caster: BattleUnit, aim: Vector2) -> void:
	if SimMode.active:
		return
	var radius := cone_range * caster.grid.cell_spacing()
	var half := deg_to_rad(cone_angle / 2.0)
	var points := PackedVector2Array([Vector2.ZERO])
	for i in 17:
		var a := aim.angle() - half + half * 2.0 * float(i) / 16.0
		points.append(Vector2(cos(a), sin(a)) * radius)
	var wedge := Polygon2D.new()
	wedge.polygon = points
	wedge.color = Color(COLOR, 0.5)
	wedge.z_index = 10
	caster.get_tree().current_scene.add_child(wedge)
	wedge.global_position = caster.global_position
	var tween := wedge.create_tween()
	tween.tween_property(wedge, "modulate:a", 0.0, 0.3)
	tween.tween_callback(wedge.queue_free)


# ---------- Shared ----------

## One hit of Gambit damage from `caster` to `target`.
func _hit(caster: BattleUnit, target: BattleUnit, amount: float, type: int) -> float:
	if not is_instance_valid(target) or not target.alive:
		return 0.0
	BattleUnit.gambit_hit_next(caster, target)
	var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, amount), 0, type)
	BattleUnit.gambit_damage_dealt(caster, target, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_instance_id(), dealt, true, self)
	return dealt


func _enemies(caster: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable():
			result.append(unit)
	return result


func _nearest_enemy(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := INF
	for unit in _enemies(caster):
		var d := caster.global_position.distance_squared_to(unit.global_position)
		if d < best_distance:
			best_distance = d
			best = unit
	return best


# ---------- 2: Rapid attacks ----------

## Hits its target Flurry Hits times, one every Flurry Interval, held in place meanwhile.
class FlurryStatus extends Status:
	var gambit: MirroredOneGambit
	var left := 0
	var _wait := 0.0
	var _target: BattleUnit

	func _init(p_gambit: MirroredOneGambit) -> void:
		gambit = p_gambit
		left = p_gambit.flurry_hits
		source_name = p_gambit.gambit_name

	func on_applied(unit: BattleUnit) -> void:
		_target = unit.target if unit._is_valid_target(unit.target) else gambit._nearest_enemy(unit)
		unit.lock_for(0.1)

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive:
			return
		_wait -= delta
		while _wait <= 0.0 and left > 0:
			if not unit._is_valid_target(_target):
				_target = gambit._nearest_enemy(unit)
			if _target == null:
				left = 0
				break
			var amount := Stats.scaled(gambit.flurry_damage, gambit.flurry_might_scaling, unit.get_stat(Stats.Stat.MIGHT))
			gambit._hit(unit, _target, amount, MirroredOneGambit.damage_type(unit, Stats.DamageType.MIGHT))
			if is_instance_valid(_target) and _target.alive:
				_target.add_status(WardBreak.new(gambit.flurry_break, gambit.flurry_break_duration * _target.crowd_control_multiplier()))
			left -= 1
			_wait += gambit.flurry_interval
		if left <= 0:
			unit.remove_status(self)
			return
		unit.lock_for(0.1)


## Breaks every Ward by Amount for Duration seconds. Each hit adds its own.
class WardBreak extends Status:
	var amount := 0.0
	var left := 0.0

	func _init(p_amount: float, p_duration: float) -> void:
		amount = p_amount
		left = p_duration
		source_name = "The Mirrored One"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, delta: float) -> void:
		left -= delta
		if left <= 0.0:
			unit.remove_status(self)

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat in [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]:
			return value - amount
		return value


# ---------- 3: Glass shards ----------

## Fires Shards shadowed glass shards at random enemies, one every Shard Interval, held in
## place meanwhile; then powers up.
class ShardChannel extends Status:
	var gambit: MirroredOneGambit
	var left := 0
	var _wait := 0.0

	func _init(p_gambit: MirroredOneGambit) -> void:
		gambit = p_gambit
		left = p_gambit.shards
		source_name = p_gambit.gambit_name

	func on_applied(unit: BattleUnit) -> void:
		unit.lock_for(0.1)

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive:
			return
		_wait -= delta
		while _wait <= 0.0 and left > 0:
			var enemies := gambit._enemies(unit)
			if not enemies.is_empty():
				var target: BattleUnit = CombatRng.pick(enemies)
				var amount := Stats.scaled(gambit.shard_damage, gambit.shard_insight_scaling, unit.get_stat(Stats.Stat.INSIGHT))
				gambit._hit(unit, target, amount, MirroredOneGambit.damage_type(unit, Stats.DamageType.INSIGHT))
				_shard_visual(unit, target)
			left -= 1
			_wait += gambit.shard_interval
		if left <= 0:
			unit.add_status(PowerUp.new(gambit.power_up))
			if not SimMode.active:
				unit.show_float_text("Power Up", MirroredOneGambit.COLOR)
			unit.remove_status(self)
			return
		unit.lock_for(0.1)

	func _shard_visual(unit: BattleUnit, target: BattleUnit) -> void:
		if SimMode.active:
			return
		var line := Line2D.new()
		line.width = 3.0
		line.default_color = Color(0.25, 0.25, 0.35, 0.9)
		line.points = PackedVector2Array([unit.global_position, target.global_position])
		line.z_index = 10
		unit.get_tree().current_scene.add_child(line)
		var tween := line.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.25)
		tween.tween_callback(line.queue_free)


## Its attributes x(1 + Share) for the rest of combat. Each power-up adds another, so they
## compound.
class PowerUp extends Status:
	var share := 0.3

	func _init(p_share: float) -> void:
		share = p_share
		source_name = "Power Up"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat in [Stats.Stat.MIGHT, Stats.Stat.CELERITY, Stats.Stat.INSIGHT]:
			return value * (1.0 + share)
		return value

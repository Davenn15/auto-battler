class_name MonolithPassive
extends Passive
## The Monolith (Challenge: Excel) stands still, never attacks and can't be killed or
## moved. Every Pulse Every Damage it takes, it pulses (see ChallengeSettings): each of its
## Wards is Bolstered for the rest of the fight, and every enemy takes damage, more the
## closer it stands.

const COLOR := Color(0.56, 0.48, 1.0)
## The Challenge's round growth for pulse damage (set by ChallengeDirector).
const SCALE_META := &"challenge_scale"
## Damage it has taken this fight (the Excel score).
const TAKEN_META := &"monolith_taken"


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(MonolithStatus.new())


## Back to full health once below half: a challenge enemy's health never runs out, so
## damage to it always lands in full (the score counts damage, not health lost).
static func refill(unit: BattleUnit) -> void:
	if unit.health < unit.max_health * 0.5:
		unit.health = unit.max_health
		unit._update_health_bar()


static func damage_taken(unit: BattleUnit) -> float:
	return unit.get_meta(TAKEN_META, 0.0) if is_instance_valid(unit) else 0.0


class MonolithStatus extends Status:
	var _since_pulse := 0.0
	var _pulses := 0

	func _init() -> void:
		source_name = "Pulse"

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		unit.lock_for(0.1)

	func tick(unit: BattleUnit, _delta: float) -> void:
		unit.lock_for(0.1)   # never moves or attacks
		MonolithPassive.refill(unit)

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		match stat:
			Stats.Stat.IMMOVABILITY:
				return maxf(value, 100.0)
			Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD:
				return value + _pulses * Challenge.settings().excel_pulse_wards
		return value

	func prevents_death(_unit: BattleUnit) -> bool:
		return true

	func on_damage_taken(unit: BattleUnit, dealt: float, _source_id: int) -> void:
		if dealt <= 0.0:
			return
		unit.set_meta(TAKEN_META, MonolithPassive.damage_taken(unit) + dealt)
		_since_pulse += dealt
		var every := Challenge.settings().excel_pulse_every_damage
		while every > 0.0 and _since_pulse >= every:
			_since_pulse -= every
			_pulse(unit)

	func _pulse(unit: BattleUnit) -> void:
		_pulses += 1
		var s := Challenge.settings()
		var scale: float = unit.get_meta(MonolithPassive.SCALE_META, 1.0)
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or not enemy.alive or enemy.team == unit.team:
				continue
			var distance := unit.grid.get_distance(unit.cell, enemy.cell)
			var t := clampf(float(distance) / maxf(float(s.excel_pulse_range), 1.0), 0.0, 1.0)
			var amount := lerpf(s.excel_pulse_damage_max, s.excel_pulse_damage_min, t) * scale
			var dealt := enemy.take_damage(amount, 0, Stats.DamageType.INSIGHT)
			unit.get_tree().call_group("damage_tracker", "record_damage", unit.get_instance_id(), dealt, true, self)
		if not SimMode.active:
			_pulse_visual(unit)

	func _pulse_visual(unit: BattleUnit) -> void:
		var ring := Line2D.new()
		ring.width = 3.0
		ring.default_color = Color(MonolithPassive.COLOR, 0.8)
		var points := PackedVector2Array()
		for i in 33:
			points.append(Vector2.from_angle(TAU * i / 32.0) * 20.0)
		ring.points = points
		ring.z_index = 10
		unit.get_tree().current_scene.add_child(ring)
		ring.global_position = unit.global_position
		var reach := Challenge.settings().excel_pulse_range * unit.grid.cell_spacing() / 20.0
		var tween := ring.create_tween().set_parallel(true)
		tween.tween_property(ring, "scale", Vector2.ONE * reach, 0.45)
		tween.tween_property(ring, "modulate:a", 0.0, 0.45)
		tween.chain().tween_callback(ring.queue_free)

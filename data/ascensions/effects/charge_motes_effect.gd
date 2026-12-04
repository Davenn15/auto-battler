class_name ChargeMotesEffect
extends Passive
## An Ascension effect (Neutral Magician): for every Charge Per Motes Charge the unit spends
## on its Gambit (the whole bar, each cast; leftover counts toward the next), it sends a
## healing mote to its nearest ally and a harming mote to its nearest enemy. They fly out one
## pair after another, and heal or hurt (Insight damage) when they arrive.

## Charge spent for each pair of motes.
@export var charge_per_motes: float = 20.0
## Each healing mote: Heal plus Heal Insight Scaling x the unit's Insight.
@export var heal: float = 30.0
@export var heal_insight_scaling: float = 0.3
## Each harming mote: Damage plus Damage Insight Scaling x the unit's Insight, as Insight damage.
@export var damage: float = 30.0
@export var damage_insight_scaling: float = 0.3

const HEAL_COLOR := Color("66f08a")
const HARM_COLOR := Color("ff5a6a")
## Seconds between one pair of motes and the next.
const GAP := 0.12


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(MotesStatus.new(self))


## The unit's nearest living ally (not itself; itself if it has none) or enemy, or null.
static func nearest(unit: BattleUnit, ally: bool) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := INF
	for node in unit.get_tree().get_nodes_in_group("units"):
		var other := node as BattleUnit
		if other == null or other == unit or not other.alive or not other.is_inside_tree():
			continue
		if (other.team == unit.team) != ally or (not ally and not other.is_targetable()):
			continue
		var distance := unit.global_position.distance_squared_to(other.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	if best == null and ally:
		return unit
	return best


## Counts the Charge the unit spends and sends the motes it has earned.
class MotesStatus extends Status:
	var effect: ChargeMotesEffect
	var spent := 0.0   # Charge spent toward the next pair

	func _init(p_effect: ChargeMotesEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit(unit: BattleUnit) -> void:
		spent += unit.max_charge
		var each := maxf(effect.charge_per_motes, 1.0)
		var pairs := 0
		while spent >= each:
			spent -= each
			pairs += 1
		var insight := unit.get_stat(Stats.Stat.INSIGHT)
		var heal_amount := Stats.scaled(effect.heal, effect.heal_insight_scaling, insight)
		var harm_amount := Stats.scaled(effect.damage, effect.damage_insight_scaling, insight)
		for i in pairs:
			Mote.send(unit, true, heal_amount, i * ChargeMotesEffect.GAP, self)
			Mote.send(unit, false, harm_amount, i * ChargeMotesEffect.GAP, self)


## One mote: picks the nearest ally or enemy when it sets off, flies to it, and heals or
## hurts it on arrival. Moves in physics time, so fights play out the same at any frame rate.
class Mote extends Node2D:
	const SPEED := 300.0
	const RADIUS := 3.5
	const TRAIL := 4
	var caster_id := 0
	var credit_id := 0
	var team := 0
	var healing := true
	var amount := 0.0
	var delay := 0.0
	var source   # the status, for the meter
	var target   # untyped: may be freed
	var _trail: Array[Vector2] = []

	static func send(unit: BattleUnit, p_healing: bool, p_amount: float, p_delay: float, p_source) -> void:
		var mote := Mote.new()
		mote.caster_id = unit.get_instance_id()
		mote.credit_id = unit.get_credit_id()
		mote.team = unit.team
		mote.healing = p_healing
		mote.amount = p_amount
		mote.delay = p_delay
		mote.source = p_source
		mote.z_index = 14
		mote.visible = false
		unit.get_parent().add_child(mote)
		mote.global_position = unit.global_position + Vector2(0, -12)

	func _physics_process(delta: float) -> void:
		if delay > 0.0:
			delay -= delta
			if delay > 0.0:
				return
		var caster := instance_from_id(caster_id) as BattleUnit if is_instance_id_valid(caster_id) else null
		if target == null:   # sets off: picks its target now
			if caster == null or not caster.alive:
				queue_free()
				return
			global_position = caster.global_position + Vector2(0, -12)
			target = ChargeMotesEffect.nearest(caster, healing)
			if target == null:
				queue_free()
				return
			visible = KeepsakeVfx.enabled()
		if not is_instance_valid(target) or not target.alive:
			queue_free()
			return
		var goal: Vector2 = target.global_position + Vector2(0, -10)
		var to := goal - global_position
		_trail.push_front(global_position)
		if _trail.size() > TRAIL:
			_trail.pop_back()
		if to.length() <= SPEED * delta:
			_arrive(target, caster)
			queue_free()
			return
		global_position += to.normalized() * SPEED * delta
		if visible:
			queue_redraw()

	func _arrive(unit: BattleUnit, caster: BattleUnit) -> void:
		if healing:
			unit.heal(amount, credit_id, false, false, source)
		else:
			var dealt := unit.take_damage(BattleUnit.damage_bonus(credit_id, unit, amount), 0, Stats.DamageType.INSIGHT, false, caster)
			unit.get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, source)

	func _draw() -> void:
		var color := ChargeMotesEffect.HEAL_COLOR if healing else ChargeMotesEffect.HARM_COLOR
		for i in _trail.size():   # a short fading trail
			var fade := 1.0 - float(i + 1) / float(TRAIL + 1)
			draw_circle(to_local(_trail[i]), RADIUS * (0.4 + 0.4 * fade), Color(color, 0.45 * fade))
		draw_circle(Vector2.ZERO, RADIUS + 2.0, Color(color, 0.25))   # glow
		draw_circle(Vector2.ZERO, RADIUS, color)
		draw_circle(Vector2(-1, -1), RADIUS * 0.4, Color(1, 1, 1, 0.7))   # highlight

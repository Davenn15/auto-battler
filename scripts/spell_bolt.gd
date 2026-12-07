class_name SpellBolt
extends Node2D
## A Parried Gambit hit sent back (Counterspell): a little spell bolt that flies from the
## unit that Parried it to the caster and deals the rest of the hit there. Like a Parried
## shot, it rolls for Wrack again at the Parrying unit's Wrack Chance, carries no Hit
## Effects, and its damage belongs to the Parrying unit ("Parry" on the meter).

const SPEED := 650.0          # pixels per second
const HIT_DISTANCE := 10.0
const RISE := Vector2(0, -14)   # from a unit's feet to its middle
const CORE_COLOR := Color(0.95, 0.9, 1.0)
const GLOW_COLOR := Color(0.7, 0.55, 1.0)
const TRAIL := 6

var from_id := 0
var to_id := 0
var credit_id := 0
var amount := 0.0
var wrack_level := 0
var damage_type := Stats.DamageType.INSIGHT
var ignore_ward := false
var _trail: Array[Vector2] = []


## Sends `amount` of a Parried Gambit hit from `by` back at `at`.
static func launch(by: BattleUnit, at: BattleUnit, p_amount: float, p_wrack_level: int,
		p_damage_type: int, p_ignore_ward: bool) -> void:
	if not is_instance_valid(by) or not by.is_inside_tree() or not is_instance_valid(at):
		return
	var bolt := SpellBolt.new()
	bolt.from_id = by.get_instance_id()
	bolt.to_id = at.get_instance_id()
	bolt.credit_id = by.get_credit_id()
	bolt.amount = p_amount
	bolt.wrack_level = p_wrack_level
	bolt.damage_type = p_damage_type
	bolt.ignore_ward = p_ignore_ward
	var rolled := Stats.roll_wrack(by.get_stat(Stats.Stat.WRACK_CHANCE))
	if rolled > bolt.wrack_level:   # only the extra levels add damage
		bolt.amount *= Stats.wrack_multiplier(rolled - bolt.wrack_level, by.get_stat(Stats.Stat.WRACK_DAMAGE))
		bolt.wrack_level = rolled
	bolt.z_index = 12
	by.get_parent().add_child(bolt)
	bolt.global_position = by.global_position + RISE


func _physics_process(delta: float) -> void:
	var target := instance_from_id(to_id) as BattleUnit
	if target == null or not target.alive:
		queue_free()
		return
	var aim := target.global_position + RISE
	var step := SPEED * delta
	if global_position.distance_to(aim) <= maxf(step, HIT_DISTANCE):
		_hit(target)
		queue_free()
		return
	_trail.push_front(global_position)
	if _trail.size() > TRAIL:
		_trail.pop_back()
	global_position = global_position.move_toward(aim, step)
	if KeepsakeVfx.enabled():
		queue_redraw()


func _hit(target: BattleUnit) -> void:
	var by := instance_from_id(from_id) as BattleUnit
	var attacker: BattleUnit = by if by != null and by.alive else null
	if attacker == null:
		BattleUnit.set_damage_source(credit_id, target)   # still the Parrying unit's, for Kills
	var dealt := target.take_damage(amount, wrack_level, damage_type, ignore_ward, attacker)
	target.get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, "Parry")


func _draw() -> void:
	for i in _trail.size():
		var fade := 1.0 - float(i + 1) / float(TRAIL + 1)
		draw_circle(to_local(_trail[i]), 3.5 * fade, Color(GLOW_COLOR, 0.5 * fade))
	draw_circle(Vector2.ZERO, 6.0, Color(GLOW_COLOR, 0.35))
	draw_circle(Vector2.ZERO, 3.5, CORE_COLOR)

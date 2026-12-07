class_name ElectromiteStatus
extends Status
## Electromites on a unit (Electro-Hive): a pool of Celerity damage dealt evenly over the
## time left, a hit every TICK_TIME seconds. Its Celerity Ward reduces each hit. Another
## swarm landing adds its damage to what's left and restarts the time. A running number
## shows the damage, and the swarm's bolts buzz over the unit while it lasts.

const TICK_TIME := 0.5
const COLOR := Color(0.95, 0.8, 0.15)   # Celerity's damage colour, for the running number

var total := 0.0       # damage still to deal (before Wards)
var time_left := 0.0
var source_id := 0
var _until_tick := TICK_TIME
var _fx: Node2D


static func apply(target: BattleUnit, amount: float, duration: float, p_source_id: int) -> void:
	if not is_instance_valid(target) or not target.alive or amount <= 0.0:
		return
	for status in target.statuses:
		if status is ElectromiteStatus:
			status.total += amount
			status.time_left = duration
			status.source_id = p_source_id
			return
	var mites := ElectromiteStatus.new()
	mites.total = amount
	mites.time_left = duration
	mites.source_id = p_source_id
	mites.source_name = ElectroHiveEffect.SOURCE
	target.add_status(mites)


## Someone else's debuff: never stops the carrier gaining Charge.
func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func get_pending_damage(_unit: BattleUnit) -> float:
	return total


func on_applied(unit: BattleUnit) -> void:
	if not KeepsakeVfx.enabled():
		return
	_fx = MitesFx.new()
	_fx.position = ElectromiteSwarm.RISE
	_fx.z_index = 12
	unit.add_child(_fx)


func on_removed(_unit: BattleUnit) -> void:
	if is_instance_valid(_fx):
		_fx.queue_free()


func tick(unit: BattleUnit, delta: float) -> void:
	if not unit.alive:
		return
	_until_tick -= delta
	if _until_tick > 0.0:
		return
	_until_tick += TICK_TIME
	var ticks_left := maxf(ceilf(time_left / TICK_TIME - 0.001), 1.0)
	var step := total / ticks_left
	time_left -= TICK_TIME
	total -= step
	var hit := step * Stats.ward_multiplier(unit.get_stat(Stats.Stat.CELERITY_WARD))
	BattleUnit.set_damage_source(source_id, unit)   # for Kills and Takedowns
	var dealt := unit.take_warded_damage(hit, false, Stats.DamageType.CELERITY)
	if dealt > 0.0:
		unit.add_running_damage("electromites", dealt, COLOR)
		if source_id != 0:
			unit.get_tree().call_group("damage_tracker", "record_damage", source_id, dealt, true, ElectroHiveEffect.SOURCE)
	if time_left <= 0.001 or total <= 0.001:
		unit.remove_status(self)


class MitesFx extends Node2D:
	var _time := 0.0

	func _process(delta: float) -> void:
		_time += delta
		queue_redraw()

	func _draw() -> void:
		ElectromiteSwarm.draw_bolts(self, _time, 0.8)

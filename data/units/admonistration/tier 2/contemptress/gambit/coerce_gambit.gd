class_name CoerceGambit
extends Gambit
## Contemptress's Gambit: Orders her nearest ally (see Orders) to attack her target for
## Duration seconds, granting it Celerity for that long.
## A (Claw Damage above 0): the Ordered ally gains Hit Effect: spectral claws dealing Claw
## Damage + Claw Celerity Scaling x Contemptress's Celerity as Celerity damage, for the
## same time. A1 (Claw Charge above 0): each claw also gives Contemptress that much Charge.
## A2 (Claw Reave above 0): each claw also Reaves the enemy by that share for Reave Duration.

@export var celerity: float = 30.0
@export var duration: float = 4.0
@export var claw_damage: float = 0.0
@export var claw_celerity_scaling: float = 0.0
@export var claw_charge: float = 0.0
@export_range(0.0, 1.0, 0.01) var claw_reave: float = 0.0
@export var reave_duration: float = 0.0

const COLOR := Color(0.85, 0.35, 0.6)


func can_use(caster: BattleUnit) -> bool:
	return caster._is_valid_target(caster.target) and _ally(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster._is_valid_target(caster.target):
		return
	var ally := _ally(caster)
	if ally == null:
		return
	var time := caster.support_duration(ally, duration, true)
	KeepsakeVfx.burst(ally, COLOR)
	ally.add_status(TimedStatStatus.new(Stats.Stat.CELERITY, celerity, time))
	for old in ally.statuses.duplicate():
		if old is OrderedStatus:
			ally.remove_status(old)
	var claw: Dictionary = {}
	if claw_damage > 0.0 or claw_celerity_scaling > 0.0:
		claw = {
			"damage": Stats.scaled(claw_damage, claw_celerity_scaling, caster.get_stat(Stats.Stat.CELERITY)),
			"charge": claw_charge, "reave": claw_reave, "reave_duration": reave_duration,
		}
	ally.add_status(OrderedStatus.new(caster, caster.target, time, claw))
	Orders.give(ally, caster)


## Her nearest ally (never herself), or null.
func _ally(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_dist := INF
	for node in caster.get_tree().get_nodes_in_group("units"):
		var ally := node as BattleUnit
		if ally == null or ally == caster or not ally.alive or ally.team != caster.team or not ally.active:
			continue
		var d := caster.grid.get_distance(caster.cell, ally.cell)
		if d < best_dist:
			best_dist = d
			best = ally
	return best


## Ordered by Contemptress: attacks her chosen enemy (moving to reach it) until the time runs
## out or that enemy is gone. With A, its attacks also carry spectral claws for that time.
class OrderedStatus extends Status:
	var by          # untyped: may be freed
	var mark        # the enemy it must attack; untyped: may be freed
	var time_left: float
	var claw: Dictionary

	func _init(p_by: BattleUnit, p_mark: BattleUnit, p_duration: float, p_claw: Dictionary) -> void:
		by = p_by
		mark = p_mark
		time_left = p_duration
		claw = p_claw

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if unit._is_valid_target(mark):
			unit.target = mark
		unit.show_float_text("Ordered", CoerceGambit.COLOR)

	func modify_target_choice(unit: BattleUnit, choice: BattleUnit, _exclude: BattleUnit) -> BattleUnit:
		if unit._is_valid_target(mark):
			return mark
		return choice

	func get_hit_effect(_unit: BattleUnit) -> HitEffect:
		if claw.is_empty():
			return null
		return ClawHit.new(by, claw)

	func tick(unit: BattleUnit, delta: float) -> void:
		if unit._is_valid_target(mark) and unit.target != mark:
			unit.target = mark
		time_left -= delta
		if time_left <= 0.0 or not unit._is_valid_target(mark):
			unit.remove_status(self)


## A: spectral claws on the Ordered ally's attacks, credited to Contemptress.
class ClawHit extends HitEffect:
	var by   # untyped: may be freed
	var claw: Dictionary

	func _init(p_by, p_claw: Dictionary) -> void:
		by = p_by
		claw = p_claw

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(target) or not target.alive:
			return
		var source: BattleUnit = by if is_instance_valid(by) else null
		KeepsakeVfx.burst(target, CoerceGambit.COLOR)
		var dealt := target.take_damage(claw["damage"], 0, Stats.DamageType.CELERITY, false, source)
		if source != null:
			target.get_tree().call_group("damage_tracker", "record_damage", source.get_credit_id(), dealt, false, null)
			if claw["charge"] > 0.0 and source.alive:
				source.gain_charge(claw["charge"])
		if claw["reave"] > 0.0 and target.alive:
			ReaveStatus.apply(target, "contemptress_claw", claw["reave"], claw["reave_duration"])

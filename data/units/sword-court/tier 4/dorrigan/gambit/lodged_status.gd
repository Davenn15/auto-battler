class_name LodgedStatus
extends Status
## Dorrigan's pureblade lodged in an enemy until it dies: every time it takes damage, from
## any source, it takes `extra_pure` of that again as Pure damage (Dorrigan's, as her
## Gambit's). With A it is also Reaved while the blade is in.

var caster_id := 0
var extra_pure := 0.15
var reave := 0.0
var gambit: Gambit   # for the damage meter
var _adding := false   # the extra hit itself doesn't add more
var _blade: Node2D


func _init(p_caster: BattleUnit, p_extra: float, p_reave: float, p_gambit: Gambit) -> void:
	caster_id = p_caster.get_instance_id()
	extra_pure = p_extra
	reave = p_reave
	gambit = p_gambit


## Lasts until the enemy dies; only Dorrigan's own Gambit statuses block her Charge.
func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func on_applied(unit: BattleUnit) -> void:
	if KeepsakeVfx.enabled():
		var blade := DorriganFx.LodgedBlade.new()
		blade.unit = unit
		blade.z_index = 5
		unit.add_child(blade)
		_blade = blade


func on_removed(_unit: BattleUnit) -> void:
	if is_instance_valid(_blade):
		_blade.queue_free()


func tick(unit: BattleUnit, _delta: float) -> void:
	if reave > 0.0:
		ReaveStatus.apply(unit, "Lodged", reave, ReaveStatus.LINGER)   # kept up while the blade is in


func on_damage_taken(unit: BattleUnit, dealt: float, _source_id: int) -> void:
	if _adding or extra_pure <= 0.0 or not unit.alive:
		return
	_adding = true
	var caster := instance_from_id(caster_id) as BattleUnit
	if is_instance_valid(caster):
		BattleUnit.set_damage_source(caster, unit)   # hers, for Kills and Takedowns
	var extra := unit.take_damage(dealt * extra_pure, 0, Stats.DamageType.PURE, true, null, true)
	if is_instance_valid(caster) and extra > 0.0:
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), extra, true, gambit)
	_adding = false


## The pureblade hurtles out into the dead enemy's nearest ally and lodges there (no damage).
func on_death(unit: BattleUnit) -> void:
	var caster := instance_from_id(caster_id) as BattleUnit
	var tracker := DorriganTracker.find(caster)
	if tracker == null:
		return
	tracker.lodged_deaths += 1
	tracker.lodged = null
	if not caster.alive or not unit.is_inside_tree():
		return
	var extra := extra_pure
	var p_reave := reave
	var p_gambit := gambit
	var lodge := func(enemy: BattleUnit) -> void:
		if is_instance_valid(caster) and caster.alive and enemy.alive and not LodgeGambit._is_lodged(enemy):
			enemy.add_status(LodgedStatus.new(caster, extra, p_reave, p_gambit))
	DorriganFx.jump_pureblade(caster, unit, lodge)

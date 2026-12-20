class_name DeprivedGambit
extends Gambit
## Paralegal B (Deprived): puts itself and the enemy within its attack range that has taken
## the least damage this combat to Sleep (see SleepStatus) for Sleep Time seconds. Damage
## of Wake Share of a sleeper's max health wakes it.
## B1 (Sap Celerity above 0): when the enemy wakes, Paralegal (if alive) Saps that much
## Celerity from it. B2 (Extra Targets): that many more enemies are put to Sleep.

@export var sleep_time: float = 3.0
@export_range(0.0, 1.0, 0.01) var wake_share: float = 0.15
@export var sap_celerity: float = 0.0
@export var extra_targets: int = 0


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var targets := _targets(caster)
	if targets.is_empty():
		return
	targets.sort_custom(func(a, b): return a.damage_taken < b.damage_taken)
	var control := caster.wrack_effect_multiplier(Stats.EffectKind.CONTROL)
	for target in targets.slice(0, 1 + extra_targets):
		_sleep(target, caster, sleep_time * control)
	_sleep(caster, null, sleep_time)


func _sleep(unit: BattleUnit, paralegal: BattleUnit, time: float) -> void:
	if unit.is_cc_immune():
		unit.show_float_text("Immune", Color(0.8, 0.8, 0.8))
		return
	for old in unit.statuses.duplicate():
		if old is SleepStatus:
			unit.remove_status(old)   # a new Sleep restarts it
	var sleep := DeprivedSleepStatus.new(time, unit.max_health * wake_share, 0.0)
	if paralegal != null:
		sleep.paralegal = paralegal
		sleep.sap_celerity = sap_celerity
	unit.add_status(sleep)


## Enemies within its attack range that can be targeted.
func _targets(caster: BattleUnit) -> Array:
	var found: Array = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= caster.attack_range:
			found.append(unit)
	return found


## Sleep that Saps Celerity for Paralegal (B1) when it ends, however it ends.
class DeprivedSleepStatus extends SleepStatus:
	var paralegal   # untyped: may be freed
	var sap_celerity := 0.0

	func on_removed(unit: BattleUnit) -> void:
		super.on_removed(unit)
		if sap_celerity <= 0.0 or not unit.alive:
			return
		if not is_instance_valid(paralegal) or not paralegal.alive:
			return
		Sap.stat(paralegal, unit, Stats.Stat.CELERITY, sap_celerity)
		unit.show_float_text("Sapped", Color(0.6, 0.85, 0.5))

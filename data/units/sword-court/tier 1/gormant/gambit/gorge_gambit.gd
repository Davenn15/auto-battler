class_name GorgeGambit
extends Gambit
## Gormant gorges: for Duration seconds he gains Regeneration and his attacks gain the
## Hit Effect: Bleed. Path A lengthens it and adds Wards; A2 adds Grit. Playing it again
## while it's running starts it over.

@export var duration: float = 5.0
## Extra health a second.
@export var regeneration: float = 25.0
## Bleed each attack hit adds.
@export var bleed_per_hit: float = 25.0
## Added to each Ward while it lasts (Path A).
@export var ward_bonus: float = 0.0
## Grit while it lasts (A2).
@export var grit: float = 0.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	for status in caster.statuses:
		if status is GorgeStatus:
			status.time_left = duration
			return
	caster.add_status(GorgeStatus.new(self, caster))


class GorgeStatus extends Status:
	const WARDS := [Stats.Stat.MIGHT_WARD, Stats.Stat.INSIGHT_WARD, Stats.Stat.CELERITY_WARD]
	var gambit: GorgeGambit
	var time_left: float
	var _hit: Bleed.BleedHit

	func _init(p_gambit: GorgeGambit, caster: BattleUnit) -> void:
		gambit = p_gambit
		time_left = p_gambit.duration
		_hit = Bleed.BleedHit.new(caster.get_instance_id(), p_gambit.bleed_per_hit)

	func on_applied(unit: BattleUnit) -> void:
		GormantFx.pool_on(unit)

	func on_removed(unit: BattleUnit) -> void:
		GormantFx.pool_off(unit)

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)

	func modify_health_regen(_unit: BattleUnit, regen: float) -> float:
		return regen + gambit.regeneration

	func get_hit_effect(_unit: BattleUnit) -> HitEffect:
		return _hit if gambit.bleed_per_hit > 0.0 else null

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if WARDS.has(stat):
			return value + gambit.ward_bonus
		if stat == Stats.Stat.GRIT:
			return value + gambit.grit
		return value

class_name ConfusedGambit
extends Gambit
## Puniform B (Confused): heals Heal Share of its max health and Bolsters its Insight Ward
## by Insight Ward for Duration seconds. B2 (Might Ward above 0): Bolsters its Might Ward too.

@export_range(0.0, 1.0, 0.01) var heal_share: float = 0.15
@export var insight_ward: float = 80.0
@export var might_ward: float = 0.0
@export var duration: float = 5.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	caster.heal(caster.max_health * heal_share, caster.get_credit_id(), true, true, self)
	KeepsakeVfx.heal_flash(caster)
	var time := caster.support_duration(caster, duration, true)
	caster.add_status(TimedStatStatus.new(Stats.Stat.INSIGHT_WARD, insight_ward, time))
	if might_ward > 0.0:
		caster.add_status(TimedStatStatus.new(Stats.Stat.MIGHT_WARD, might_ward, time))
	KeepsakeVfx.ward_circle(caster, time)

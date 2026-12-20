class_name TributeGambit
extends Gambit
## Matrimite's Gambit: recites a tribute to the Lovebugs' bond, giving them (see Lovebugs)
## Celerity for Duration seconds.
## A (Shield above 0): also Shields them for Shield + Shield Insight Scaling x Matrimite's
## Insight, for the same time.

@export var celerity: float = 25.0
@export var duration: float = 4.0
@export var shield: float = 0.0
@export var shield_insight_scaling: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return not Lovebugs.members(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var amount := Stats.scaled(shield, shield_insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	for bug in Lovebugs.members(caster):
		var time := caster.support_duration(bug, duration, true)
		KeepsakeVfx.burst(bug, Lovebugs.COLOR)
		bug.add_status(TimedStatStatus.new(Stats.Stat.CELERITY, celerity, time))
		if amount > 0.0:
			bug.add_shield(amount, duration, caster.get_credit_id(), false, true, self)

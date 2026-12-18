class_name SerratedGambit
extends Gambit
## Glaive spins like a sawblade for Duration seconds, damaging every enemy next to him every
## Tick Time seconds. While spinning he can't attack or gain Charge, but he can still move
## (see SpinStatus).
##   B1: +Insight Bonus Insight while spinning, and he can gain Charge while spinning.
##   B2: each spin hit inflicts Bleed.
## Each tick = Damage + Might Scaling x Might, fixed when cast.

@export var duration: float = 3.5
@export var radius_cells: int = 1
## Seconds between spin hits.
@export var tick_time: float = 0.25
@export var damage: float = 15.0
@export var might_scaling: float = 0.15
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 2
## B1: Insight while spinning, and Charge while spinning.
@export var insight_bonus: float = 0.0
@export var charge_while_spinning: bool = false
## B2: Bleed each spin hit inflicts.
@export var bleed: float = 0.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	for status in caster.statuses.duplicate():
		if status is SpinStatus:
			caster.remove_status(status)
	var spin := SpinStatus.new(duration, radius_cells, tick_time,
			Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT)), damage_type)
	spin.insight_bonus = insight_bonus
	spin.charge_ok = charge_while_spinning
	spin.bleed = bleed
	caster.add_status(spin)
	caster.show_float_text("Serrated", GlaiveRotor.ROTOR_COLOR)

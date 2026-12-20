class_name CharmGambit
extends Gambit
## Contemptress B (Charming): Charms the enemy within her attack range with the highest
## Might for Duration seconds: it's Ordered (see Orders) to attack its own allies.
## B2 (Silence above 0): it's also Silenced for the Charm's duration.

@export var duration: float = 3.0
@export var silence: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return _target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	var target := _target(caster)
	if target == null:
		return
	if target.is_cc_immune():
		target.show_float_text("Immune", Color(0.8, 0.8, 0.8))
		return
	var time := duration * caster.wrack_effect_multiplier(Stats.EffectKind.CONTROL, false, target)
	CharmStatus.charm(target, time)
	if silence > 0.0 and target.alive:
		Silence.apply(target, time)   # Silence applies its own crowd control resistance
	Orders.give(target, caster)


## The enemy within her attack range with the highest Might, or null.
func _target(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable() or unit.charmed > 0:
			continue
		if caster.grid.get_distance(caster.cell, unit.cell) > caster.attack_range:
			continue
		if best == null or unit.get_stat(Stats.Stat.MIGHT) > best.get_stat(Stats.Stat.MIGHT):
			best = unit
	return best

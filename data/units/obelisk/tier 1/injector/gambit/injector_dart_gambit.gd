class_name InjectorDartGambit
extends Gambit
## Injector conjures an injector dart that curves through the air to its target, dealing
## Damage + Insight Scaling x Insight Gambit damage (Might by default).
##   A: also fires a dart at the highest-health enemy in its attack range (Extra Darts 1).
##   A1: darts Silence for Silence Time seconds.
##   A2: a third dart at the lowest-health enemy in its attack range (Extra Darts 2).
## Extra darts never pick an enemy already being darted: they take the next one instead,
## and aren't fired if there's no one left.

@export var damage: float = 30.0
@export var insight_scaling: float = 0.5
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 0
## Extra darts: 1 = also the highest-health enemy in range, 2 = also the lowest-health one.
@export var extra_darts: int = 0
## A1: seconds each dart Silences its enemy for (0 = no Silence).
@export var silence_time: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return _main_target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var main := _main_target(caster)
	if main == null:
		return
	var targets: Array[BattleUnit] = [main]
	if extra_darts >= 1:
		var highest := _pick_in_range(caster, targets, true)
		if highest != null:
			targets.append(highest)
	if extra_darts >= 2:
		var lowest := _pick_in_range(caster, targets, false)
		if lowest != null:
			targets.append(lowest)
	var hit := Stats.scaled(damage, insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	for i in targets.size():
		var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
		var dart := InjectorDart.new()
		dart.setup(caster, targets[i], hit * caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE),
				damage_type, level, silence_time, -1.0 if i % 2 == 0 else 1.0, i * 0.06)
		caster.get_parent().add_child(dart)
		dart.global_position = caster.global_position + Vector2(0, -10)
	caster.show_float_text("Injector Dart", VirusDosePassive.LIGHT)


## Its target, or the nearest enemy if it has none.
func _main_target(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if is_instance_valid(target) and target.alive and target.team != caster.team and target.is_targetable():
		return target
	var best: BattleUnit = null
	var best_distance := 999999
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		var distance := caster.grid.get_distance(caster.cell, unit.cell)
		if distance < best_distance:
			best_distance = distance
			best = unit
	return best


## The highest (or lowest) health enemy within its attack range that isn't in `taken`.
func _pick_in_range(caster: BattleUnit, taken: Array[BattleUnit], highest: bool) -> BattleUnit:
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable() or taken.has(unit):
			continue
		if caster.grid.get_distance(caster.cell, unit.cell) > caster.attack_range:
			continue
		if best == null or (unit.health > best.health if highest else unit.health < best.health):
			best = unit
	return best

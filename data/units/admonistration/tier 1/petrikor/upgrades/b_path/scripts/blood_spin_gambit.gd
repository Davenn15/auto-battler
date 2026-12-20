class_name BloodSpinGambit
extends Gambit
## Petrikor B (Wounded): spins, splashing blood on every enemy within Radius hexes: deals
## Damage + Insight Scaling x Insight as Insight damage, and for Duration seconds each one
## takes Share of its own max health as Pure damage every second (Petrikor's passive).

@export var radius: int = 1
@export var damage: float = 40.0
@export var insight_scaling: float = 0.3
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 1
@export_range(0.0, 0.2, 0.001) var share: float = 0.01
@export var duration: float = 4.0

const BLOOD_COLOR := Color(0.55, 0.05, 0.15)


func can_use(caster: BattleUnit) -> bool:
	return not _targets(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	KeepsakeVfx.burst(caster, BLOOD_COLOR)
	var hit := Stats.scaled(damage, insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	var wrack := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	for target in _targets(caster):
		KeepsakeVfx.burst(target, BLOOD_COLOR)
		BattleUnit.gambit_hit_next(caster, target)
		var dealt: float = target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
		BattleUnit.gambit_damage_dealt(caster, target, dealt)
		caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_credit_id(), dealt, true, self)
		if target.alive:
			_splash(target, caster)


## Puts (or restarts) the blood debuff on `target`.
func _splash(target: BattleUnit, caster: BattleUnit) -> void:
	for status in target.statuses:
		if status is OozingPassive.OozeTickStatus and status.source == caster:
			status.time_left = maxf(status.time_left, duration * target.debuff_multiplier())
			return
	target.add_status(OozingPassive.OozeTickStatus.new(share, caster, duration))


func _targets(caster: BattleUnit) -> Array:
	var found: Array = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and caster.grid.get_distance(caster.cell, unit.cell) <= radius:
			found.append(unit)
	return found

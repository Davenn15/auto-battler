class_name HardeningGambit
extends Gambit
## Firewall's base Gambit: gains a Shield + Shield Insight Scaling x Insight shield and
## Reduction damage reduction, both for Duration seconds.
##   A1: also Immovability Immovability while the reduction lasts.

@export var shield: float = 300.0
@export var shield_insight_scaling: float = 1.0
@export var duration: float = 4.0
@export_range(0.0, 1.0, 0.05) var reduction: float = 0.3
@export var immovability: float = 0.0


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var amount := Stats.scaled(shield, shield_insight_scaling, caster.get_stat(Stats.Stat.INSIGHT))
	caster.add_shield(amount, duration, caster.get_instance_id(), false, true, self)
	caster.add_status(Hardened.new(reduction, duration, immovability))
	caster.show_float_text("-%d%%" % roundi(reduction * 100.0), FirewallPassive.LIGHT)


## The damage reduction (and A1's Immovability) while it lasts, with a thick steel-blue
## ring and a steel-blue glow on Firewall.
class Hardened extends Status:
	const GLOW_KEY := "VfxFirewallHardened"
	var reduction: float
	var time_left: float
	var immovability: float
	var _ring: Node2D

	func _init(p_reduction: float, p_duration: float, p_immovability: float) -> void:
		reduction = p_reduction
		time_left = p_duration
		immovability = p_immovability

	func reduces_damage(_unit: BattleUnit) -> bool:
		return true

	func modify_incoming_damage(_unit: BattleUnit, damage: float) -> float:
		return damage * (1.0 - reduction)

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value + immovability if stat == Stats.Stat.IMMOVABILITY else value

	func on_applied(unit: BattleUnit) -> void:
		if not KeepsakeVfx.enabled():
			return
		KeepsakeVfx.set_glow(unit, GLOW_KEY, Color("5a7ab0"), 0.8)
		_ring = HardRing.new()
		_ring.z_index = 3
		unit.add_child(_ring)

	func on_removed(unit: BattleUnit) -> void:
		KeepsakeVfx.clear(unit, GLOW_KEY)
		if is_instance_valid(_ring):
			_ring.queue_free()

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)


class HardRing extends Node2D:
	func _draw() -> void:
		draw_arc(Vector2(0, -6), 25.0, 0.0, TAU, 40, Color(FirewallPassive.COLOR, 0.9), 3.0, true)

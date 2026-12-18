class_name IcyAuraEffect
extends Passive
## Deals damage to every nearby enemy once a second: Damage + Insight Scaling x Insight +
## Insight Ward Scaling x Insight Ward.

@export var damage: float = 30.0
@export var insight_scaling: float = 0.1
@export var insight_ward_scaling: float = 0.1
@export var radius_cells: int = 2
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 1
## Insight Ward Empower: enemies in the aura are Reaved this much (lasting a moment after).
@export var support_cut: float = 0.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Chill.new(self))


class Chill extends Status:
	var effect: IcyAuraEffect
	var _timer := 1.0

	func _init(p_effect: IcyAuraEffect) -> void:
		effect = p_effect

	func on_applied(unit: BattleUnit) -> void:
		KeepsakeVfx.snow_ring(unit, effect.radius_cells)

	func on_removed(unit: BattleUnit) -> void:
		KeepsakeVfx.clear(unit, "VfxSnow")

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active:
			return
		_timer -= delta
		if _timer > 0.0:
			return
		_timer += 1.0
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy != null and enemy.alive and enemy.team != unit.team \
					and unit.grid.get_distance(unit.cell, enemy.cell) <= effect.radius_cells:
				if effect.support_cut > 0.0:
					ReaveStatus.apply(enemy, "blizzard_%d" % unit.get_instance_id(), effect.support_cut, 1.0 + ReaveStatus.LINGER)   # refreshed every second
				var amount := Stats.scaled(effect.damage, effect.insight_scaling, unit.get_stat(Stats.Stat.INSIGHT)) \
						+ effect.insight_ward_scaling * unit.get_stat(Stats.Stat.INSIGHT_WARD)
				var dealt := enemy.take_damage(BattleUnit.damage_bonus(unit, enemy, amount), 0, effect.damage_type, false, null, false)
				enemy.add_running_damage("icy_%d" % unit.get_instance_id(), dealt, Stats.damage_color(effect.damage_type), 0, 1.25)
				unit.get_tree().call_group("damage_tracker", "record_damage", unit.get_instance_id(), dealt, true, self)

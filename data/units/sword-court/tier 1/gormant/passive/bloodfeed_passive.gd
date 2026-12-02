class_name BloodfeedPassive
extends Passive
## Gormant: heals for Heal Share of the Bleed damage every enemy within Range Cells of him
## takes (anyone's Bleed, like Cerceval's). A1 (BloodfeedBoostPassive) widens and deepens it.

@export_range(0.0, 2.0, 0.05) var heal_share: float = 0.3
@export var range_cells: int = 1


func on_battle_start(unit: BattleUnit) -> void:
	var status := BloodfeedStatus.new(self)
	for passive in unit.passives:
		if passive is BloodfeedBoostPassive:
			status.heal_share += passive.heal_share_bonus
			status.range_cells += passive.range_bonus
	unit.add_status(status)


class BloodfeedStatus extends Status:
	var passive: BloodfeedPassive
	var heal_share: float
	var range_cells: int

	func _init(p_passive: BloodfeedPassive) -> void:
		passive = p_passive
		heal_share = p_passive.heal_share
		range_cells = p_passive.range_cells

	func on_enemy_bleed(unit: BattleUnit, victim: BattleUnit, dealt: float) -> void:
		if unit.active and unit.grid.get_distance(unit.cell, victim.cell) <= range_cells:
			unit.heal(dealt * heal_share, unit.get_instance_id(), true, false, passive)
			GormantFx.siphon(victim, unit)

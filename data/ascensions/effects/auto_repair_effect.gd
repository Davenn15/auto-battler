class_name AutoRepairEffect
extends Passive
## Firewall's hero Ascension (Auto-Repair): he gains Regen Bonus Regeneration, and all his
## Regeneration builds Shield (Shield Ratio x its value) instead of healing him. The Shield
## lasts until it breaks and holds at most Cap Share of his max health.

@export var regen_bonus: float = 4.0
## Shield per point of Regeneration (2 = twice its value).
@export var shield_ratio: float = 2.0
## The most Shield it holds, as a share of his max health (0.25 = 25%).
@export_range(0.0, 2.0, 0.05) var cap_share: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	if unit.is_summon:
		return
	var status := RepairStatus.new()
	status.effect = self
	unit.add_status(status)
	unit.place_own_shield(status)


class RepairStatus extends Status:
	var effect: AutoRepairEffect
	var shield := 0.0
	var _measuring := false   # true while reading his own Regeneration

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_health_regen(_unit: BattleUnit, value: float) -> float:
		return value + effect.regen_bonus

	## His Regeneration never heals him; tick turns it into Shield. Reading it (in tick)
	## goes around this.
	func modify_final_health_regen(_unit: BattleUnit, value: float) -> float:
		return value if _measuring else 0.0

	func is_own_shield(_unit: BattleUnit) -> bool:
		return true

	func get_shield(_unit: BattleUnit) -> float:
		return shield

	func modify_incoming_damage(_unit: BattleUnit, damage: float) -> float:
		var absorbed := minf(shield, damage)
		shield -= absorbed
		return damage - absorbed

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive:
			return
		_measuring = true
		var regen := unit.get_health_regen()
		_measuring = false
		var cap := unit.max_health * effect.cap_share
		if regen <= 0.0 or shield >= cap:
			return
		var gained := regen * effect.shield_ratio * delta
		for status in unit.statuses:
			gained = status.modify_shield_received(unit, gained)
		gained = minf(gained, cap - shield)
		if gained <= 0.0:
			return
		shield += gained
		unit.get_tree().call_group("damage_tracker", "record_shielding", unit.get_instance_id(), gained, self)

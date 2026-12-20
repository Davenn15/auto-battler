class_name InsightScarPassive
extends Passive
## Puniform B1: Scar that only counts Insight damage. Every Stats.SCAR_INTERVAL seconds it
## heals Share percent of the Insight damage it took during that time.

@export var share: float = 40.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(InsightScarStatus.new(share))


class InsightScarStatus extends Status:
	var share: float
	var _stored := 0.0
	var _timer := 0.0

	func _init(p_share: float) -> void:
		share = p_share

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_damage_taken(unit: BattleUnit, dealt: float, _source_id: int) -> void:
		if unit.last_damage_type == Stats.DamageType.INSIGHT:
			_stored += dealt * share / 100.0

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active:
			return
		_timer += delta
		if _timer < Stats.SCAR_INTERVAL:
			return
		_timer -= Stats.SCAR_INTERVAL
		if _stored <= 0.0:
			return
		var amount := _stored
		_stored = 0.0
		var before := unit.health
		unit.heal(amount, unit.get_instance_id(), true, false, self)
		if unit.health > before:
			KeepsakeVfx.heal_flash(unit)

	func get_pending_healing(_unit: BattleUnit) -> float:
		return _stored

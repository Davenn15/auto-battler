class_name OozingPassive
extends Passive
## Petrikor's passive: while in combat it takes Share of its max health as Pure damage
## every second. It can kill it.

@export_range(0.0, 0.2, 0.001) var share: float = 0.01


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(OozeTickStatus.new(share, null))


## Pure damage of `share` x the unit's own max health every second while it's in combat.
## Petrikor's passive puts one on Petrikor; Wounded's splash puts one on enemies for
## `time_left` seconds (`source` is credited with the damage). Below 0 time_left: forever.
class OozeTickStatus extends Status:
	const INTERVAL := 1.0
	const COLOR := Color(0.25, 0.05, 0.12)
	var share: float
	var source   # untyped: may be freed; null for Petrikor's own
	var time_left := -1.0
	var _timer := 0.0

	func _init(p_share: float, p_source, p_duration: float = -1.0) -> void:
		share = p_share
		source = p_source
		time_left = p_duration

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		if time_left > 0.0:
			time_left *= unit.debuff_multiplier()

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.active or not unit.alive:
			return
		_timer += delta
		if _timer >= INTERVAL:
			_timer -= INTERVAL
			var dealt := unit.take_damage(unit.max_health * share, 0, Stats.DamageType.PURE)
			if is_instance_valid(source):
				unit.get_tree().call_group("damage_tracker", "record_damage", source.get_credit_id(), dealt, false, self)
		if time_left > 0.0:
			time_left -= delta
			if time_left <= 0.0:
				unit.remove_status(self)

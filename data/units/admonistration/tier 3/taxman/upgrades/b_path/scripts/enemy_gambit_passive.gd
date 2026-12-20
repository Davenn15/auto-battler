class_name EnemyGambitPassive
extends Passive
## Taxman B1 and B2: reacts to enemies within his attack range using their Gambits.
##   B1 (Stun Time above 0): once an enemy has played its Gambit, it's Stunned for Stun Time.
##   B2 (Charge Share above 0): when an enemy starts casting, he gains Charge Share of its
##   Max Charge.

@export var stun_time: float = 0.0
@export_range(0.0, 1.0, 0.01) var charge_share: float = 0.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(WatchStatus.new(self))


class WatchStatus extends Status:
	const RECHECK := 0.5   # seconds between looks for enemies to watch (summons appear later)
	var passive: EnemyGambitPassive
	var _holder: BattleUnit
	var _watching := {}
	var _timer := 0.0

	func _init(p_passive: EnemyGambitPassive) -> void:
		passive = p_passive

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_applied(unit: BattleUnit) -> void:
		_holder = unit

	func tick(unit: BattleUnit, delta: float) -> void:
		_timer -= delta
		if _timer > 0.0:
			return
		_timer = RECHECK
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or not enemy.alive or enemy.team == unit.team or _watching.has(enemy.get_instance_id()):
				continue
			_watching[enemy.get_instance_id()] = true
			if passive.stun_time > 0.0:
				enemy.gambit_played.connect(_on_enemy_played)
			if passive.charge_share > 0.0:
				enemy.gambit_cast.connect(_on_enemy_cast)

	func _in_range(enemy: BattleUnit) -> bool:
		return is_instance_valid(_holder) and _holder.alive and _holder.active and enemy.alive \
				and _holder.grid.get_distance(_holder.cell, enemy.cell) <= _holder.attack_range

	## Fires as the Gambit starts playing: the Stun waits until it has run.
	func _on_enemy_played(enemy: BattleUnit) -> void:
		if _in_range(enemy):
			_stun_after.call_deferred(enemy)

	func _stun_after(enemy: BattleUnit) -> void:
		if is_instance_valid(enemy) and enemy.alive and is_instance_valid(_holder):
			enemy.stun(passive.stun_time, _holder)

	func _on_enemy_cast(enemy: BattleUnit) -> void:
		if _in_range(enemy):
			_holder.gain_charge(enemy.max_charge * passive.charge_share)

class_name ElectroHiveEffect
extends Passive
## An Ascension effect (Obelisk, Electro-Hive; a chosen unit): it gains Voltage Gain Voltage
## each time it plays its Gambit (kept past that Gambit's own clearing), and each time it
## spends Voltage (its Gambit clearing it, or a Gambit using it) it releases a swarm of
## Electromites at the nearest enemy: Damage Per Voltage x the Voltage spent, as Celerity
## damage over Duration seconds (see ElectromiteSwarm).

const SOURCE := "Electro-Hive"

@export var voltage_gain: float = 5.0
@export var damage_per_voltage: float = 4.0
@export var duration: float = 4.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(ElectroHiveStatus.new(self))


class ElectroHiveStatus extends Status:
	var effect: ElectroHiveEffect

	func _init(p_effect: ElectroHiveEffect) -> void:
		effect = p_effect

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	## After the Gambit clears its Voltage, so this Gambit doesn't wipe it.
	func on_gambit_played(unit: BattleUnit) -> void:
		VoltageStatus.ensure(unit).add_after_gambit(effect.voltage_gain)

	func on_voltage_spent(unit: BattleUnit, amount: float) -> void:
		if amount <= 0.0 or not unit.alive or not unit.is_inside_tree():
			return
		var target := ElectroHiveEffect.nearest_enemy(unit)
		if target != null:
			ElectromiteSwarm.launch(unit, target, amount * effect.damage_per_voltage, effect.duration)


## The nearest living, targetable enemy (ties: the lower instance id), or null.
static func nearest_enemy(unit: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_distance := 0
	for node in unit.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or enemy.team == unit.team or not enemy.alive or not enemy.active or not enemy.is_targetable():
			continue
		var distance := unit.grid.get_distance(unit.cell, enemy.cell)
		if best == null or distance < best_distance or (distance == best_distance and enemy.get_instance_id() < best.get_instance_id()):
			best = enemy
			best_distance = distance
	return best

class_name MaestroEffect
extends Passive
## An Ascension effect (Prancelot, Maestro): he loses Range Loss attack range (never below
## 1; the Might is the Ascension's own stat), and each time he plays his Gambit he sends a
## Bloody Note to every ally within his attack range, himself included: Grit and Vampirism
## for Duration seconds.

const BLOOD_COLOR := Color("e0303c")

@export var range_loss: int = 1
@export var grit: float = 30.0
@export_range(0.0, 1.0, 0.01) var vampirism: float = 0.2
@export var duration: float = 5.0


func on_battle_start(unit: BattleUnit) -> void:
	unit.attack_range = maxi(unit.attack_range - range_loss, 1)
	unit.add_status(MaestroStatus.new(self))


class MaestroStatus extends Status:
	var effect: MaestroEffect
	var _note: BloodyNote

	func _init(p_effect: MaestroEffect) -> void:
		effect = p_effect
		_note = BloodyNote.new(p_effect)

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func on_gambit_played(unit: BattleUnit) -> void:
		_note._land(unit, unit, 1.0)   # his own, at once
		for node in unit.get_tree().get_nodes_in_group("units"):
			var ally := node as BattleUnit
			if ally != null and ally != unit and ally.alive and ally.team == unit.team \
					and unit.grid.get_distance(unit.cell, ally.cell) <= unit.attack_range:
				_note._send(unit, ally, 1.0)


## The note itself: Grit and Vampirism for a while.
class BloodyNote extends NoteStatus:
	var effect: MaestroEffect

	func _init(p_effect: MaestroEffect) -> void:
		super(1, 0)
		effect = p_effect
		color = MaestroEffect.BLOOD_COLOR

	func _arrive(_unit, target: BattleUnit, strength: float) -> Status:
		for old in target.statuses.duplicate():
			if old is BloodyBuff:
				target.remove_status(old)   # a new note refreshes it
		var buff := BloodyBuff.new(effect.grit * strength, effect.vampirism * strength, effect.duration)
		target.add_status(buff)
		return buff


class BloodyBuff extends Status:
	var grit: float
	var vampirism: float
	var time_left: float

	func _init(p_grit: float, p_vampirism: float, p_duration: float) -> void:
		grit = p_grit
		vampirism = p_vampirism
		time_left = p_duration

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		if stat == Stats.Stat.GRIT:
			return value + grit
		if stat == Stats.Stat.VAMPIRISM:
			return value + vampirism
		return value

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)

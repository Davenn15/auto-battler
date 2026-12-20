class_name BribedStatus
extends Status
## On an enemy Bribed by Taxman (BribeGambit): its next Gambit backfires, dealing Damage to
## itself as Might damage and Stunning it for Stun Time, and does nothing else. Lasts until
## then. Shown by a gold coin over it and a gold Charge bar (picked from mockups 2026-12-18).

const GOLD := Color(0.85, 0.66, 0.15)

var briber_id: int
var damage: float
var stun_time: float
var _coin: Node2D


func _init(briber: BattleUnit, p_damage: float, p_stun_time: float) -> void:
	briber_id = briber.get_instance_id()
	damage = p_damage
	stun_time = p_stun_time


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func on_applied(unit: BattleUnit) -> void:
	_coin = Coin.new()
	_coin.position = Vector2(0, -50)
	_coin.z_index = 15
	unit.add_child(_coin)
	unit.charge_tint = GOLD
	unit._update_charge_bar()


func on_removed(unit: BattleUnit) -> void:
	if is_instance_valid(_coin):
		_coin.queue_free()
	unit.charge_tint = Color(0, 0, 0, 0)
	unit._update_charge_bar()


func replaces_gambit(unit: BattleUnit) -> bool:
	unit.remove_status(self)
	var briber := instance_from_id(briber_id) as BattleUnit
	var dealt := unit.take_damage(BattleUnit.damage_bonus(briber_id, unit, damage), 0, Stats.DamageType.MIGHT, false, briber)
	unit.get_tree().call_group("damage_tracker", "record_damage", briber_id, dealt, true, self)
	if unit.alive:
		unit.stun(stun_time, briber)
	return true


class Coin extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, 7.0, Color(0.85, 0.66, 0.15))
		draw_arc(Vector2.ZERO, 7.0, 0.0, TAU, 24, Color(0.48, 0.35, 0.06), 1.5, true)
		var font := ThemeDB.fallback_font
		var size := font.get_string_size("$", HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
		draw_string(font, Vector2(-size.x * 0.5, 4.0), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.35, 0.25, 0.04))

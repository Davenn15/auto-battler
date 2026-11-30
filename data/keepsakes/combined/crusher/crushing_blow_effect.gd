class_name CrushingBlowEffect
extends Passive
## Crusher's effect: after playing its Gambit, the unit's next Attack takes longer
## (`windup` times its attack cooldown) but deals more damage: +`might_share` per point of
## its Might and +`health_share` per point of its own max health, as a percentage increase
## (0.0075 = +0.75% per Might). Its attack bar turns orange while it winds up.
## With the Health Empower (CrusherMendEffect), the crushing attack also heals the unit and
## stuns its target when it lands.

@export var windup: float = 1.5
@export var might_share: float = 0.0075
@export var health_share: float = 0.0001

const BAR_COLOR := Color(1.0, 0.5, 0.12)   # orange: a crushing attack is winding up


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Crush.new(self))


## The damage multiplier `unit`'s crushing attack gets right now.
func multiplier(unit: BattleUnit) -> float:
	return 1.0 + might_share * unit.get_stat(Stats.Stat.MIGHT) + health_share * unit.max_health


class Crush extends Status:
	var effect: CrushingBlowEffect
	var charged := false
	## Set by the Health Empower (CrusherMendEffect): heal on landing, and a stun.
	var heal_share := 0.0
	var stun_time := 0.0

	func _init(p_effect: CrushingBlowEffect) -> void:
		effect = p_effect

	# After the Gambit has run (and its own attacks, if any, have been made), so the next
	# attack is the crushing one. The longer cooldown stretches whatever wait is left.
	func on_gambit_finished(unit: BattleUnit) -> void:
		charged = true
		_paint_bar(unit, CrushingBlowEffect.BAR_COLOR)

	func modify_attack_cooldown(_unit: BattleUnit, cooldown: float) -> float:
		return cooldown * effect.windup if charged else cooldown

	func modify_outgoing_damage(unit: BattleUnit, damage: float) -> float:
		return damage * effect.multiplier(unit) if charged else damage

	# Asked for while the attack is made, before on_attack spends the charge.
	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		if not charged or (heal_share <= 0.0 and stun_time <= 0.0):
			return null
		return CrushHit.new(unit, heal_share, stun_time)

	func on_attack(unit: BattleUnit) -> void:
		if charged:
			charged = false   # the next wait goes back to normal (the timer rescales itself)
			_paint_bar(unit, BattleUnit.ATTACK_BAR_COLOR)

	func on_removed(unit: BattleUnit) -> void:
		if charged:
			_paint_bar(unit, BattleUnit.ATTACK_BAR_COLOR)

	func _paint_bar(unit: BattleUnit, color: Color) -> void:
		if unit.attack_bar == null:
			return
		var fill := unit.attack_bar.get_theme_stylebox("fill") as StyleBoxFlat
		if fill != null:
			fill.bg_color = color


## The crushing attack's landing, with the Health Empower: heals the attacker for a share of
## its max health and stuns the target. Nothing on a dodge.
class CrushHit extends HitEffect:
	var attacker_id: int
	var heal_share: float
	var stun_time: float

	func _init(attacker: BattleUnit, p_heal_share: float, p_stun_time: float) -> void:
		attacker_id = attacker.get_instance_id()   # an id, so it's safe if it dies
		heal_share = p_heal_share
		stun_time = p_stun_time

	func apply(target: BattleUnit, dealt: float, _wrack_level: int) -> void:
		if dealt <= 0.0:
			return
		var attacker := instance_from_id(attacker_id) as BattleUnit
		if is_instance_valid(attacker) and attacker.alive and heal_share > 0.0:
			attacker.heal(attacker.max_health * heal_share, attacker_id, true, false, self)
		if target.alive and stun_time > 0.0:
			target.stun(stun_time, attacker)

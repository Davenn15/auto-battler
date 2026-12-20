class_name ExposeGambit
extends Gambit
## Detractive's Gambit: exposes his target's sins, Breaking all its Wards by Ward Break for
## Duration seconds. While that lasts the target is "exposed".
## A (Share Passive above 0): allies attacking an exposed target also deal the type of its
## lowest Ward (his passive). A1 (ExposedKillStatus on him): when an exposed target dies, he
## gains Celerity and Insight for the rest of the match.

@export var ward_break: float = 30.0
@export var duration: float = 5.0
@export var share_passive: float = 0.0

const COLOR := Color(0.85, 0.2, 0.75)


func can_use(caster: BattleUnit) -> bool:
	return caster._is_valid_target(caster.target)


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster._is_valid_target(caster.target):
		return
	var target := caster.target
	KeepsakeVfx.burst(target, COLOR)
	for old in target.statuses.duplicate():
		if old is ExposedStatus and old.detractive == caster:
			target.remove_status(old)
	target.add_status(ExposedStatus.new(caster, ward_break, duration, share_passive > 0.0))


class ExposedStatus extends Status:
	var detractive   # untyped: may be freed
	var amount: float
	var time_left: float
	var shares: bool
	var _mark: Node2D

	func _init(p_detractive: BattleUnit, p_amount: float, p_duration: float, p_shares: bool) -> void:
		detractive = p_detractive
		amount = p_amount
		time_left = p_duration
		shares = p_shares

	func on_applied(unit: BattleUnit) -> void:
		time_left *= unit.debuff_multiplier()
		unit.show_float_text("Exposed", ExposeGambit.COLOR)
		_mark = VfxMarkers.watching_eye(unit, ExposeGambit.COLOR)

	func on_removed(_unit: BattleUnit) -> void:
		if is_instance_valid(_mark):
			_mark.queue_free()

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value - amount if Stats.is_ward(stat) else value

	func modify_attack_type_received(unit: BattleUnit, attacker: BattleUnit, damage_type: int) -> int:
		if not shares or damage_type == Stats.DamageType.PURE or not is_instance_valid(detractive):
			return damage_type
		if attacker == detractive or attacker.team != detractive.team:
			return damage_type
		return WeakestWardPassive.weakest_type(unit)

	func on_death(_unit: BattleUnit) -> void:
		if not is_instance_valid(detractive) or not detractive.alive:
			return
		for status in detractive.statuses:
			if status is ExposedKillPassive.ExposedKillStatus:
				detractive.gain_match_stat(Stats.Stat.CELERITY, status.celerity)
				detractive.gain_match_stat(Stats.Stat.INSIGHT, status.insight)
				detractive.show_float_text("+%d/+%d" % [roundi(status.celerity), roundi(status.insight)], ExposeGambit.COLOR)
				return

	func tick(unit: BattleUnit, delta: float) -> void:
		time_left -= delta
		if time_left <= 0.0:
			unit.remove_status(self)

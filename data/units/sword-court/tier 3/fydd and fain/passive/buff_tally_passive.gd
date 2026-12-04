class_name BuffTallyPassive
extends Passive
## Fydd and Fain's passive (Buff Tally): every Interval seconds in combat they gain a random
## buff from the Tally for the rest of combat. While they Rampage, every Tally bonus is
## bigger by the Rampage's amplify share.
##
## Their A path adds more of these, setting only what it changes: a shorter Interval, a
## bigger Buff Scale, or (A1) Determination Speed (the Tally triggers up to that many times
## as fast, full at 25% health or below).

## Seconds between buffs (0 = leave as is).
@export var interval: float = 0.0
## Each buff's size, times the Tally's (0 = leave as is).
@export var buff_scale: float = 0.0
## A1: up to this many times as fast (0 = leave as is).
@export var determination_speed: float = 0.0

## The Tally: one is picked at random each time. Stat -> amount at Buff Scale 1.
## Health is max health (gaining it heals by the same); DODGE is Dodge Chance.
const DODGE := -1
const HEALTH := -2
const TALLY := [
	{Stats.Stat.MIGHT: 8.0, Stats.Stat.MIGHT_WARD: 5.0},
	{Stats.Stat.CELERITY: 8.0, Stats.Stat.CELERITY_WARD: 5.0},
	{Stats.Stat.INSIGHT: 8.0, Stats.Stat.INSIGHT_WARD: 5.0},
	{HEALTH: 60.0},
	{Stats.Stat.WRACK_CHANCE: 0.03, Stats.Stat.WRACK_DAMAGE: 0.05},
	{DODGE: 0.03},
]


func on_battle_start(unit: BattleUnit) -> void:
	var tally := TallyStatus.of(unit)
	if interval > 0.0:
		tally.interval = interval
	if buff_scale > 0.0:
		tally.buff_scale = buff_scale
	if determination_speed > 0.0:
		tally.determination_speed = determination_speed


## On them all combat: the Tally's timer and everything it has given so far.
class TallyStatus extends PermanentStatStatus:
	const BUFF_COLOR := Color(0.85, 0.8, 0.55)
	var interval := 3.0
	var buff_scale := 1.0
	var determination_speed := 1.0
	## While they Rampage: every Tally bonus is bigger by this share (0.5 = 50%).
	var amplify := 0.0
	var totals := {}   # Stats.Stat (or DODGE) -> amount, health aside
	var health_gained := 0.0
	## Rampaging gives Glory the first time it ends each combat.
	var rampage_glory_given := false
	var _timer := 0.0

	static func of(unit: BattleUnit) -> TallyStatus:
		for status in unit.statuses:
			if status is TallyStatus:
				return status
		var tally := TallyStatus.new(Stats.Stat.MIGHT, 0.0)
		unit.add_status(tally)
		return tally

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive or not unit.active:
			return
		# Determination (A1): up to Determination Speed times as fast as they lose health.
		var speed := 1.0 + (determination_speed - 1.0) * Determination.share(unit)
		_timer += delta * speed
		while _timer >= interval:
			_timer -= interval
			roll(unit)

	## One random buff from the Tally.
	func roll(unit: BattleUnit) -> void:
		var buff: Dictionary = CombatRng.pick(BuffTallyPassive.TALLY)
		var gains := {}
		for key in buff:
			var amount: float = buff[key] * buff_scale
			if key == BuffTallyPassive.HEALTH:
				health_gained += amount
				unit.resize_health(unit.max_health + amount, unit.health + amount)
			else:
				totals[key] = totals.get(key, 0.0) + amount
				if key != BuffTallyPassive.DODGE:
					gains[key] = amount
		if not gains.is_empty():
			unit.gain_permanent_stats(gains)

	## Takes on `other`'s Tally gains so far (Fain, splitting off with them).
	func copy_from(unit: BattleUnit, other: TallyStatus) -> void:
		totals = other.totals.duplicate()
		rampage_glory_given = other.rampage_glory_given
		if other.health_gained > 0.0:
			health_gained = other.health_gained

	func modify_stat(_unit: BattleUnit, which: Stats.Stat, value: float) -> float:
		return value + totals.get(which, 0.0) * (1.0 + amplify)

	func modify_dodge_chance(_unit: BattleUnit, chance: float) -> float:
		return chance + totals.get(BuffTallyPassive.DODGE, 0.0) * (1.0 + amplify)

	func get_permanent_stat_gains() -> Dictionary:
		var gains := totals.duplicate()
		gains.erase(BuffTallyPassive.DODGE)
		return gains

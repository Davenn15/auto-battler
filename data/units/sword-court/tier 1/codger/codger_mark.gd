class_name CodgerMark
extends Status
## On an enemy with a debuff from Codger's Gambit (his passive's stun, A2's embed slow, B's
## Hinder and B2's stun): how long the longest of them has left. If the enemy dies while
## one is on it, from anything, a Codger with Trophy Hunt gains its Glory (see
## TrophyHuntEffect). One per Codger per enemy; it stays and is topped up each time.

var codger   # untyped: may be freed
var source_id: int
var time_left := 0.0


## Notes that `codger`'s Gambit gave `enemy` a debuff lasting `seconds`.
static func note(enemy: BattleUnit, codger: BattleUnit, seconds: float) -> void:
	if not is_instance_valid(enemy) or not enemy.alive or not is_instance_valid(codger) or seconds <= 0.0:
		return
	for status in enemy.statuses:
		if status is CodgerMark and status.source_id == codger.get_instance_id():
			status.time_left = maxf(status.time_left, seconds)
			return
	var mark := CodgerMark.new()
	mark.codger = codger
	mark.source_id = codger.get_instance_id()
	mark.time_left = seconds
	enemy.add_status(mark)


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func tick(_unit: BattleUnit, delta: float) -> void:
	time_left = maxf(time_left - delta, 0.0)


func on_death(_unit: BattleUnit) -> void:
	if time_left > 0.0:
		TrophyHuntEffect.claim(codger)

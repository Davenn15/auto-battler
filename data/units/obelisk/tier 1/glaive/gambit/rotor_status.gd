class_name RotorStatus
extends Status
## On Glaive once his first rotor is out: his rotors (for the rest of combat) and their
## speed-up. Casting again speeds them up for a while (see speed_up). He gains no
## Charge while a speed-up lasts.

var rotors: Array = []   # GlaiveRotor nodes; untyped so freed ones can be dropped
var speed_bonus := 0.0
var speed_left := 0.0


## Laps-per-second multiplier right now (1 + the speed-up while it lasts).
func speed() -> float:
	return 1.0 + (speed_bonus if speed_left > 0.0 else 0.0)


func boosted() -> bool:
	return speed_left > 0.0


## Speeds the rotors up by `bonus` for `time` seconds; a cast during one restarts its timer.
func speed_up(bonus: float, time: float) -> void:
	speed_bonus = bonus
	speed_left = time


## Spreads the rotors evenly around him, keeping the first where it is.
func spread() -> void:
	rotors = rotors.filter(func(r): return is_instance_valid(r) and not r.is_queued_for_deletion())
	if rotors.is_empty():
		return
	var start: float = rotors[0].angle
	for i in rotors.size():
		rotors[i].angle = wrapf(start + TAU * i / rotors.size(), 0.0, TAU)


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return boosted()


func tick(_unit: BattleUnit, delta: float) -> void:
	if speed_left > 0.0:
		speed_left -= delta

class_name CharmStatus
extends Status
## The Charm keyword: Ordered to attack its own allies for a while. While Charmed its allies
## are its targets (BattleUnit.charmed); everything else about it is unchanged: its own team
## doesn't turn on it, the other team can still hit it, and its Gambit works as normal.
## Crowd control: Immovability shortens it. Charming a Charmed unit keeps the longer Charm.

const COLOR := Color(0.95, 0.45, 0.7)

var time_left: float


## Charms `target` for `duration` seconds (before its crowd control resistance).
static func charm(target: BattleUnit, duration: float) -> void:
	for status in target.statuses:
		if status is CharmStatus:
			status.time_left = maxf(status.time_left, duration * target.crowd_control_multiplier())
			return
	target.add_status(CharmStatus.new(duration))


func _init(p_duration: float) -> void:
	time_left = p_duration


func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func on_applied(unit: BattleUnit) -> void:
	time_left *= unit.crowd_control_multiplier()
	unit.charmed += 1
	unit.target = null   # picks one of its allies next
	unit.show_float_text("Charmed", COLOR)


func on_removed(unit: BattleUnit) -> void:
	unit.charmed = maxi(unit.charmed - 1, 0)
	if is_instance_valid(unit):
		unit.target = null   # back to its enemies


func tick(unit: BattleUnit, delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		unit.remove_status(self)

class_name Overhealth
extends RefCounted
## The Overhealth keyword (an Admonistration pillar): raises a unit's current and max health
## by the same amount for the rest of combat.

const COLOR := Color("a05ae0")


## Gives `unit` `amount` Overhealth.
static func give(unit: BattleUnit, amount: float) -> void:
	if not is_instance_valid(unit) or not unit.alive or amount <= 0.0:
		return
	unit.resize_health(unit.max_health + amount, unit.health + amount)
	unit.show_float_text("+%d" % roundi(amount), COLOR)

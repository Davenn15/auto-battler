class_name FurnaceSlotsPassive
extends Passive
## Furnace B1: it can hold Slots more Keepsakes.

@export var slots: int = 2


func extra_keepsake_slots() -> int:
	return slots

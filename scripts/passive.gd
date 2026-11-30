class_name Passive
extends Resource
## Base class for passive abilities. Like Actions, these are shared resources, so they
## hold settings only. Anything that changes during a battle belongs in a Status that
## the passive attaches to the unit.

@export var passive_name: String = "Passive"
## Shown in the unit info panel.
@export_multiline var description: String = ""

## Called at the start of every battle, after the unit's statuses have been cleared.
## Attach statuses here with unit.add_status().
func on_battle_start(_unit: BattleUnit) -> void:
	pass


## Keepsake Empowering: how many more empowered Keepsakes than the usual one a unit with
## this passive may carry. For unit mechanics that allow more.
func extra_empowered_keepsakes() -> int:
	return 0


## How many more Keepsakes than usual a unit with this passive may carry (Furnace B1).
func extra_keepsake_slots() -> int:
	return 0

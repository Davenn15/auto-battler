class_name BloodfeedBoostPassive
extends Passive
## A1: Gormant's Bloodfeed heals for a bigger share, from farther away.
## Read by BloodfeedPassive when the battle starts; does nothing on its own.

@export_range(0.0, 2.0, 0.05) var heal_share_bonus: float = 0.2
@export var range_bonus: int = 1

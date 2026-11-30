class_name LullingNotePassive
extends Passive
## Prancelot B2: every Every attacks, a Lulling note to the enemy within his attack range
## that the fewest allies are targeting (see LullingNoteStatus).

@export var every: int = 3
@export var sleep_time: float = 3.0
@export_range(0.0, 1.0, 0.05) var wake_share: float = 0.15


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(LullingNoteStatus.new(every, sleep_time, wake_share))

class_name LovebugsPassive
extends Passive
## Matrimite's passive: as combat starts, its highest Max Health ally and its highest Insight
## ally (the next highest Insight if that's the same ally) become Lovebugs (see Lovebugs):
## each gains Share of the other's Max Health and Insight. They keep it if the other dies.

@export_range(0.0, 1.0, 0.01) var share: float = 0.1


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Lovebugs.BondStatus.new(share))

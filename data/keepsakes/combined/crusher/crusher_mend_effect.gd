class_name CrusherMendEffect
extends Passive
## Crusher's Health Empower (an added effect, so its text shows under the Keepsake's): the
## crushing Attack also heals the unit for `heal_share` of its max health and stuns its
## target for `stun_time` seconds. It sets these on the unit's Crusher status, which
## Crusher's own effect adds first.

@export var heal_share: float = 0.05
@export var stun_time: float = 1.0


func on_battle_start(unit: BattleUnit) -> void:
	for status in unit.statuses:
		if status is CrushingBlowEffect.Crush:
			status.heal_share = heal_share
			status.stun_time = stun_time

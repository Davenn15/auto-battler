class_name AttackAnimation
extends Resource
## A unit's own attack animation, in place of the generic sword swing and lunge (melee) or
## the comet shot and size pulse (ranged: see play_ranged), set on UnitData.attack_animation. Make a script extending this for each unit and save an
## instance as a .tres. Picture only: it must never change the fight, and it should move
## the unit's MeleeMotion node (never the sprite) so it always ends where it started. Move
## it with KeepsakeVfx.attack_tween(unit), so being hit mid-swing doesn't cancel the swing.
##
## An animation can have a wind-up that starts before the hit, so the blow lands on screen
## when the damage does: BattleUnit calls wind_up() Wind Up Time seconds before its attack
## timer runs out (if it's in range and able to attack), then play() with wound_up true at
## the hit. Attacks with no wind-up first (bonus attacks, Swift attacks, attacks right after
## a step) call play() with wound_up false, so it should still look right on its own. A
## wind-up that never gets its hit (stunned, target lost) should settle back by itself.

## True if play_ranged() plays the unit's own attack sound itself (when its shot lands, say)
## instead of it playing as the shot is fired. Only used when the unit plays its own sound.
func sound_on_impact() -> bool:
	return false


## A ranged attack: `projectile` is the plain shot just fired at `target` (it carries the
## damage and hits when it arrives). Dress it up here: hide it and draw your own shot that
## follows it, say. The default does nothing, which leaves the plain comet showing.
func play_ranged(_unit: BattleUnit, _target: BattleUnit, _projectile: Projectile, _interval: float) -> void:
	pass


## Seconds before the hit that wind_up() is called (0 = no wind-up).
func wind_up_time(_interval: float) -> float:
	return 0.0


## Starts the wind-up toward `target`, ending as the hit lands.
func wind_up(_unit: BattleUnit, _target: BattleUnit, _aim: float, _interval: float) -> void:
	pass


## Plays one melee attack by `unit` at `target` (aim = the angle to it on screen, interval
## = the unit's time between attacks, so fast attackers can squeeze the animation).
## `color` is the swing colour after statuses (white unless something tints it).
## `wound_up` is true when wind_up() has already played for this hit.
func play(_unit: BattleUnit, _target: BattleUnit, _aim: float, _interval: float, _color: Color, _wound_up: bool) -> void:
	pass

class_name RevengeEffect
extends Passive
## Revenge: the enemy who has dealt the most damage this combat in total (to anyone, its
## summons' damage included; BattleUnit.damage_dealt) deals `guard` less damage to the unit
## and takes `amplify` more damage from it. That enemy shows a small red skull pip by its
## health bar. When another enemy overtakes it, or it dies, the mark moves.
##
## The less-damage part needs to know who a hit is from, so it covers hits that name their
## dealer (attacks, many Hit Effects), not Gambit damage, which only names its caster after
## landing. The more-damage part covers everything the unit deals.

@export var guard: float = 0.25
@export var amplify: float = 0.25


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Grudge.new(self))


## On the wearer: which enemy has dealt the most damage, and the damage changes against them.
class Grudge extends Status:
	var effect: RevengeEffect
	var _target_id := 0
	var _pip: Node2D

	func _init(p_effect: RevengeEffect) -> void:
		effect = p_effect

	func target(_unit: BattleUnit) -> BattleUnit:
		var enemy := instance_from_id(_target_id) as BattleUnit if _target_id != 0 else null
		return enemy if is_instance_valid(enemy) and enemy.alive else null

	## Keeps the mark on the living enemy with the most damage dealt. The current target keeps
	## it on a tie, so it only moves when someone actually overtakes them.
	func tick(unit: BattleUnit, _delta: float) -> void:
		var current := target(unit)
		var best: BattleUnit = current
		var best_damage := current.damage_dealt if current != null else 0.0
		for node in unit.get_tree().get_nodes_in_group("units"):
			var enemy := node as BattleUnit
			if enemy == null or enemy == current or not enemy.alive or enemy.team == unit.team:
				continue
			if enemy.damage_dealt > best_damage:
				best_damage = enemy.damage_dealt
				best = enemy
		var best_id := best.get_instance_id() if best != null else 0
		if best_id != _target_id:
			_target_id = best_id
			_show_pip(best)

	func modify_incoming_damage(unit: BattleUnit, damage: float) -> float:
		var foe := target(unit)
		if foe != null and unit.incoming_attacker == foe:
			return damage * (1.0 - effect.guard)
		return damage

	## Reduces damage, so Pure Damage skips it (see Status.reduces_damage).
	func reduces_damage(_unit: BattleUnit) -> bool:
		return true

	func modify_damage_against(unit: BattleUnit, p_target: BattleUnit, amount: float) -> float:
		return amount * (1.0 + effect.amplify) if p_target != null and p_target == target(unit) else amount

	func on_removed(_unit: BattleUnit) -> void:
		_show_pip(null)

	func on_death(_unit: BattleUnit) -> void:
		_show_pip(null)

	## Moves the skull pip to `enemy` (or just takes it away for null).
	func _show_pip(enemy: BattleUnit) -> void:
		if is_instance_valid(_pip):
			_pip.queue_free()
		_pip = null
		if enemy == null or enemy.health_bar == null or not KeepsakeVfx.enabled():
			return
		_pip = SkullPip.new()
		enemy.health_bar.add_child(_pip)
		_pip.position = Vector2(-SkullPip.SIZE.x * SkullPip.SCALE - 3.0, (enemy.health_bar.size.y - SkullPip.SIZE.y * SkullPip.SCALE) / 2.0)


## A tiny red skull, drawn in code, just left of the Revenge target's health bar.
class SkullPip extends Node2D:
	const ROWS := [".XXXXX.", "XXXXXXX", "X..X..X", "XXXXXXX", ".XX.XX.", ".XXXXX.", ".X.X.X."]
	const SIZE := Vector2(7, 7)
	const SCALE := 2.0
	const COLOR := Color(0.85, 0.18, 0.12)
	const OUTLINE := Color(0.08, 0.06, 0.08)

	func _draw() -> void:
		# A dark outline first (each pixel grown by one), then the red skull on top.
		for pass_i in 2:
			for y in ROWS.size():
				var row: String = ROWS[y]
				for x in row.length():
					if row[x] != "X":
						continue
					var cell := Rect2(Vector2(x, y) * SCALE, Vector2(SCALE, SCALE))
					if pass_i == 0:
						draw_rect(cell.grow(1.0), OUTLINE)
					else:
						draw_rect(cell, COLOR)

class_name FurnacePassive
extends Passive
## Furnace's passive: as each combat starts, it eats its rightmost Keepsake (a Shard counts),
## destroying it for the rest of the game and gaining that Keepsake's stats (Health
## included) for the rest of the game. Also carries Furnace's compacting bites: its attacks
## on an enemy it has wrapped (or marked, with B2) deal extra damage equal to a share of
## that enemy's max health (see FurnaceBite).

## Furnace's hot pink-red, from its sprite's core, a pale pink, and its cables' steel grey.
const COLOR := Color("ff3a6a")
const LIGHT := Color("ffb0c4")
const CABLE := Color("c9c9d1")


func on_battle_start(unit: BattleUnit) -> void:
	unit.add_status(Core.new())


## Eats `keepsake` off `unit` (taking it off for the rest of the match) and gives `eater` its
## stats for the rest of the match, with embers flying from `unit` into `eater`.
static func eat(eater: BattleUnit, unit: BattleUnit, keepsake: Keepsake) -> void:
	if keepsake == null or not is_instance_valid(eater):
		return
	if unit.alive:
		unit.lose_item_for_match(keepsake)
	else:
		unit.keepsakes.erase(keepsake)   # dying: just take it, for good
		unit.match_items_lost.append(keepsake)
	var bonuses := keepsake.get_stat_bonuses()
	for stat in bonuses:
		if bonuses[stat] != 0.0:
			eater.gain_match_stat(stat, bonuses[stat])
	eater.gain_match_health(keepsake.health)
	if KeepsakeVfx.enabled():
		var fx := EatFx.new()
		fx.icon = keepsake.get_icon()
		fx.start = unit.global_position + Vector2(0, -34)
		fx.eater = eater
		fx.z_index = 14
		eater.get_parent().add_child(fx)
		fx.global_position = Vector2.ZERO
		eater.show_float_text("Ate " + keepsake.get_display_name(), FurnacePassive.LIGHT)


class Core extends Status:
	var _ate := false

	func blocks_charge_gain(_unit: BattleUnit) -> bool:
		return false

	func tick(unit: BattleUnit, _delta: float) -> void:
		if _ate or not unit.active or unit.previewing:
			return
		_ate = true
		if not unit.keepsakes.is_empty():
			FurnacePassive.eat(unit, unit, unit.keepsakes[-1])

	func get_hit_effect(unit: BattleUnit) -> HitEffect:
		return FurnaceBite.new(unit)


## Furnace's compacting bite: on landing, if its target is wrapped by it (or marked by it
## with B2), extra Might damage equal to the share of the target's max health.
class FurnaceBite extends HitEffect:
	var furnace   # untyped: may be freed
	var furnace_id: int
	var credit_id: int

	func _init(p_furnace: BattleUnit) -> void:
		furnace = p_furnace
		furnace_id = p_furnace.get_instance_id()
		credit_id = p_furnace.get_credit_id()

	func apply(target: BattleUnit, _dealt: float, _wrack_level: int) -> void:
		if not is_instance_valid(target) or not target.alive:
			return
		var share := 0.0
		for status in target.statuses:
			if (status is WrapGambit.Wrapped or status is FeastGambit.Marked) and status.furnace_id == furnace_id:
				share = maxf(share, status.bite_share)
		if share <= 0.0:
			return
		var attacker := furnace as BattleUnit if is_instance_valid(furnace) else null
		var dealt := target.take_damage(target.max_health * share, 0, Stats.DamageType.MIGHT, false, attacker)
		target.get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, self)
		if KeepsakeVfx.enabled() and target.is_inside_tree():
			var jaws := Jaws.new()
			jaws.z_index = 14
			target.add_child(jaws)


## Furnace's grate jaws chomping down on its target.
class Jaws extends Node2D:
	const TIME := 0.4
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t := _age / TIME
		var gap := 10.0 * (1.0 - t / 0.35) if t < 0.35 else (0.0 if t < 0.6 else 10.0 * (t - 0.6) / 0.4)
		var alpha := 1.0 if t < 0.7 else (1.0 - t) / 0.3
		var dark := Color(0.23, 0.23, 0.25, alpha)
		var tooth := Color(FurnacePassive.COLOR, alpha)
		draw_rect(Rect2(-14, -22 - gap, 28, 9), dark)
		draw_rect(Rect2(-14, -6 + gap, 28, 9), dark)
		for i in 4:
			draw_rect(Rect2(-12 + i * 7, -13 - gap, 4, 3), tooth)
			draw_rect(Rect2(-12 + i * 7, -9 + gap, 4, 3), tooth)


## An eaten item: its icon above the unit catches fire, then embers fly into Furnace.
class EatFx extends Node2D:
	const BURN := 0.45
	const FLY := 0.5
	var icon: Texture2D
	var start := Vector2.ZERO
	var eater   # untyped: may be freed
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= BURN + FLY:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		if _age < BURN:
			var t := _age / BURN
			if icon != null:
				draw_texture_rect(icon, Rect2(start - Vector2(7, 7), Vector2(14, 14)), false, Color(1, 1, 1, 1.0 - t * 0.6))
			draw_circle(start, 9.0 + 3.0 * t, Color(1.0, 0.45, 0.15, 0.45 * t))
			return
		if not is_instance_valid(eater):
			return
		var t := (_age - BURN) / FLY
		var end: Vector2 = eater.global_position + Vector2(0, -6)
		for i in 7:
			var wobble := Vector2(cos(i * 1.7) * 12.0, sin(i * 2.3) * 6.0) * (1.0 - t)
			var at := start.lerp(end, t) + wobble
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.65 + 0.05 * i, 0.25, 1.0 - t * 0.7))

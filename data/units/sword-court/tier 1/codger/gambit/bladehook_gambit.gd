class_name BladehookGambit
extends Gambit
## Codger tosses his crookblade at the farthest enemy in reach: it takes Damage + Might
## Scaling x Might (his passive then stuns it), then he yanks it up to Pull Cells closer.
##   A: the yank drags farther.  A1: no range limit.
##   A2: the crookblade stays in for Embed Time seconds before the yank, taking Embed
##       Celerity off the enemy meanwhile.

@export var damage: float = 120.0
@export var might_scaling: float = 0.5
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 0
## How far the crookblade reaches, in hex cells (A1 sets it past the board's size).
@export var range_cells: int = 4
## How many cells the target is yanked toward him.
@export var pull_cells: int = 1
## A2: seconds the crookblade stays embedded before the yank (0 = yanks at once).
@export var embed_time: float = 0.0
## A2: Celerity the enemy loses while the crookblade is embedded.
@export var embed_celerity: float = 0.0

const FLIGHT_TIME := 0.18
const PULL_TIME := 0.2


func can_use(caster: BattleUnit) -> bool:
	return _pick_target(caster) != null


func execute(caster: BattleUnit) -> void:
	if not _alive(caster):
		return
	var target := _pick_target(caster)
	if target == null:
		refund(caster)   # its target died or left reach during the wind-up
		return
	var hook := CodgerFx.throw_hook(caster, target.global_position, FLIGHT_TIME)
	await caster.get_tree().create_timer(FLIGHT_TIME, true, true).timeout
	if not _alive(caster) or not _alive(target):
		CodgerFx.reel_in(hook, null, 0.05)
		return
	var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT))
	var wrack := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	hit *= caster.effect_wrack_multiplier(wrack, Stats.EffectKind.GAMBIT_DAMAGE)
	BattleUnit.gambit_hit_next(caster, target)   # can be Parried (Counterspell)
	var dealt := target.take_damage(BattleUnit.damage_bonus(caster, target, hit), wrack, damage_type)
	BattleUnit.gambit_damage_dealt(caster, target, dealt)
	caster.get_tree().call_group("damage_tracker", "record_damage", caster.get_instance_id(), dealt, true, self)
	if not target.alive:
		CodgerFx.reel_in(hook, null, 0.1)
		return
	# A2: the crookblade stays in a while, slowing the enemy, before the yank.
	if embed_time > 0.0:
		var slow := EmbedSlow.new(embed_celerity)
		target.add_status(slow)
		var ring := CodgerFx.embed_ring(target, embed_time)
		if is_instance_valid(hook):
			hook.follow = target
		await caster.get_tree().create_timer(embed_time, true, true).timeout
		if is_instance_valid(target):
			target.remove_status(slow)
		if is_instance_valid(ring):
			ring.queue_free()
		if not _alive(caster) or not _alive(target):
			CodgerFx.reel_in(hook, null, 0.05)
			return
	# The yank: drag it in (held still meanwhile).
	var dest := _pull_destination(caster, target)
	CodgerFx.rip(target)
	CodgerFx.reel_in(hook, target, PULL_TIME)
	if dest != target.cell:
		target.lock_for(PULL_TIME)
		await target.force_move(dest, PULL_TIME)


## The farthest targetable enemy in reach.
func _pick_target(caster: BattleUnit) -> BattleUnit:
	var best: BattleUnit = null
	var best_score := -INF
	for node in caster.get_tree().get_nodes_in_group("units"):
		var enemy := node as BattleUnit
		if enemy == null or not caster._is_valid_target(enemy):
			continue
		var distance := caster.grid.get_distance(caster.cell, enemy.cell)
		if distance > range_cells:
			continue
		var score := float(distance)
		if score > best_score:
			best = enemy
			best_score = score
	return best


## Where the yank leaves `target`: up to pull_cells steps toward Codger, each into the free
## neighbouring cell nearest him (it must be nearer than the last), never his own. Stops
## early when the way is blocked. Units immune to crowd control, or that can't move, stay put.
func _pull_destination(caster: BattleUnit, target: BattleUnit) -> Vector2i:
	if target.is_cc_immune() or target.is_immobile():
		return target.cell
	var grid := caster.grid
	var at := target.cell
	for i in pull_cells:
		var best := at
		var best_distance := grid.get_distance(at, caster.cell)
		var best_world := INF
		for offset in HEX_NEIGHBOURS:
			var next: Vector2i = at + offset
			if not grid.can_place(next) or next == caster.cell:
				continue
			var distance := grid.get_distance(next, caster.cell)
			var world := grid.cell_to_world(next).distance_to(caster.global_position)
			if distance < best_distance or (distance == best_distance and best != at and world < best_world):
				best = next
				best_distance = distance
				best_world = world
		if best == at:
			break
		at = best
	return at

const HEX_NEIGHBOURS := [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]


## Gives Codger his Charge back when a cast found no legal target once its wind-up ended
## (can_use checked at the start, but the enemy may have died, moved or hidden since), so
## he casts again as soon as one is in reach instead of wasting it.
static func refund(caster: BattleUnit) -> void:
	caster.charge = caster.max_charge
	caster._update_charge_bar()


func _alive(unit) -> bool:
	return is_instance_valid(unit) and unit.alive


## A2: Celerity lost while the crookblade is embedded (the Gambit takes it off at the yank).
class EmbedSlow extends Status:
	var amount: float

	func _init(p_amount: float) -> void:
		amount = p_amount

	func modify_stat(_unit: BattleUnit, stat: Stats.Stat, value: float) -> float:
		return value - amount if stat == Stats.Stat.CELERITY else value

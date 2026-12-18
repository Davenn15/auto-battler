class_name BarrageGambit
extends Gambit
## Barrage launches a barrage of missiles, channelling while he fires them: he can't move or
## attack until the last one is away, and nothing cuts the channel short but his death. Each
## missile picks its own target as it launches: a random enemy within Range Cells, or the
## nearest enemy anywhere if none is in range. It follows that enemy and explodes on it,
## damaging every enemy within Blast Cells of where it lands.
## Damage per missile per enemy = Damage + Might Scaling x Might.
##   A2: more missiles.  A1: bigger blasts.

## How far away the enemies it aims at can be, in hex cells.
@export var range_cells: int = 5
@export var missiles: int = 8
## Seconds between missiles.
@export var interval: float = 0.08
## Blast radius of each missile, in hex cells (0.8 = most of a cell).
@export var blast_cells: float = 0.8
@export var damage: float = 60.0
@export var might_scaling: float = 0.4
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 0
## Aims at any enemy on the board, ignoring Range Cells (his Mortar Drone's volleys).
@export var whole_board: bool = false


func can_use(caster: BattleUnit) -> bool:
	return not _enemies_in_range(caster).is_empty()


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive:
		return
	caster.add_status(MissileChannel.new(self, missiles, interval))
	caster.show_float_text("Barrage", BarrageMissile.COLOR)


## Launches the next missile of the channel (MissileChannel calls this).
func fire_one(caster: BattleUnit) -> void:
	var target := _pick_target(caster)
	if target == null:
		return
	var hit := Stats.scaled(damage, might_scaling, caster.get_stat(Stats.Stat.MIGHT))
	var level := caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
	var amount := hit * caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE)
	fire(caster, target, blast_cells * caster.grid.cell_spacing(), amount, damage_type, level, 0.0)


## A random enemy in range, or the nearest enemy anywhere if none is; null if none is left.
func _pick_target(caster: BattleUnit) -> BattleUnit:
	var enemies := _enemies_in_range(caster)
	if not enemies.is_empty():
		return CombatRng.pick(enemies)
	return MissileChannel.nearest_enemy(caster)


## Launches one missile from `caster` at `target`, following it until it lands.
static func fire(caster: BattleUnit, target: BattleUnit, blast: float, amount: float, type: int,
		level: int, delay: float) -> void:
	var missile := BarrageMissile.new()
	missile.setup(caster, caster.global_position, target.global_position, blast, amount, type, level, delay)
	missile.target_unit = target
	caster.get_tree().current_scene.add_child(missile)
	missile.global_position = caster.global_position


func _enemies_in_range(caster: BattleUnit) -> Array[BattleUnit]:
	var result: Array[BattleUnit] = []
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit != null and unit.alive and unit.team != caster.team and unit.is_targetable() \
				and (whole_board or caster.grid.get_distance(caster.cell, unit.cell) <= range_cells):
			result.append(unit)
	return result


## Barrage channelling a missile Gambit (this one or his B's Injector): held in place (no
## moving, attacking or Gambits) while he fires its missiles one by one, every Interval
## seconds, the first at once. Stuns don't cut it short; it ends when the last is away.
class MissileChannel extends Status:
	var gambit   # a BarrageGambit or InjectorGambit: anything with fire_one(caster)
	var left_to_fire := 0
	var interval := 0.1
	var _wait := 0.0

	func _init(p_gambit: Gambit, p_count: int, p_interval: float) -> void:
		gambit = p_gambit
		left_to_fire = p_count
		interval = p_interval
		source_name = p_gambit.gambit_name

	func on_applied(unit: BattleUnit) -> void:
		unit.lock_for(0.1)

	func tick(unit: BattleUnit, delta: float) -> void:
		if not unit.alive:
			return
		_wait -= delta
		while _wait <= 0.0 and left_to_fire > 0:
			gambit.fire_one(unit)
			left_to_fire -= 1
			_wait += interval
		if left_to_fire <= 0:
			unit.remove_status(self)
			return
		unit.lock_for(0.1)   # channelling: no attacks, no moving

	## The nearest living, targetable enemy of `caster` anywhere on the board, or null.
	static func nearest_enemy(caster: BattleUnit) -> BattleUnit:
		var best: BattleUnit = null
		var best_distance := INF
		for node in caster.get_tree().get_nodes_in_group("units"):
			var unit := node as BattleUnit
			if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable():
				continue
			var distance := caster.global_position.distance_squared_to(unit.global_position)
			if distance < best_distance:
				best_distance = distance
				best = unit
		return best

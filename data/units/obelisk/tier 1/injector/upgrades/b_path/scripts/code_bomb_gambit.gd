class_name CodeBombGambit
extends Gambit
## Injector B (Injected): Injector gives itself Self Stacks of Mono-Virus, then lobs a
## corrupted code-bomb at its target. Where it lands, it deals Damage + Might Scaling x
## Might + Insight Scaling x Insight Insight damage (Gambit damage) to every enemy within
## Radius Cells.
##   B1: gains Might Gain Might and Insight Gain Insight for the rest of combat on each play.
##   B2: when Injector dies, it plays this Gambit (CodeBombDeathPassive): the bomb only,
##       no self-infect and no B1 gain.

@export var damage: float = 50.0
@export var might_scaling: float = 0.5
@export var insight_scaling: float = 0.65
@export_enum("Might:0", "Celerity:2", "Insight:1") var damage_type: int = 1
@export var radius_cells: int = 1
## Mono-Virus stacks it gives itself first.
@export var self_stacks: int = 1
## B1: attributes gained (rest of combat) every play.
@export var might_gain: float = 0.0
@export var insight_gain: float = 0.0


func can_use(caster: BattleUnit) -> bool:
	return target_for(caster) != null


func execute(caster: BattleUnit) -> void:
	if not is_instance_valid(caster) or not caster.alive or not caster.is_inside_tree():
		return
	var target := target_for(caster)
	if target == null:
		return
	if self_stacks > 0:
		MonoVirusStatus.infect(caster, self_stacks, 0)
		if KeepsakeVfx.enabled():
			var drip := CodeDrip.new()
			drip.z_index = 14
			caster.add_child(drip)
	if might_gain > 0.0:
		caster.add_status(PermanentStatStatus.new(Stats.Stat.MIGHT, might_gain))
	if insight_gain > 0.0:
		caster.add_status(PermanentStatStatus.new(Stats.Stat.INSIGHT, insight_gain))
	launch(caster, target)
	caster.show_float_text("Code-Bomb", VirusDosePassive.LIGHT)


## Lobs a bomb from `caster` at `target`. Sized now, so it still lands if Injector dies.
func launch(caster: BattleUnit, target: BattleUnit) -> void:
	var bomb := CodeBomb.new()
	bomb.grid = caster.grid
	bomb.team = caster.team
	bomb.credit_id = caster.get_credit_id()
	bomb.caster_id = caster.get_instance_id()
	bomb.target = target
	bomb.target_cell = target.cell
	bomb.radius_cells = radius_cells
	bomb.damage_type = damage_type
	bomb.hit = damage + might_scaling * caster.get_stat(Stats.Stat.MIGHT) + insight_scaling * caster.get_stat(Stats.Stat.INSIGHT)
	bomb.start = caster.global_position + Vector2(0, -10)
	bomb.z_index = 12
	caster.get_parent().add_child(bomb)
	bomb.global_position = bomb.start


## Its target, or the nearest enemy.
static func target_for(caster: BattleUnit) -> BattleUnit:
	var target := caster.target
	if is_instance_valid(target) and target.alive and target.team != caster.team and target.is_targetable():
		return target
	var best: BattleUnit = null
	var best_distance := 999999
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or unit == caster or not unit.alive or unit.team == caster.team or not unit.is_targetable():
			continue
		var distance := caster.grid.get_distance(caster.cell, unit.cell)
		if distance < best_distance:
			best_distance = distance
			best = unit
	return best


## The bomb in the air: a spinning glitchy cube on a lob, then a burst of violet hexes
## over every cell it hits.
class CodeBomb extends Node2D:
	const FLIGHT := 0.55
	const BURST := 0.45
	const ARC := 45.0
	var grid: BattleGrid
	var team := 0
	var credit_id := 0
	var caster_id := 0
	var target   # untyped: may be freed
	var target_cell := Vector2i.ZERO
	var radius_cells := 1
	var damage_type := 1
	var hit := 0.0
	var start := Vector2.ZERO
	var _age := 0.0
	var _landed := false
	var _center := Vector2.ZERO
	var _cells: Array = []

	func _physics_process(delta: float) -> void:
		_age += delta
		if not _landed:
			if is_instance_valid(target) and target.alive:
				target_cell = target.cell
			var land := grid.cell_to_world(target_cell)
			var t := minf(_age / FLIGHT, 1.0)
			global_position = start.lerp(land, t) + Vector2(0, -sin(t * PI) * ARC)
			if t >= 1.0:
				_land(land)
		elif _age >= FLIGHT + BURST:
			queue_free()

	func _land(at: Vector2) -> void:
		_landed = true
		_center = at
		global_position = at
		for cell in grid.all_cells():
			if grid.get_distance(target_cell, cell) <= radius_cells:
				_cells.append(cell)
		var caster: BattleUnit = null
		if caster_id != 0:
			caster = instance_from_id(caster_id) as BattleUnit
		for node in get_tree().get_nodes_in_group("units"):
			var unit := node as BattleUnit
			if unit == null or not unit.alive or unit.team == team or not unit.is_targetable() \
					or grid.get_distance(target_cell, unit.cell) > radius_cells:
				continue
			var level := 0
			var amount := hit
			if caster != null and caster.alive:
				level = caster.roll_effect_wrack(Stats.EffectKind.GAMBIT_DAMAGE)
				amount *= caster.effect_wrack_multiplier(level, Stats.EffectKind.GAMBIT_DAMAGE)
			BattleUnit.gambit_hit_next(caster, unit)   # can be Parried (Counterspell)
			var dealt := unit.take_damage(amount, level, damage_type, false, caster if caster != null and caster.alive else null)
			if caster != null and caster.alive:
				BattleUnit.gambit_damage_dealt(caster, unit, dealt)
			else:
				# Injector is gone (B2's bomb as it dies): the passive can't hear of it, so the
				# bomb infects on its behalf.
				if dealt > 0.0 and unit.alive:
					MonoVirusStatus.infect(unit, 1, credit_id)
			get_tree().call_group("damage_tracker", "record_damage", credit_id, dealt, true, "Code-Bomb")

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if not _landed:
			var glitch := int(_age * 12.0) % 3 - 1
			draw_set_transform(Vector2.ZERO, _age * 6.0)
			draw_rect(Rect2(-6, -6, 12, 12), Color(0.16, 0.07, 0.22))
			draw_rect(Rect2(-6 + glitch, -6, 12, 12), VirusDosePassive.COLOR, false, 1.5)
			draw_rect(Rect2(-2, -2, 4, 4), VirusDosePassive.LIGHT)
			draw_set_transform(Vector2.ZERO)
			return
		var t := clampf((_age - FLIGHT) / BURST, 0.0, 1.0)
		for cell in _cells:
			var hexagon := PackedVector2Array()
			for corner in grid.hex_corners_world(cell):
				hexagon.append(to_local(corner))
			var lift := 1.0 - t
			draw_colored_polygon(hexagon, Color(VirusDosePassive.COLOR, 0.55 * lift))
			hexagon.append(hexagon[0])
			draw_polyline(hexagon, Color(VirusDosePassive.LIGHT, 0.9 * lift), 1.5, true)


## B's self-infect: 0s and 1s dripping down onto Injector.
class CodeDrip extends Node2D:
	const TIME := 0.9
	var _age := 0.0

	func _process(delta: float) -> void:
		_age += delta
		if _age >= TIME:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		for i in 5:
			var k := fposmod(_age / TIME * 1.6 + i * 0.2, 1.0)
			var alpha := (1.0 - k) * (1.0 - _age / TIME * 0.5)
			draw_string(font, Vector2(-10 + i * 5, -40 + k * 34), "1" if i % 2 == 0 else "0",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(VirusDosePassive.LIGHT, alpha))

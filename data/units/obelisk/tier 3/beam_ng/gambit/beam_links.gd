class_name BeamLinks
extends RefCounted
## The beams of a Beam Gambit drawn on screen as a chain: from Beam to its target,
## then from each target to the next one it ricochets to. Also the target picking its
## Gambits share.

var _caster   # untyped: may be freed
var _lines: Array = []   # BeamStatus.BeamLine, one per link
## How its lines are drawn (BeamLine.Style): Focus Beam's laser sight puts its reticle on the
## first link's target; Shield Beam's soft bow.
var style: BeamStatus.BeamLine.Style = BeamStatus.BeamLine.Style.NORMAL


func _init(caster: BattleUnit) -> void:
	_caster = caster


## Draws Beam -> chain[0] -> chain[1] -> ...
func show(chain: Array, color: Color) -> void:
	if not KeepsakeVfx.enabled() or not is_instance_valid(_caster) or not _caster.is_inside_tree():
		return
	while _lines.size() < chain.size():
		var line := BeamStatus.BeamLine.new()
		line.z_index = 9
		_caster.get_tree().current_scene.add_child(line)
		_lines.append(line)
	for i in _lines.size():
		var line = _lines[i]
		if not is_instance_valid(line):
			continue
		line.visible = i < chain.size()
		if i < chain.size():
			line.owner_unit = _caster if i == 0 else chain[i - 1]
			line.target = chain[i]
			line.firing = true
			line.color = color
			line.style = style
			line.reticle = i == 0 and style == BeamStatus.BeamLine.Style.FOCUS


## How far the Beam has ramped (Beam.ramp_bonus): every link draws thicker and brighter.
func set_ramp(ramp: float) -> void:
	for line in _lines:
		if is_instance_valid(line):
			line.ramp = ramp


## A tick: a pulse down every link that's showing.
func pulse() -> void:
	for line in _lines:
		if is_instance_valid(line) and line.visible:
			line.pulse()


func clear() -> void:
	for line in _lines:
		if is_instance_valid(line):
			line.queue_free()
	_lines.clear()


## A Beam Gambit's own hum (Focus Beam's, Shield Beam's): `stream`, on the caster's Beam's note
## (a free one if it has none), sharing the volume with the other Beams' hums. The Gambit turns
## it on while the beam fires and stops it when it ends.
static func gambit_hum(caster: BattleUnit, stream: AudioStream) -> Sfx.Loop:
	var hum := Sfx.Loop.new(stream, BeamStatus.BEAM_HUM_GROUP, BeamStatus.BEAM_HUM_MAX)
	var note := BeamTone.ANY
	for status in caster.statuses:
		if status is BeamStatus:
			note = status.note
			break
	hum.pitch_scale = BeamTone.pitch(BeamTone.claim(hum, note))
	hum.share_volume = true
	return hum


## The ally of `caster` (not `caster`) within `range_cells` of `from`, not in `skip`, with the
## lowest share of its health; ties go to the nearest. Null if none.
static func lowest_ally(caster: BattleUnit, from: BattleUnit, range_cells: int, skip: Array) -> BattleUnit:
	var best: BattleUnit = null
	var best_share := INF
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or unit == caster or not unit.alive or not unit.active or unit.team != caster.team \
				or skip.has(unit):
			continue
		if caster.grid.get_distance(from.cell, unit.cell) > range_cells:
			continue
		var share := unit.health / maxf(unit.max_health, 1.0)
		if share < best_share - 0.0001 or (is_equal_approx(share, best_share) and best != null \
				and caster.grid.get_distance(from.cell, unit.cell) < caster.grid.get_distance(from.cell, best.cell)):
			best = unit
			best_share = share
	return best


## The nearest enemy of `caster` within `range_cells` of `from`, not in `skip`. Null if none.
static func nearest_enemy(caster: BattleUnit, from: BattleUnit, range_cells: int, skip: Array) -> BattleUnit:
	var best: BattleUnit = null
	for node in caster.get_tree().get_nodes_in_group("units"):
		var unit := node as BattleUnit
		if unit == null or not unit.alive or unit.team == caster.team or not unit.is_targetable() or skip.has(unit):
			continue
		var distance := caster.grid.get_distance(from.cell, unit.cell)
		if distance <= range_cells and (best == null or distance < caster.grid.get_distance(from.cell, best.cell)):
			best = unit
	return best

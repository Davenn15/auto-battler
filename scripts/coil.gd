class_name Coil
extends Status
## The Coil keyword: a Coiled unit is Hindered, can't move, and can't cast its Gambit (unlike
## Silence it still gains Charge; it just can't spend it until the Coil ends). It's crowd
## control: Immovability shortens it, 100 or more ignores it, and an item that lets control
## effects wrack lengthens it. Coiling a unit that's already Coiled keeps whichever Coil is
## longer (and the newer source). Furnace's Gambit uses it. When one runs out, the army that
## applied it may spread it on (Winding Wires, see WindingWiresEffect).

## How much a Coil Hinders by unless the source says otherwise.
const HINDER_SHARE := 0.4

var time_left: float
## Its length as it landed (after Immovability; the longer one's when refreshed).
var applied := 0.0
## The side that Coiled it (its source's team, or what the caller gave), 0 if unknown.
var team := 0
## False for a Winding Wires spread that was lengthened to its minimum: it spreads no further.
var spreads := true
## Who Coiled it (untyped: may be freed), and their instance id.
var source
var source_id := 0


## Coils `target` for `duration` seconds, Hindering it by `hinder_share` for as long.
## `source` (optional) is who did it: its items may wrack the Coil longer. Returns the Coil
## on the target (a refreshed one if it was already Coiled), or null if it didn't land.
## `by_team` is the side doing it when there's no source unit (an Ascension's Coils).
static func apply(target: BattleUnit, duration: float, source_unit = null, hinder_share := HINDER_SHARE, by_team := 0) -> Coil:
	if target == null or not target.alive or duration <= 0.0:
		return null
	if is_instance_valid(source_unit):
		duration *= source_unit.wrack_effect_multiplier(Stats.EffectKind.CONTROL, false, target)
	if target.is_cc_immune():
		target.show_float_text("Immune", BattleUnit.DODGE_COLOR)
		return null
	var hinder_time := duration   # HinderStatus shortens this itself
	duration *= target.crowd_control_multiplier()
	if duration <= 0.0:
		return null
	HinderStatus.hinder(target, hinder_share, hinder_time, true)
	if is_instance_valid(source_unit):
		for status in source_unit.statuses.duplicate():
			status.on_control_applied(source_unit, target)
	var side: int = source_unit.team if is_instance_valid(source_unit) else by_team
	for status in target.statuses:
		if status is Coil:
			if duration >= status.time_left:
				status.applied = duration
				status.spreads = true   # a fresh, longer Coil: it may spread again
			status.time_left = maxf(status.time_left, duration)
			status._set_source(source_unit)
			if side != 0:
				status.team = side
			target.show_float_text("Coiled", COLOR)
			target.crowd_controlled.emit(target)
			return status
	var coil := Coil.new()
	coil.time_left = duration
	coil.applied = duration
	coil.team = side
	coil._set_source(source_unit)
	target.add_status(coil)
	return coil


## The Coil on `unit` (by `by`, if given), or null.
static func on(unit: BattleUnit, by: BattleUnit = null) -> Coil:
	if not is_instance_valid(unit):
		return null
	for status in unit.statuses:
		if status is Coil and (by == null or status.source_id == by.get_instance_id()):
			return status
	return null


## Coil's steel grey (its pillar badge's glyph, and Furnace's cables).
const COLOR := Color("c9c9d1")


func _set_source(source_unit) -> void:
	if is_instance_valid(source_unit):
		source = source_unit
		source_id = source_unit.get_instance_id()


var _bands: Bands


func on_applied(unit: BattleUnit) -> void:
	unit.show_float_text("Coiled", COLOR)
	unit.crowd_controlled.emit(unit)
	if KeepsakeVfx.enabled():
		_bands = Bands.new()
		var size := KeepsakeVfx._sprite_size(unit)
		_bands.half_width = clampf(size.x * 0.42, 12.0, 30.0)
		_bands.height = clampf(size.y * 0.6, 24.0, 52.0)
		_bands.z_index = 11
		unit.add_child(_bands)


func on_removed(_unit: BattleUnit) -> void:
	if is_instance_valid(_bands):
		_bands.queue_free()


## Flashes the Coil bands on `unit` (if it's Coiled and they're drawn) in `color`.
static func flash(unit: BattleUnit, color: Color) -> void:
	var coil := Coil.on(unit)
	if coil != null and is_instance_valid(coil._bands):
		coil._bands.flash(color)


## Coil never stops Charge, even mid-Gambit.
func blocks_charge_gain(_unit: BattleUnit) -> bool:
	return false


func blocks_movement(_unit: BattleUnit) -> bool:
	return true


func blocks_gambit(_unit: BattleUnit) -> bool:
	return true


func tick(unit: BattleUnit, delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		unit.remove_status(self)
		WindingWiresEffect.spread(self, unit)   # ran its course: it may spread on


## The Coil's look: three dark grey cable bands round the unit's body. The back half of each
## is faint, the front half thick with a darker edge; a dash pattern slides round them and
## they pulse tighter.
class Bands extends Node2D:
	const DARK := Color("26262b")
	const CABLE := Color("3d3d45")
	const BANDS := 3
	const SEGMENTS := 20
	const FLASH_TIME := 0.25
	var half_width := 18.0
	var height := 36.0
	var _time := 0.0
	var _flash_left := 0.0
	var _flash_color := Color.WHITE

	## Lights the bands up in `color` for a moment (Grouser's squeezes).
	func flash(color: Color) -> void:
		_flash_color = color
		_flash_left = FLASH_TIME

	func _process(delta: float) -> void:
		_time += delta
		_flash_left = maxf(_flash_left - delta, 0.0)
		queue_redraw()

	func _draw() -> void:
		var squeeze := 1.0 - 0.06 * (0.5 + 0.5 * sin(_time * TAU / 1.2))
		var rx := half_width * squeeze
		var ry := rx * 0.28
		var top := -8.0 - height * 0.5
		for b in BANDS:
			var y := top + height * (b + 0.5) / BANDS
			var back := PackedVector2Array()
			for i in SEGMENTS + 1:
				var a := PI + PI * i / SEGMENTS
				back.append(Vector2(cos(a) * rx, y + sin(a) * ry))
			draw_polyline(back, Color(CABLE, 0.45), 2.5, true)
			var front := PackedVector2Array()
			for i in SEGMENTS + 1:
				var a := PI * i / SEGMENTS
				front.append(Vector2(cos(a) * rx, y + sin(a) * ry))
			draw_polyline(front, DARK, 5.0, true)
			# The dashes sliding round: two segments on, one off, stepping along over time.
			var shift := int(_time * 6.0)
			var dash := CABLE.lerp(_flash_color, _flash_left / FLASH_TIME)
			for i in SEGMENTS:
				if (i + shift) % 3 != 0:
					draw_line(front[i], front[i + 1], dash, 3.5, true)

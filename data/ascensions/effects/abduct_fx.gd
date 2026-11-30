class_name AbductFx
extends Node2D
## A unit being abducted (Mother-Chip's A1 execute): a copy of its sprite rises into the air
## while it dissolves from the bottom up into code pixels in Mother-Chip's colours that drift
## upward, until nothing is left. Looks only: the unit itself is already gone.

const TIME := 1.1
const RISE := 70.0             # pixels the sprite rises over TIME
const PIXELS_PER_SECOND := 40.0
const PIXEL_LIFE := 0.7
const PIXEL_SIZE := 3.0
const PIXEL_DRIFT := 60.0      # pixels a code pixel drifts up over its life

const SHADER := """
shader_type canvas_item;
uniform float cut_y = 1000.0;   // local y below which the sprite is gone
varying float local_y;
void vertex() { local_y = VERTEX.y; }
void fragment() {
	if (local_y > cut_y) { discard; }
	COLOR = texture(TEXTURE, UV) * COLOR;
}
"""

static var _shader: Shader

var _body: Sprite2D
var _material: ShaderMaterial
var _rect: Rect2       # the sprite's rect in its own space
var _scale := Vector2.ONE
var _age := 0.0
var _spawn := 0.0
var _pixels: Array = []   # [position, age, light?]


## Plays the abduction at `unit` (call before it's removed).
static func play(unit: BattleUnit) -> void:
	if not KeepsakeVfx.enabled() or unit.sprite == null or not unit.is_inside_tree():
		return
	var sprite := unit.sprite as Sprite2D
	if sprite == null:
		return
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var fx := AbductFx.new()
	fx._body = sprite.duplicate(0) as Sprite2D   # same texture, frame, region, offset, flip
	for child in fx._body.get_children():
		child.queue_free()   # no glows, badges or other effects riding along
	fx._material = ShaderMaterial.new()
	fx._material.shader = _shader
	fx._body.material = fx._material
	fx._body.position = Vector2.ZERO
	fx._body.rotation = 0.0
	fx._scale = sprite.global_scale
	fx._body.scale = fx._scale
	fx._rect = sprite.get_rect()
	fx.add_child(fx._body)
	fx.z_index = 12
	unit.get_tree().current_scene.add_child(fx)
	fx.global_position = sprite.global_position
	fx.global_rotation = sprite.global_rotation


func _process(delta: float) -> void:
	_age += delta
	var t := minf(_age / TIME, 1.0)
	_body.position.y = -RISE * t
	# The cut line climbs from the sprite's bottom to its top.
	var cut := lerpf(_rect.end.y, _rect.position.y, t)
	_material.set_shader_parameter("cut_y", cut)
	if t < 1.0:
		_spawn += delta * PIXELS_PER_SECOND
		while _spawn >= 1.0:
			_spawn -= 1.0
			var x := randf_range(_rect.position.x, _rect.end.x) * _scale.x
			_pixels.append([Vector2(x, cut * _scale.y + _body.position.y), 0.0, randf() < 0.35])
	for p in _pixels:
		p[1] += delta
	_pixels = _pixels.filter(func(p): return p[1] < PIXEL_LIFE)
	if t >= 1.0 and _pixels.is_empty():
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var color: Color = ChipPassive.COLOR
	var light: Color = ChipPassive.LIGHT
	for p in _pixels:
		var life: float = p[1] / PIXEL_LIFE
		var at: Vector2 = p[0] + Vector2(0, -PIXEL_DRIFT * life)
		draw_rect(Rect2(at - Vector2.ONE * PIXEL_SIZE / 2.0, Vector2.ONE * PIXEL_SIZE), Color(light if p[2] else color, 1.0 - life))

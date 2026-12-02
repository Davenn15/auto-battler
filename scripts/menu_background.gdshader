// The main menu's background (G6, "Floor glow"): dark at the top, a little lighter in the
// middle, and a warm glow along the bottom (where the background fights stand) that slowly
// pulses brighter and dimmer.
shader_type canvas_item;

uniform vec4 top_color : source_color = vec4(0.043, 0.043, 0.063, 1.0);     // #0b0b10
uniform vec4 middle_color : source_color = vec4(0.067, 0.067, 0.094, 1.0);  // #111118
uniform float middle_at = 0.6;   // how far down the middle colour sits
uniform vec4 glow_dim : source_color = vec4(0.133, 0.094, 0.118, 1.0);      // the glow at its faintest
uniform vec4 glow_bright : source_color = vec4(0.18, 0.118, 0.141, 1.0);    // and at its brightest
uniform float pulse_speed = 0.35;   // radians per second (about 18 seconds per pulse)

void fragment() {
	float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed);
	vec4 glow = mix(glow_dim, glow_bright, pulse);
	float y = UV.y;
	vec4 color = y < middle_at
			? mix(top_color, middle_color, y / middle_at)
			: mix(middle_color, glow, (y - middle_at) / (1.0 - middle_at));
	COLOR = color;
}

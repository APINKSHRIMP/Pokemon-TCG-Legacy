shader_type canvas_item;
render_mode unshaded;

// Scenery going past a train or a boat (Passing_Scenery.gd), at an hour of its own: view_* are the rows of
// Time_Of_Day_Grade.rows_at(), not the map's.

#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform vec4 view_red = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 view_green = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 view_blue = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec4 view_curve = vec4(0.0);   // w: how far the lamps are on
uniform bool has_lights = false;
uniform sampler2D lights_texture : filter_nearest, repeat_enable;
// Nothing before the picture's left edge / after its right one; otherwise it repeats.
uniform bool starts = false;
uniform bool ends = false;
// Picture px blurred along the way it moves.
uniform float smear = 0.0;
// Water: from row `near_from` down each row runs further ahead, the last one by `near_run` px.
uniform float near_from = -1.0;
uniform float near_run = 0.0;

const int SAMPLES = 8;

varying vec4 node_modulate;

void vertex() {
	node_modulate = COLOR;
}

float there(vec2 uv) {
	return (starts && uv.x < 0.0) || (ends && uv.x >= 1.0) ? 0.0 : 1.0;
}

void fragment() {
	vec2 uv = UV;
	if (near_from >= 0.0) {
		float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y) + 1.0;
		float depth = max((row - near_from) / (1.0 / TEXTURE_PIXEL_SIZE.y - near_from), 0.0);
		uv.x += near_run * depth * depth * TEXTURE_PIXEL_SIZE.x;
	}
	vec4 c = textureLod(TEXTURE, uv, 0.0) * there(uv);
	if (smear > 0.5) {
		vec4 sum = vec4(0.0);
		for (int i = 0; i < SAMPLES; i++) {
			vec2 at = uv + vec2((float(i) / float(SAMPLES - 1) - 0.5) * smear * TEXTURE_PIXEL_SIZE.x, 0.0);
			vec4 s = textureLod(TEXTURE, at, 0.0) * there(at);
			sum += vec4(s.rgb * s.a, s.a);
		}
		c = sum.a > 0.0 ? vec4(sum.rgb / sum.a, sum.a / float(SAMPLES)) : vec4(0.0);
	}
	float lamps = min(view_curve.w, 1.0);
	c.rgb = tod_apply(c.rgb, view_red, view_green, view_blue, view_curve.xyz);
	if (has_lights && lamps > 0.0) {
		vec4 lit = textureLod(lights_texture, uv, 0.0) * there(uv);
		float k = lit.a * lamps;
		float a = k + c.a * (1.0 - k);
		c = vec4(a > 0.0 ? (lit.rgb * k + c.rgb * c.a * (1.0 - k)) / a : c.rgb, a);
	}
	COLOR = c * node_modulate;
}

shader_type canvas_item;
render_mode blend_mul, unshaded;
// Cloud shadows drifting over an open map (Living_Map.gd), by day only. The picture repeats; its edges are map pixels.

#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform sampler2D clouds : filter_nearest, repeat_enable;
uniform vec2 drift = vec2(9.0, 3.5);   // px a second
uniform float dark = 0.10;

varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float shade = texture(clouds, (floor(spot - drift * TIME) + 0.5) / 1536.0).r;
	float now = dark * (1.0 - clamp(tod_curve.w * 1.6, 0.0, 1.0)) * shade;
	COLOR = vec4(vec3(1.0) - vec3(1.0, 0.92, 0.70) * now, 1.0);
}

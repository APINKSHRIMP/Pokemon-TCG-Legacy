shader_type canvas_item;

// ============================================================
// COIN CALL BLUR — the live board, heavily blurred and darkened
// ============================================================
//   progress 0.0  the board exactly as it is
//   progress 1.0  a dark, soft wash of it, for the coins to sit on
//
// The blur is a golden-angle disc of taps read from a lower mip level, so a wide
// radius stays smooth.
// ============================================================

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float radius_px = 46.0;    // blur radius at progress 1.0
uniform float blur_lod  = 3.5;     // mip level at progress 1.0
uniform float darken    = 0.34;    // brightness left at progress 1.0

const int TAPS = 32;
const float GOLDEN_ANGLE = 2.39996323;

void fragment() {
	float p = clamp(progress, 0.0, 1.0);
	vec3 acc = vec3(0.0);
	for (int i = 0; i < TAPS; i++) {
		float r = sqrt((float(i) + 0.5) / float(TAPS)) * radius_px * p;
		float a = float(i) * GOLDEN_ANGLE;
		vec2 uv = SCREEN_UV + vec2(cos(a), sin(a)) * r * SCREEN_PIXEL_SIZE;
		acc += textureLod(screen_tex, clamp(uv, vec2(0.001), vec2(0.999)), blur_lod * p).rgb;
	}
	acc /= float(TAPS);
	COLOR = vec4(acc * mix(1.0, darken, p), COLOR.a);
}

shader_type canvas_item;

// ============================================================
// UI FROST - frosted glass behind a translucent surface (2026-12-09, user)
// ============================================================
// Drawn BEHIND a see-through panel, chip, slot or button (FrostGlass puts it there
// with show_behind_parent): whatever is on screen under the rect, blurred, in a
// rounded mask. The surface's own translucent fill then draws over it, so the
// result reads as frosted glass rather than clear glass.
//
// The blur is a lower mip level of the screen copy plus a 9-tap tent around it,
// so it is soft without the blocky look a single low mip has.
// ============================================================

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2  rect_size = vec2(100.0, 100.0);
uniform float corner_radius = 12.0;
uniform float blur_lod = 3.5;        // mip level: higher = blurrier
uniform float tap_px = 6.0;          // spread of the 9 taps, in screen px

float rounded_mask(vec2 p, vec2 size, float r) {
	r = min(r, min(size.x, size.y) * 0.5);
	vec2 q = abs(p - size * 0.5) - (size * 0.5 - vec2(r));
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
	return clamp(0.5 - d, 0.0, 1.0);
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * tap_px;
	vec3 c = textureLod(screen_tex, SCREEN_UV, blur_lod).rgb * 4.0;
	c += textureLod(screen_tex, SCREEN_UV + vec2( px.x, 0.0), blur_lod).rgb * 2.0;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, 0.0), blur_lod).rgb * 2.0;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0,  px.y), blur_lod).rgb * 2.0;
	c += textureLod(screen_tex, SCREEN_UV + vec2(0.0, -px.y), blur_lod).rgb * 2.0;
	c += textureLod(screen_tex, SCREEN_UV + px, blur_lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV - px, blur_lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(px.x, -px.y), blur_lod).rgb;
	c += textureLod(screen_tex, SCREEN_UV + vec2(-px.x, px.y), blur_lod).rgb;
	c /= 16.0;
	COLOR = vec4(c, rounded_mask(UV * rect_size, rect_size, corner_radius) * COLOR.a);
}

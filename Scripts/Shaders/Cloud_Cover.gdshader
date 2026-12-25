shader_type canvas_item;
render_mode unshaded;

// Cloud drifting over a map (Cloud_Cover.gd), in the map's own pixels, thinner around the player.

uniform vec2 area = vec2(1000.0);
uniform vec2 player = vec2(0.0);
uniform float clear_within = 34.0;
uniform float thick_from = 190.0;
uniform vec4 tint : source_color = vec4(0.93, 0.96, 1.0, 1.0);
uniform float thinnest = 0.2;
uniform float thickest = 0.93;
uniform float grain = 3.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 at = floor(UV * area / grain) * grain;
	vec2 drift = vec2(TIME * 9.0, TIME * 1.5);
	float puffs = noise((at + drift) / 150.0) * 0.55 + noise((at + drift * 1.7) / 62.0) * 0.3 + noise((at + drift * 2.6) / 24.0) * 0.15;
	float near = smoothstep(clear_within, thick_from, distance(at, player));
	float cover = mix(thinnest, thickest, near) * mix(0.72, 1.0, smoothstep(0.3, 0.62, puffs));
	COLOR = vec4(mix(tint.rgb * 0.92, tint.rgb, floor(puffs * 7.0) / 6.0), floor(cover * 14.0) / 14.0 * COLOR.a);
}

shader_type canvas_item;
render_mode unshaded;

// Cloud drifting over a map (Cloud_Cover.gd), in the map's own pixels, thinner around the player.

uniform vec2 area = vec2(1000.0);
uniform vec2 player = vec2(0.0);
uniform float clear_within = 34.0;
uniform float thick_from = 210.0;
uniform vec4 lit : source_color = vec4(0.97, 0.985, 1.0, 1.0);
uniform vec4 shaded : source_color = vec4(0.79, 0.86, 0.94, 1.0);
uniform vec4 light_colour : source_color = vec4(1.0);
uniform float thinnest = 0.12;
uniform float thickest = 0.97;

const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

vec2 slope(ivec2 cell) {
	uint n = uint(cell.x) * 1597334677u ^ uint(cell.y) * 3812015801u;
	n = (n ^ (n >> 15u)) * 2246822519u;
	n = (n ^ (n >> 13u)) * 3266489917u;
	float turn = float((n ^ (n >> 16u)) & 65535u) / 65536.0 * TAU;
	return vec2(cos(turn), sin(turn));
}

// Gradient noise, 0 to 1: no cell of it shows as a square.
float billow(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	ivec2 c = ivec2(cell);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float top = mix(dot(slope(c), f), dot(slope(c + ivec2(1, 0)), f - vec2(1.0, 0.0)), u.x);
	float low = mix(dot(slope(c + ivec2(0, 1)), f - vec2(0.0, 1.0)), dot(slope(c + ivec2(1, 1)), f - vec2(1.0, 1.0)), u.x);
	return mix(top, low, u.y) * 0.7 + 0.5;
}

float cloud(vec2 p, float time) {
	float sum = 0.0;
	float part = 0.5;
	for (int i = 0; i < 4; i++) {
		sum += billow(p + vec2(time * (0.05 + 0.02 * float(i)), 0.0)) * part;
		p = TURN * p * 2.03 + vec2(17.3, 5.1);
		part *= 0.5;
	}
	return sum / 0.9375;
}

void fragment() {
	vec2 at = UV * area;
	vec2 p = at / 150.0;
	vec2 bend = vec2(billow(p * 0.8 + TIME * 0.02), billow(p * 0.8 + 31.0 - TIME * 0.02)) - 0.5;
	float puffs = cloud(p + bend * 0.3, TIME);
	float above = cloud(p + bend * 0.3 + vec2(-0.05, -0.13), TIME);
	float body = smoothstep(0.34, 0.6, puffs);
	float near = smoothstep(clear_within, thick_from, distance(at, player) + (puffs - 0.5) * 170.0);
	float light = clamp(0.62 + (puffs - above) * 2.6 + (body - 0.5) * 0.35, 0.0, 1.0);
	COLOR = vec4(mix(shaded.rgb, lit.rgb, light) * light_colour.rgb, mix(thinnest, thickest, near) * mix(0.7, 1.0, body) * COLOR.a);
}

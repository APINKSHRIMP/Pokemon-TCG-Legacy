shader_type canvas_item;
render_mode unshaded;
// Thin fog that drifts over the ground at night (Forest_Magic.gd).
uniform float amount = 0.0;
uniform float speed = 1.0;
uniform float density = 0.38;
uniform vec3 colour : source_color = vec3(0.42, 0.60, 0.72);
uniform vec2 size = vec2(1000.0);
uniform float edge = 90.0;

varying vec2 spot;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float t = TIME * speed;
	vec2 p = spot * vec2(0.0042, 0.0085);
	float bend = noise2(p * 0.8 + vec2(t * 0.02, 0.0));
	float n = 0.62 * noise2(p + vec2(-t * 0.035, bend * 1.2)) + 0.38 * noise2(p * 2.3 + vec2(-t * 0.06, t * 0.015));
	vec2 inside = min(UV, 1.0 - UV) * size;
	float rim = smoothstep(0.0, edge, min(inside.x, inside.y));
	COLOR = vec4(colour * COLOR.rgb, smoothstep(0.34, 0.78, n) * density * amount * rim * COLOR.a);
}

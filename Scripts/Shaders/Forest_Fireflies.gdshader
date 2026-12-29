shader_type canvas_item;
render_mode blend_add, unshaded;
// One firefly in every square (Forest_Magic.gd): it wanders about in there and lights up now and then.
// INSTANCE_CUSTOM: two starting points, its pace, and from how far into the evening it comes out.

uniform float strength = 0.0;
uniform float side = 72.0;
uniform float speed = 1.0;
uniform vec3 colour : source_color = vec3(0.86, 1.0, 0.42);

varying flat vec4 own;

void vertex() {
	own = INSTANCE_CUSTOM;
}

void fragment() {
	float t = TIME * speed * (0.6 + 0.6 * own.z);
	vec2 ph = own.xy * TAU;
	vec2 at = vec2(sin(t * 0.37 + ph.x) + 0.5 * sin(t * 0.83 + ph.y), 0.7 * sin(t * 0.29 + ph.y) + 0.45 * sin(t * 0.71 + ph.x));
	float d = length((UV - 0.5) * side - at * side * 0.23);
	float blink = speed > 0.0 ? smoothstep(-0.25, 0.75, sin(t * 0.9 + ph.x * 3.0)) : 0.8;
	float out_now = smoothstep(own.w, own.w + 0.15, strength);
	float light = 1.0 - smoothstep(0.7, 1.5, d) + 0.38 * exp(-d * d / 16.0);
	COLOR = vec4(colour * light * blink * out_now * COLOR.rgb, 1.0);
}

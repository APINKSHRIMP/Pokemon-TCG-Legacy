shader_type canvas_item;
render_mode unshaded;
// A dark hall with one soft pool of light on the floor and the beam that falls into it.

uniform vec2 pool;               // the middle of the light, in the map's pixels
uniform vec2 pool_size = vec2(44.0, 30.0);
uniform float dark : hint_range(0.0, 1.0) = 0.0;
uniform vec4 night : source_color = vec4(0.012, 0.015, 0.045, 1.0);
uniform vec4 beam_colour : source_color = vec4(1.0, 0.93, 0.74, 1.0);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 off = place - pool;
	float lit = 1.0 - smoothstep(0.72, 1.12, length(off / pool_size));
	float up = clamp(-off.y / 230.0, 0.0, 1.0);
	float wide = mix(pool_size.x * 0.95, 7.0, up);
	float beam = step(off.y, 0.0) * (1.0 - smoothstep(wide * 0.55, wide, abs(off.x))) * (1.0 - up * 0.35);
	float glow = max(beam * 0.13, lit * 0.1);
	float shade = 0.86 * (1.0 - max(lit, beam * 0.12));
	float a = shade + glow * (1.0 - shade);
	COLOR = vec4(mix(night.rgb, beam_colour.rgb, glow / max(a, 0.001)), a * dark);
}

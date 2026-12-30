shader_type canvas_item;
render_mode unshaded, blend_disabled;
/* The lighthouse's lamp from above: two beams going round, long out to the sides and short towards
   and away from us, and a halo at the lamp. Lights up what it passes over and hangs in the air a little. */

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec2 size = vec2(2400.0, 1500.0);
uniform float turn = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 colour = vec3(1.0, 0.86, 0.52);

const float SQUASH = 0.62;
const vec2 ROOF = vec2(0.0, -78.0);
const vec2 ROOF_SIZE = vec2(78.0, 66.0);

float beam(vec2 p, float facing) {
	vec2 along = vec2(cos(facing), sin(facing));
	float far = dot(p, along);
	float side = abs(dot(p, vec2(-along.y, along.x)));
	float wide = 13.0 + far * 0.19;
	float edge = 1.0 - smoothstep(0.25, 1.0, side / wide);
	float core = 1.0 - smoothstep(0.0, 0.42, side / wide);
	float reach = smoothstep(4.0, 60.0, far) * pow(clamp(1.0 - far / 1180.0, 0.0, 1.0), 1.5);
	return (edge * 0.62 + core * 0.38) * reach;
}

void fragment() {
	vec3 under = texture(screen, SCREEN_UV).rgb;
	vec2 p = floor((UV - 0.5) * size) + 0.5;
	float roof = smoothstep(0.92, 1.04, length((p - ROOF) / ROOF_SIZE));
	float halo = exp(-length(p * vec2(1.0, 1.25)) / 46.0);
	vec2 flat_p = vec2(p.x, p.y / SQUASH);
	float lit = (beam(flat_p, turn) + beam(flat_p, turn + PI)) * roof;
	/* The lamp blinks at us when a beam comes round to the front. */
	float blink = pow(abs(sin(turn)), 14.0);
	float glow = halo * (0.38 + 0.5 * blink);
	vec3 light = colour * (lit * 2.1 + glow * 0.8);
	COLOR = vec4(under * (1.0 + light * strength) + colour * (lit * 0.17 + glow * 0.42) * strength, 1.0);
}

shader_type canvas_item;
render_mode unshaded;
// Every small thing in the air of a map (Living_Map.gd): one square each, its whole path worked out here from the clock, so
// nothing runs in script. Everything lands on whole map pixels.
// INSTANCE_CUSTOM: x = which kind + its own chance (0..1), y = picture row or strength, zw = how far it may roam.

#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform sampler2D bits : filter_nearest, repeat_disable;
const float CELL = 12.0;
const vec2 CELLS = vec2(8.0, 9.0);
global uniform float world_wind;

varying flat vec2 cell;
varying flat vec2 look;   // how solid, and 1 = keeps its own colour at night

float hash(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

void vertex() {
	int kind = int(INSTANCE_CUSTOM.x);
	float own = fract(INSTANCE_CUSTOM.x);
	float row = INSTANCE_CUSTOM.y;
	vec2 room = INSTANCE_CUSTOM.zw;
	float night = clamp(tod_curve.w, 0.0, 1.0);
	float t = TIME;
	vec2 at = vec2(0.0);
	cell = vec2(0.0, row);
	look = vec2(1.0, 0.0);
	float ph = own * TAU;
	if (kind == 0) {
		// Smoke, or steam (a smaller room): puffs climb, swell and thin out downwind.
		float life = room.y / 9.0;
		float u = fract(t / life + own);
		float turn = hash(floor(t / life + own) + own * 57.0);
		at = vec2(room.x * u * u + 2.0 * sin(u * 5.0 + turn * TAU), -room.y * u);
		cell.x = min(floor(u * 4.6), 3.0) + (turn > 0.5 ? 4.0 : 0.0);
		look.x = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.35, 1.0, u)) * 0.74;
	} else if (kind == 1) {
		// A butterfly: from flower to flower by day, resting a while on each.
		float step_no = floor(t / 7.0 + own * 9.0);
		float u = fract(t / 7.0 + own * 9.0);
		vec2 from = vec2(hash(step_no + own * 91.0), hash(step_no * 1.7 + own * 37.0)) - 0.5;
		vec2 to = vec2(hash(step_no + 1.0 + own * 91.0), hash((step_no + 1.0) * 1.7 + own * 37.0)) - 0.5;
		float go = smoothstep(0.35, 1.0, u);
		float up = sin(clamp((u - 0.35) / 0.65, 0.0, 1.0) * PI);
		at = mix(from, to, go) * room - vec2(0.0, up * (9.0 + 3.0 * sin(t * 5.0 + ph)));
		at.x += up * 5.0 * sin(t * 2.3 + ph);
		cell.x = mod(floor(t * (up > 0.02 ? 9.0 : 1.1) + own * 7.0), 2.0) + 2.0 * floor(own * 3.99);
		look.x = 1.0 - smoothstep(0.05, 0.35, night);
	} else if (kind == 2) {
		// Moths round a lamp.
		float a = t * (1.5 + own) * (own > 0.5 ? 1.0 : -1.0) + ph;
		at = vec2(cos(a) * (6.0 + 5.0 * sin(t * 0.9 + ph * 3.0)), sin(a * 1.31) * 5.0 + 2.0 * sin(t * 3.1 + ph)) * room.x / 9.0;
		cell.x = mod(floor(t * 11.0 + own * 5.0), 2.0);
		look = vec2(smoothstep(0.45, 0.9, night) * 0.9, 1.0);
	} else if (kind == 3) {
		// Petals and leaves: they come down across the room, swinging, carried by the wind.
		float life = 7.0 + 4.0 * hash(own * 71.0);
		float n = floor(t / life + own * 5.0);
		float u = fract(t / life + own * 5.0);
		vec2 start = vec2(hash(n + own * 31.0), hash(n * 1.3 + own * 13.0)) - 0.5;
		at = start * room + vec2(u * 34.0 * (0.4 + 0.35 * world_wind) + 5.0 * sin(u * 9.0 + ph), u * 46.0);
		cell.x = mod(floor(t * 3.0 + own * 11.0), 4.0) + (own > 0.6 ? 4.0 : 0.0);
		look.x = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.88, 1.0, u));
	} else if (kind == 4) {
		// Snow over the whole room, wrapping round.
		vec2 fall = vec2(9.0 + 5.0 * own, 17.0 + 10.0 * hash(own * 17.0));
		vec2 start = vec2(hash(own * 311.0), hash(own * 173.0)) * room;
		at = mod(start + fall * t + vec2(4.0 * sin(t * 0.8 + ph), 0.0), room) - room * 0.5;
		cell.x = own > 0.72 ? 1.0 : 0.0;
		look.x = 0.85;
	} else if (kind == 5) {
		// A glint on crystal, gold or glass.
		float u = fract(t * 0.21 + own * 3.0);
		at = (vec2(hash(floor(t * 0.21 + own * 3.0) + own * 9.0), hash(floor(t * 0.21 + own * 3.0) * 2.1 + own * 5.0)) - 0.5) * room;
		cell.x = 4.0 + min(floor(abs(u - 0.09) / 0.03), 3.0);
		look = vec2(u < 0.18 ? 0.95 : 0.0, 1.0);
	} else if (kind == 6) {
		// Bubbles.
		float life = room.y / 13.0;
		float u = fract(t / life + own);
		float n = floor(t / life + own);
		at = vec2((hash(n + own * 77.0) - 0.5) * room.x + 1.4 * sin(t * 2.6 + ph), room.y * (0.5 - u));
		cell.x = 4.0 + floor(hash(n * 3.0 + own * 7.0) * 2.99);
		look.x = 0.8 * step(0.04, u) * step(u, 0.97) * step(0.4, hash(n + own * 19.0));
	}
	VERTEX = VERTEX * CELL + floor(at + 0.5);
}

void fragment() {
	vec4 c = texture(bits, (cell + UV) / CELLS);
	c.rgb = mix(tod_grade(c.rgb), c.rgb, look.y);
	COLOR = vec4(c.rgb, c.a * look.x) * COLOR;
}

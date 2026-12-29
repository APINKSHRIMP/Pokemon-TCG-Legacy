shader_type canvas_item;

// Every world CanvasItem on an outdoor map wears this (Time_Of_Day_Grade.grade_node).
//
// TileMapLayers also get the sheet's "_Open_Lights.png" (or, at Bedtime, "_Closed_Lights.png")
// overlay: same size and layout as the sheet, transparent except lit windows / lamps.

#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform bool has_lights = false;
uniform sampler2D lights_texture : filter_nearest, repeat_disable;
// Godot draws TileSet atlases from a padded copy (1px border round every tile, on by
// default), so UV is in padded space.
uniform bool atlas_padded = true;
uniform float tile_px = 16.0;

// The colour BEFORE grading, handed to light(): a lamp reveals what is really there (its
// daytime colour, tinted by the light) instead of brightening the night-tinted colour,
// which turned warm lamps pink on purple paving and mint on grass.
varying vec3 day_albedo;

// Scene fades tween the scene root's modulate to BLACK - the rgb, not the alpha - and the lit
// pixels come from their own texture, so without this they stayed lit on a black screen.
varying vec4 node_modulate;

// =============================================================================================
// WORLD FX -- wind, sea waves + surf, pond ripples, water glints, grass gusts.
// =============================================================================================
uniform bool has_fx = false;
uniform sampler2D fx_map : filter_nearest, repeat_disable;
// Painted tree walls (TreeLine*.png on a TextureRect / Sprite2D).
uniform bool image_sway = false;

// Sun glints, written by Time_Of_Day_Grade.apply_clock() from GLINT_KEYS (soft blue morning,
// white-gold midday, warm sunset, none at night). rgb = colour, a = strength;
// shape: x = how many (x density), y = typical size (0 = single pixel, 1 = big star),
// z = size spread (0 = all alike, 1+ = a few much bigger ones among small ones).
global uniform vec4 world_glint;
global uniform vec4 world_glint_shape;
// Wind strength through the day (Time_Of_Day_Grade WIND_KEYS): calmer morning, gustier night.
global uniform float world_wind;
// Sea strength through the day (Time_Of_Day_Grade WAVE_KEYS): 1 in the morning, rougher towards midnight.
global uniform float world_wave;

uniform float wind_wavelength = 640.0;   // world px between gusts as they roll across the map
uniform float wind_travel = 0.09;        // how fast gusts roll across (gust lengths per second)
uniform float wind_flutter = 1.3;        // speed of the gentle back-and-forth
uniform float wind_lean = 0.6;           // how much a gust pushes everything one way
uniform float canopy_px = 1.65;          // tree tops: sideways sway at the top of the tree (sprite px)
uniform float bend_px = 1.05;            // flowers: sway at the top of the plant
uniform float tree_wall_px = 0.68;      // painted tree walls: sway
uniform float leaf_rustle = 0.10;        // light flickering over leaves as gusts pass (0 = off)
uniform float sea_wave_length = 72.0;    // world px between wave crests
uniform float sea_wave_speed = 0.9;
uniform float sea_distort = 26.62;
uniform float sea_shade = 0.0192;
uniform float sea_crest = 0.0128;
uniform float sea_glint_amount = 0.7;    // sun glints on the sea (x world_glint density)
uniform float surf_foam = 0.9;           // whiteness of the foam line
uniform float surf_wet = 0.12;           // how much darker sand looks right after a wave
uniform float pond_distort = 1.0;        // tiny ripple warp
uniform float pond_rock_px = 0.6;        // gentle back-and-forth rocking of the pond pattern (sprite px)
uniform float pond_night_boost = 0.3;    // share of the sea's night build-up the ponds get (0 = none)
uniform float pond_glint_amount = 1.0;   // sun glints (x world_glint density)
uniform float glint_density = 0.007;     // base share of water pixels that can sparkle
uniform float glint_speed = 2.2;         // twinkle speed
uniform float lamp_glint_density = 0.015;// sparkles where a lamp / the lighthouse beam lands at night
uniform float lamp_glint_gain = 1.0;     // their brightness
uniform float lamp_evening_tint = 2.0;
uniform float sea_lamp_glint = 2.0;      // x lamp sparkles on the sea + beach water (lighthouse beam)
uniform float pond_lamp_glint = 1.25;    // x lamp sparkles on ponds / rivers
uniform float gust_strength = 0.075;     // brightness of wind patches rolling over the grass
uniform float gust_speed = 60.0;         // world px per second
uniform float gust_spacing = 380.0;      // world px between patches

const int FX_CANOPY = 1;
const int FX_BEND = 2;
const int FX_SEA = 3;
const int FX_POND = 4;
const int FX_GUST = 5;
const int FX_FRAMES = 7;

varying vec2 world_px;      // canvas position, so gusts and waves roll across the whole map
varying float lamp_glint;   // fragment -> light(): sparkle a lamp's light can bring out

// ---- SURF ------------------------------------------------------------------------------------
// Waves that run up a whole beach, from every side. surf_map is the map at half size
// (<sheet>_Surf.png): red = how far from the water's edge (128 = the edge, 8 a sprite pixel, more up
// the beach), green = bare sand or water.
uniform bool has_surf = false;
uniform sampler2D surf_map : filter_linear, repeat_disable;
uniform float surf_run_px = 6.0;       // how far a wave runs up the sand
uniform float surf_start_px = 11.0;    // how far out its white line first shows
uniform float surf_beat = 0.15;        // waves per second

// ---- LIVING WATER ----------------------------------------------------------------------------
// What every water pixel of a map does (Living_Shores.gd, made by Utilities/Living_Maps/shores.py):
// alpha = its kind, grey = how far it lies from the bank, the sand or the splash.
uniform bool has_shore = false;
uniform sampler2D shore_map : filter_nearest, repeat_disable;
uniform sampler2D shore_index : filter_nearest, repeat_disable;   // map block -> its place in shore_map
uniform vec2 shore_at;                 // world px of the first block's corner
uniform float shore_foam = 0.85;       // whiteness of the foam on walls, piers and rocks
uniform float river_speed = 26.0;      // px a second
uniform float fall_speed = 64.0;

// ---- FRAMES -----------------------------------------------------------------------------------
// Tiles that play frames (World_Tile_FX.gd, Map_Data/Living/Frames.json): flags, sails, fountains.
uniform bool still = false;            // the option for less movement: frames stop
uniform sampler2D frames : filter_nearest, repeat_disable;
varying flat float model_scale;

// ---- BOATS (World_Boat_Bob.gd gives each moored boat its own copy of this material) ----------
// The whole boat bobs as one piece around boat_pivot.
uniform bool boat = false;
uniform vec2 boat_pivot;           // world px: the boat's centre
uniform vec4 boat_amp;             // heave px, drift px, tilt (radians), size pulse (fraction)
uniform vec4 boat_beat;            // heave rad/s, heave phase, drift rad/s, drift phase
uniform vec2 boat_tilt_beat;       // tilt rad/s, tilt phase (its own beat: random side rock)
uniform float boat_wave_share = 0.5;  // how much of the clock's sea build-up the boats feel
uniform float boat_gain = 1.1;
// Riders (the player, Pokemon, NPCs, the rod... standing on a deck) wear a copy with the boat's
// numbers, boat_mix easing 0..1 as they step on / off, and boat_soft off (their art is fine
// enough that soft pixel edges would just blur it).
uniform float boat_mix = 1.0;
uniform bool boat_soft = true;
// The boats' clock, written every frame by World_Boat_Bob.gd so its GDScript twin of this motion
// (World_Boat_Bob.offset_at -- keep the two in step) lands on exactly the same spot.
global uniform float boat_time;
varying vec2 boat_fix_uv;

// ---- noise ------------------------------------------------------------------------------------
float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), f);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// ---- wind -------------------------------------------------------------------------------------
// 0..1: how strong the gust is here right now.
float gust_at(float x) {
	return smoothstep(0.3, 0.9, noise1(x / wind_wavelength - TIME * wind_travel));
}

// Sideways push, roughly -0.5..1.2: a lean with each gust plus a soft flutter that never stops.
float wind(float x) {
	float g = gust_at(x);
	float flutter = 0.55 * sin(TIME * wind_flutter + x * 0.043)
			+ 0.45 * sin(TIME * wind_flutter * 1.71 + x * 0.019 + 1.3);
	return world_wind * (wind_lean * g + (0.3 + 0.7 * g) * 0.5 * flutter);
}

// Soft moving light patches on leaves (multiplier around 1).
float rustle(vec2 p, vec3 rgb) {
	float g = gust_at(p.x);
	float n = noise2(p * 0.09 + vec2(-TIME * 0.7, TIME * 0.25)) - 0.5;
	float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
	return 1.0 + leaf_rustle * n * (0.35 + 0.65 * g) * smoothstep(0.15, 0.45, lum);
}

// ---- water ------------------------------------------------------------------------------------
// Wave phase at a point: crests roll north (towards the beach); their lines wander a little.
float swell_phase(vec2 p) {
	float wander = (noise1(p.x * 0.006 + TIME * 0.03) - 0.5) * 5.0;
	return p.y * TAU / sea_wave_length + TIME * sea_wave_speed + wander;
}

// Sea surface height (and the swell part alone, 0..1, peaking on crests).
float sea_height(vec2 p, out float swell) {
	swell = pow(0.5 + 0.5 * sin(swell_phase(p)), 2.0);
	float chop = 0.5 * sin(dot(p, vec2(0.83, 0.55)) * 0.19 + TIME * 1.2)
			+ 0.5 * sin(dot(p, vec2(-0.62, 0.78)) * 0.15 - TIME * 0.9);
	float n = noise2(p * 0.055 + vec2(TIME * 0.11, -TIME * 0.21));
	return swell + 0.25 * chop + 0.35 * n;
}

// Gentle pond surface: slow overlapping ripples, no swell.
float pond_height(vec2 p) {
	return 0.5 * noise2(p * 0.07 + vec2(TIME * 0.12, TIME * 0.05))
			+ 0.5 * noise2(p * 0.11 + vec2(-TIME * 0.09, TIME * 0.13));
}

bool is_water(vec4 s) {
	return s.a > 0.5 && s.b > s.r + 0.12 && s.b > 0.4;
}

// 0..1 twinkle of a sparkle spot at sprite pixel p.
float twinkle(vec2 p, float density, float seed) {
	float h = hash12(p + seed);
	float rate = glint_speed * (0.6 + 0.8 * h);
	float cyc = TIME * rate + h * TAU;
	if (hash12(p + seed * 1.7 + 13.1 * floor(cyc / TAU)) >= density) {
		return 0.0;
	}
	return smoothstep(0.55, 1.0, sin(cyc));
}

// Each sparkle spot's own size: most stay near `size`, a few (more with `spread`) grow big.
float spot_size(vec2 q, float size, float spread) {
	float h = hash12(q + 5.31);
	return clamp(size * (1.0 + spread * (3.0 * h * h * h * h - 0.4)), 0.0, 1.0);
}

// A sparkle at sprite pixel p: the spot's own twinkle, plus the arms of any big spot 1-2 px away.
float sparkle(vec2 p, float density, float size, float spread, float seed) {
	float g = twinkle(p, density, seed);
	if (size <= 0.01) {
		return g;
	}
	vec2 o[4] = vec2[4](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
	for (int i = 0; i < 4; i++) {
		vec2 q1 = p + o[i];
		float s1 = spot_size(q1, size, spread);
		if (s1 > 0.01) {
			g = max(g, twinkle(q1, density, seed) * (0.2 + 0.5 * s1));
		}
		vec2 q2 = p + o[i] * 2.0;
		float s2 = spot_size(q2, size, spread);
		if (s2 > 0.55) {
			g = max(g, twinkle(q2, density, seed) * (s2 - 0.55) * 0.9);
		}
	}
	return g;
}

// A wave at map spot p: its white line rolls in, runs up the sand as a thin sheet of water and
// slides back, leaving the sand dark until it dries. Each stretch of beach keeps its own time.
vec3 surf_at(vec3 rgb, vec2 p, float d) {
	float run = surf_run_px * (1.0 + 0.4 * (world_wave - 1.0));
	float u = fract(TIME * surf_beat + noise2(p * 0.004) * 2.5);
	float coming = min(u / 0.6, 1.0);
	float going = max((u - 0.6) / 0.4, 0.0);
	float front = mix(-surf_start_px, run, 1.0 - (1.0 - coming) * (1.0 - coming));
	front = mix(front, -1.5, smoothstep(0.0, 1.0, going));
	float white = smoothstep(0.0, 0.5, coming) * (1.0 - smoothstep(0.0, 0.8, going));
	float broken = smoothstep(0.2, 0.7, noise2(p * 0.4 + vec2(TIME * 0.5, -TIME * 0.35)));
	float behind = front - d;
	float passed = smoothstep(0.0, 1.0, behind);
	if (d > 0.0) {
		float wet = max(passed, going > 0.0 ? 1.0 : 1.0 - coming) * (1.0 - smoothstep(run - 1.5, run + 0.5, d));
		rgb *= 1.0 - surf_wet * wet;
		rgb = mix(rgb, vec3(0.60, 0.86, 0.88), 0.5 * passed);
	}
	float line = smoothstep(-0.7, 0.3, behind) * (1.0 - smoothstep(0.8, 3.4, behind));
	return mix(rgb, vec3(0.97, 0.99, 1.0), line * white * surf_foam * (0.5 + 0.5 * broken));
}

vec3 surf(vec3 rgb, vec2 p) {
	vec4 s = texture(surf_map, p * 0.5 / vec2(textureSize(surf_map, 0)));
	float d = (s.r * 255.0 - 128.0) / 8.0;
	return s.g < 0.5 || abs(d) > 14.0 ? rgb : surf_at(rgb, p, d);
}

// Whole pixels only: every edge below is a step on the map's own pixel grid.
vec3 living_water(vec3 rgb, vec2 p) {
	ivec2 at = ivec2(floor(p - shore_at));
	ivec2 block = at / 64;
	ivec2 blocks = textureSize(shore_index, 0);
	if (at.x < 0 || at.y < 0 || block.x >= blocks.x || block.y >= blocks.y) {
		return rgb;
	}
	vec4 slot = texelFetch(shore_index, block, 0);
	if (slot.r == 0.0) {
		return rgb;
	}
	ivec2 cell = ivec2(slot.rg * 255.0 + 0.5) - ivec2(1, 0);
	vec4 s = texelFetch(shore_map, cell * 64 + at - block * 64, 0);
	int kind = int(s.a * 255.0 + 0.5);
	if (kind == 0) {
		return rgb;
	}
	float grey = s.r * 255.0;
	float d = grey / 8.0;
	vec2 q = floor(p);
	vec3 foam = vec3(0.95, 0.985, 1.0);
	if (kind == 100 || kind == 120) {
		return surf_at(rgb, q, (grey - 128.0) / 8.0);
	}
	if (kind == 80) {
		// The sea against stone: a broken line that swells and thins, and a fainter one sliding back out.
		float place = noise2(q * 0.021) * 3.0;
		float beat = TIME * 0.17 + place;
		float swell = 0.5 + 0.5 * sin(beat * TAU);
		float torn = noise2(q * 0.27 + vec2(TIME * 0.35, -TIME * 0.22));
		float wide = (0.5 + 2.4 * swell) * (0.2 + 1.2 * torn);
		if (d < wide) {
			return mix(rgb, foam, shore_foam * (0.5 + 0.4 * step(d, wide - 0.9)));
		}
		float out_u = fract(beat + 0.72);
		float ring = mix(2.0, 10.5, out_u);
		if (abs(d - ring) < 0.55 && torn > 0.42 + 0.25 * out_u) {
			return mix(rgb, foam, 0.42 * (1.0 - out_u));
		}
		return rgb;
	}
	if (kind == 40) {
		// Still water: a thin bright rim, and now and then a ring leaving the bank.
		float beat = TIME * 0.10 + noise2(q * 0.017) * 4.0;
		float torn = noise2(q * 0.23 + vec2(TIME * 0.12, TIME * 0.17));
		if (d < 1.2 && torn > 0.36) {
			return mix(rgb, foam, 0.34);
		}
		float u = fract(beat);
		if (abs(d - mix(1.0, 9.5, u)) < 0.55 && torn > 0.38) {
			return mix(rgb, foam, 0.26 * (1.0 - u));
		}
		return rgb;
	}
	if (kind == 160) {
		// A stream: short bright dashes carried along, quicker in the middle, and foam on the banks.
		float run = TIME * river_speed * (0.7 + 0.3 * smoothstep(1.0, 9.0, d));
		float lane = floor(q.x / 2.0);
		float y = q.y - floor(run) + hash11(lane) * 97.0;
		float h = hash12(vec2(lane, floor(y / 22.0)));
		float dash = step(mod(y, 22.0), 4.0 + 8.0 * h) * step(0.72, h);
		vec3 c = mix(rgb, vec3(0.66, 0.88, 1.0), 0.55 * dash);
		float torn = noise2(vec2(q.x * 0.3, (q.y - floor(run * 0.6)) * 0.16));
		return d < 2.6 * torn ? mix(c, foam, 0.6) : c;
	}
	if (kind == 200) {
		// Falling water: long strands of three blues, white where it goes over the edge.
		float run = floor(TIME * fall_speed);
		float strand = noise2(vec2(q.x * 0.36, (q.y - run) * 0.045));
		float thin = noise2(vec2(q.x * 0.9 + 40.0, (q.y - run * 1.25) * 0.07));
		vec3 c = mix(vec3(0.318, 0.612, 0.878), vec3(0.561, 0.773, 0.933), step(0.47, strand));
		c = mix(c, vec3(0.80, 0.92, 0.99), step(0.70, thin));
		float lip = 2.0 + 6.0 * noise2(vec2(q.x * 0.55, TIME * 1.6));
		return d < lip ? foam : c;
	}
	if (kind == 220) {
		// Spray: the cloud boils, its rim comes and goes.
		float boil = noise2(q * vec2(0.24, 0.30) + vec2(0.0, TIME * 1.7));
		float puff = noise2(q * 0.11 - vec2(TIME * 0.5, TIME * 0.8));
		vec3 c = mix(vec3(0.66, 0.84, 0.96), foam, step(0.52, 0.55 * boil + 0.45 * puff + 0.05 * min(d, 4.0)));
		return c;
	}
	// A basin: rings run out from where the water lands.
	float u = fract((d * 2.0 - TIME * 7.0) / 13.0);
	float faint = clamp(1.0 - d / 24.0, 0.0, 1.0);
	return mix(rgb, vec3(0.78, 0.92, 1.0), step(u, 0.11) * 0.6 * faint);
}

// Pixel art drawn with soft one-screen-pixel edges between texels instead of hard nearest steps,
// so a sprite can sit (and glide) at fractional positions without its pixels popping.
vec4 smooth_px(sampler2D tex, vec2 uv) {
	ivec2 size = textureSize(tex, 0);
	vec2 p = uv * vec2(size);
	vec2 seam = floor(p + 0.5);
	vec2 d = max(fwidth(p), vec2(0.0001));
	vec2 w = clamp((p - seam) / d, -0.5, 0.5) + 0.5;
	ivec2 i1 = ivec2(seam);
	ivec2 i0 = i1 - ivec2(1);
	ivec2 mx = size - ivec2(1);
	vec4 a = texelFetch(tex, clamp(i0, ivec2(0), mx), 0);
	vec4 b = texelFetch(tex, clamp(ivec2(i1.x, i0.y), ivec2(0), mx), 0);
	vec4 c = texelFetch(tex, clamp(ivec2(i0.x, i1.y), ivec2(0), mx), 0);
	vec4 e = texelFetch(tex, clamp(i1, ivec2(0), mx), 0);
	a.rgb *= a.a; b.rgb *= b.a; c.rgb *= c.a; e.rgb *= e.a;   // premultiplied: no dark fringes
	vec4 r = mix(mix(a, b, w.x), mix(c, e, w.x), w.y);
	if (r.a > 0.0) {
		r.rgb /= r.a;
	}
	return r;
}

// ---- tile lookup ------------------------------------------------------------------------------
vec4 fx_at(ivec2 tile) {
	ivec2 size = textureSize(fx_map, 0);
	if (tile.x < 0 || tile.y < 0 || tile.x >= size.x || tile.y >= size.y) {
		return vec4(0.0);
	}
	return texelFetch(fx_map, tile, 0);
}

int fx_id(vec4 f) {
	return int(f.r * 255.0 + 0.5);
}

// Texture sample at continuous tile-local position lp (0..tile_px) of atlas cell `cell`.
vec4 tile_sample(sampler2D tex, vec2 tps, vec2 cell, vec2 lp) {
	lp = clamp(lp, vec2(0.0), vec2(tile_px - 0.001));
	return texture(tex, (cell * (tile_px + 2.0) + 1.0 + lp) * tps);
}

void vertex() {
	node_modulate = COLOR;
	model_scale = length(MODEL_MATRIX[0].xy);
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	boat_fix_uv = vec2(0.0);
	if (boat) {
		float k = boat_gain * (1.0 + boat_wave_share * (world_wave - 1.0));
		float t = boat_time;
		float ph = t * boat_beat.x + boat_beat.y;
		// Smooth sines only (they ease in and out at the top and bottom of every bob); a slow
		// second swell keeps it from looking mechanical.
		float heave = 0.8 * sin(ph) + 0.2 * sin(ph * 0.47 + boat_beat.w * 2.3);
		float drift = sin(t * boat_beat.z + boat_beat.w);
		float tilt = 0.7 * sin(t * boat_tilt_beat.x + boat_tilt_beat.y)
				+ 0.3 * sin(t * boat_tilt_beat.x * 1.61 + boat_tilt_beat.y * 0.5);
		float ang = boat_amp.z * tilt * k;
		// Size pulse: a touch bigger riding up a swell, and a touch wider/narrower as it rocks.
		float grow = boat_amp.w * k;
		vec2 sc = vec2(1.0 + grow * (0.6 * sin(ph + 0.8) + 0.6 * tilt), 1.0 + grow * sin(ph + 0.8));
		vec2 d = (world_px - boat_pivot) * sc;
		d = vec2(d.x * cos(ang) - d.y * sin(ang), d.x * sin(ang) + d.y * cos(ang));
		vec2 moved = boat_pivot + d + vec2(drift * boat_amp.y, heave * boat_amp.x) * k;
		moved = mix(world_px, moved, boat_mix);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(moved, 0.0, 1.0)).xy;
		// Pixel snap will round `moved` to whole screen pixels.
		vec2 s0 = (CANVAS_MATRIX * vec4(world_px, 0.0, 1.0)).xy;
		vec2 s1 = (CANVAS_MATRIX * vec4(moved, 0.0, 1.0)).xy;
		vec2 fix_px = floor(s1 + 0.5) - (floor(s0 + 0.5) + (s1 - s0));
		mat4 to_screen = CANVAS_MATRIX * MODEL_MATRIX;
		mat2 m = mat2(to_screen[0].xy, to_screen[1].xy);
		boat_fix_uv = TEXTURE_PIXEL_SIZE * (inverse(m) * fix_px);
	}
	// Tree tops lean: each corner moves by the sway weight at its height, so the tree bends
	// smoothly from a still trunk to a swaying top with no seams between tiles.
	if (has_fx && atlas_padded) {
		float cell_px = tile_px + 2.0;
		vec2 px = UV / TEXTURE_PIXEL_SIZE;
		vec2 cell = floor(px / cell_px);
		vec4 f = fx_at(ivec2(cell));
		if (fx_id(f) == FX_CANOPY) {
			float top = (px.y - cell.y * cell_px) < cell_px * 0.5 ? 1.0 : 0.0;
			float w = mix(f.b, f.g, top);
			VERTEX.x += canopy_px * w * wind(world_px.x);
		}
	}
}

void fragment() {
	vec4 c = COLOR;  // already texture * modulate in 4.6 -- multiplying by TEXTURE again squares it
	lamp_glint = 0.0;
	vec3 glint_add = vec3(0.0);   // sun glint, added AFTER the grade so it keeps its own colour
	float sun = world_glint.a;
	vec2 wp = world_px;
	vec2 pc = floor(wp) + 0.5;   // this sprite pixel's centre: sparkles stay crisp pixels
	if (boat) {
		c = boat_soft ? smooth_px(TEXTURE, UV + boat_fix_uv) : texture(TEXTURE, UV + boat_fix_uv);
		c *= node_modulate;
	}

	if (has_fx && atlas_padded) {
		float cell_px = tile_px + 2.0;
		vec2 pcont = UV / TEXTURE_PIXEL_SIZE;
		vec2 cell = floor(pcont / cell_px);
		vec2 lp = pcont - cell * cell_px - 1.0;   // continuous, 0..tile_px inside the tile
		vec4 f = fx_at(ivec2(cell));
		int fx = fx_id(f);

		if (fx == FX_CANOPY) {
			c.rgb *= rustle(wp, c.rgb);
		} else if (fx == FX_BEND) {
			// Bottom of the plant still, top sways.
			float w = mix(f.g, f.b, clamp(lp.y / tile_px, 0.0, 1.0));
			float s = bend_px * w * wind(wp.x);
			if (abs(s) > 0.01) {
				c = tile_sample(TEXTURE, TEXTURE_PIXEL_SIZE, cell, vec2(lp.x - s, lp.y)) * node_modulate;
			}
		} else if (fx == FX_SEA) {
			float swell;
			float h0 = sea_height(wp, swell);
			float sw2;
			vec2 grad = vec2(sea_height(wp + vec2(1.0, 0.0), sw2) - h0, sea_height(wp + vec2(0.0, 1.0), sw2) - h0);
			// Warp the water pattern.
			float shade_k = f.b;
			int edge = int(f.g * 255.0 + 0.5);
			if (edge < 255) {
				float t = 0.0;
				if ((edge & 1) != 0) { t = max(t, 1.0 - smoothstep(0.0, tile_px, lp.y)); }
				if ((edge & 2) != 0) { t = max(t, 1.0 - smoothstep(0.0, tile_px, tile_px - lp.y)); }
				if ((edge & 4) != 0) { t = max(t, 1.0 - smoothstep(0.0, tile_px, lp.x)); }
				if ((edge & 8) != 0) { t = max(t, 1.0 - smoothstep(0.0, tile_px, tile_px - lp.x)); }
				shade_k = mix(f.b, f.a, t);
			}
			vec2 sp = lp + grad * sea_distort * world_wave * shade_k;
			if (f.g > 0.5) {
				sp = mod(sp, vec2(tile_px));
			}
			c = tile_sample(TEXTURE, TEXTURE_PIXEL_SIZE, cell, sp) * node_modulate;
			// Light and shade follow the whole wave as one smooth sine, so there are no strips with
			// edges: brightest on the crest, fading gradually to darkest in the trough.
			float ph = swell_phase(wp);
			c.rgb *= 1.0 + 0.5 * sea_shade * world_wave * shade_k * cos(ph);
			float crest_k = sea_crest * shade_k * (1.0 + 0.4 * (world_wave - 1.0));
			c.rgb = mix(c.rgb, vec3(0.9, 0.96, 1.0), crest_k * (0.5 + 0.5 * sin(ph)));
			float gate = 0.35 + 0.65 * smoothstep(0.3, 0.9, swell);
			glint_add = world_glint.rgb * sun * gate
					* sparkle(pc, glint_density * sea_glint_amount * world_glint_shape.x, world_glint_shape.y, world_glint_shape.z, 0.0);
			lamp_glint = gate * sparkle(pc, lamp_glint_density * sea_lamp_glint, 0.4, 0.6, 71.0);
		} else if (fx == FX_POND) {
			if (is_water(c)) {
				// Gentle rocking (rows out of step, like soft waves) plus slow ripples.
				float k = 1.0 + pond_night_boost * (world_wave - 1.0);
				float h0 = pond_height(wp);
				vec2 grad = vec2(pond_height(wp + vec2(1.0, 0.0)) - h0, pond_height(wp + vec2(0.0, 1.0)) - h0);
				vec2 rock = pond_rock_px * vec2(sin(TIME * 0.9 + wp.y * TAU / 90.0),
						0.5 * sin(TIME * 0.63 + wp.x * TAU / 153.0));
				vec4 r = tile_sample(TEXTURE, TEXTURE_PIXEL_SIZE, cell, lp + (rock + grad * pond_distort * 4.0) * k) * node_modulate;
				if (is_water(r)) {
					c = r;
				}
				glint_add = world_glint.rgb * sun
						* sparkle(pc, glint_density * pond_glint_amount * world_glint_shape.x, world_glint_shape.y, world_glint_shape.z, 0.0);
				lamp_glint = sparkle(pc, lamp_glint_density * pond_lamp_glint, 0.4, 0.6, 71.0);
			}
		} else if (fx == FX_FRAMES) {
			// Which picture strip: g, b = its first tile in `frames`, a = tiles across. The lower half of the
			// lookup holds this tile's place in the block, the pictures a second (x 8) and how many there are.
			ivec4 strip = ivec4(f * 255.0 + 0.5);
			ivec4 play = ivec4(fx_at(ivec2(cell) + ivec2(0, textureSize(fx_map, 0).y / 2)) * 255.0 + 0.5);
			vec2 facing = vec2(dFdx(UV.x) * dFdx(wp.x) < 0.0 ? -1.0 : 1.0, 1.0);   // a mirrored tile
			vec2 corner = floor(wp - facing * (lp + vec2(play.xy) * tile_px) * model_scale + 0.5);
			float turn = still ? 0.0 : TIME * float(play.z) / 8.0 + hash12(corner) * float(play.w);
			int now = int(turn) % max(play.w, 1);
			ivec2 px = ivec2(clamp(lp, vec2(0.0), vec2(tile_px - 0.01)));
			c = texelFetch(frames, (strip.yz + play.xy + ivec2(now * strip.w, 0)) * int(tile_px) + px, 0) * node_modulate;
		} else if (fx == FX_GUST) {
			float d = dot(pc, vec2(0.94, 0.34)) - TIME * gust_speed;
			float band = pow(max(sin(d * TAU / gust_spacing), 0.0), 4.0);
			band *= 0.5 + 0.5 * noise2(pc * 0.02 + vec2(TIME * 0.05, 0.0));
			c.rgb *= 1.0 + gust_strength * band;
		}
	}

	if (image_sway) {
		// Painted tree walls: soft patchy sway (no straight seams), trunks along the bottom still.
		float w = 1.0 - smoothstep(0.82, 0.95, UV.y);
		float patch = noise2(wp * 0.035 + vec2(TIME * 0.35, TIME * 0.1)) - 0.5;
		float s = tree_wall_px * w * (0.6 * wind(wp.x) + 0.9 * patch);
		vec2 uv = UV - vec2(s * TEXTURE_PIXEL_SIZE.x, 0.0);
		if (abs(s) > 0.01) {
			c = (uv.x < 0.0 || uv.x > 1.0) ? vec4(0.0) : texture(TEXTURE, uv) * node_modulate;
		}
		c.rgb *= rustle(wp, c.rgb);
	}

	if (has_surf) {
		c.rgb = surf(c.rgb, wp);
	}
	if (has_shore && c.a > 0.5) {
		c.rgb = living_water(c.rgb, wp);
	}

	day_albedo = c.rgb;
	c.rgb = tod_grade(c.rgb) + glint_add * c.a;
	if (has_lights && tod_curve.w > 0.0) {
		vec2 px = (boat ? UV + boat_fix_uv : UV) / TEXTURE_PIXEL_SIZE;
		if (atlas_padded) {
			px -= floor(px / (tile_px + 2.0)) * 2.0 + 1.0;
		}
		vec4 lit = texture(lights_texture, px / vec2(textureSize(lights_texture, 0)));
		float k = lit.a * min(tod_curve.w, 1.0) * COLOR.a;  // COLOR.a: still honours modulate fades
		vec3 lit_rgb = lit.rgb * max(tod_curve.w, 1.0);     // Bedtime's 10% brighter lights
		float a = k + c.a * (1.0 - k);
		if (a > 0.0) {
			c.rgb = (lit_rgb * node_modulate.rgb * k + c.rgb * c.a * (1.0 - k)) / a;
		}
		c.a = a;
	}
	COLOR = c;
}

// Godot's default light() with day_albedo in place of the graded COLOR, plus water sparkles
// where the light lands (lamps by the ponds, the lighthouse beam sweeping the sea).
void light() {
	vec3 lit = LIGHT_COLOR.rgb * LIGHT_ENERGY;
	// While the grade is warm (red well above blue) the lamp lights the GRADED colour instead, raised back
	// to its daytime brightness, so lit spots stay evening-tinted.
	vec3 luma_w = vec3(0.299, 0.587, 0.114);
	vec3 graded = tod_grade(day_albedo);
	vec3 eve_albedo = graded * min(dot(day_albedo, luma_w) / max(dot(graded, luma_w), 0.02), 1.6);
	vec3 mid = tod_grade(vec3(0.5));
	float warm = clamp((mid.r - mid.b) / max(mid.r, 0.01) * lamp_evening_tint, 0.0, 1.0);
	vec3 albedo = mix(day_albedo, eve_albedo, warm);
	LIGHT = vec4(albedo * lit + lamp_glint * lamp_glint_gain * min(lit, vec3(1.5)), LIGHT_COLOR.a);
}

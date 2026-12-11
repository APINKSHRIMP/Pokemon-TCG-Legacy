shader_type canvas_item;

// Recording clock (Gif_Director): when >= 0 the stripes scroll by this instead of TIME,
// so trailer clips cut together without the stripes jumping.
global uniform float stripe_clock;
float stripe_time(float t) { return stripe_clock >= 0.0 ? stripe_clock : t; }
#include "res://Scripts/Shaders/Split_Rings.gdshaderinc"

// ============================================================
// UI FIELD — the play area / content background
// ============================================================
// Replaces the white and light-blue-dot backgrounds.
//
// One node, one draw.
//
//     base  ->  left wash  ->  right wash  ->  top tint  ->  bottom tint
//
// The two washes are OPAQUE colours fading to nothing, so they recolour large
// areas; the two tints are low-alpha accent colours that only warm the edges.
//
// Counter-scrolling is deliberate: this scrolls LEFT while the chrome bars
// scroll RIGHT, which is what stops a static board feeling dead.
// ============================================================

uniform vec4 base_color : source_color = vec4(0.090, 0.067, 0.149, 1.0);   // 171126

// Washes — opaque at the centre, gone by the edge of their ellipse.
uniform vec4  wash_left        : source_color = vec4(0.141, 0.090, 0.251, 1.0);  // 241740
uniform vec2  wash_left_centre  = vec2(0.20, 0.30);
uniform vec2  wash_left_radius  = vec2(0.95, 0.80);
uniform vec4  wash_right       : source_color = vec4(0.227, 0.082, 0.200, 1.0);  // 3A1533
uniform vec2  wash_right_centre = vec2(0.88, 0.80);
uniform vec2  wash_right_radius = vec2(0.95, 0.80);

// Tints — carry their own low alpha, and sit mostly OFF-SCREEN (centre y of
// -0.10 and 1.12) so only the falloff is visible along the top and bottom.
uniform vec4  tint_top        : source_color = vec4(0.910, 0.271, 0.608, 0.18);  // E8459B 18%
uniform vec2  tint_top_centre  = vec2(0.50, -0.10);
uniform vec2  tint_top_radius  = vec2(1.05, 0.80);
uniform vec4  tint_bottom     : source_color = vec4(0.961, 0.475, 0.231, 0.16);  // F5793B 16%
uniform vec2  tint_bottom_centre = vec2(0.50, 1.12);
uniform vec2  tint_bottom_radius = vec2(1.05, 0.80);

// Same colour and alpha the chevrons had; bigger and sparser than the bars' rings so the two
// layers read as separate planes.
uniform vec4  stripe_color : source_color = vec4(1.0, 1.0, 1.0, 0.04);
uniform vec2  ring_cell        = vec2(150.0, 130.0);   // px between rings, x and y
uniform float ring_diameter    = 38.0;                 // px
uniform float ring_spin_period = 5.0;                  // seconds per turn
uniform float scroll_speed = -5.833;  // px/s along +X; negative drifts LEFT

uniform vec2 rect_size = vec2(1920.0, 1080.0);

// MATCH BACKDROP MODE (MatchBackdrop.add_field): draw ONLY the rings, on a
// transparent ground, so the blurred overworld screenshot behind shows through.
uniform bool  stripes_only = false;

// Falloff of a radial in UV space. 1.0 at the centre, 0.0 once `stop` of the way
// across the ellipse.
//
// ── LINEAR, NOT SMOOTHSTEP, AND IT STOPS EARLY ───────────────
//
// Smoothstep eases in AND out, so a crisp centre became a soft dome.
float radial(vec2 uv, vec2 centre, vec2 radius, float stop) {
	vec2 d = (uv - centre) / max(radius * stop, vec2(0.0001));
	return clamp(1.0 - length(d), 0.0, 1.0);
}

// How far across its own ellipse each layer fades out.
const float WASH_STOP = 0.65;
const float TINT_STOP = 0.62;

void fragment() {
	vec3 col = base_color.rgb;

	// Washes: opaque colour, so mix by the falloff alone.
	//
	// RIGHT FIRST, THEN LEFT.
	col = mix(col, wash_right.rgb, radial(UV, wash_right_centre, wash_right_radius, WASH_STOP) * wash_right.a);
	col = mix(col, wash_left.rgb,  radial(UV, wash_left_centre,  wash_left_radius,  WASH_STOP) * wash_left.a);

	// Tints: alpha-over, so the falloff multiplies the colour's own alpha.
	col = mix(col, tint_top.rgb,    radial(UV, tint_top_centre,    tint_top_radius,    TINT_STOP) * tint_top.a);
	col = mix(col, tint_bottom.rgb, radial(UV, tint_bottom_centre, tint_bottom_radius, TINT_STOP) * tint_bottom.a);

	// Split rings, in pixel space so they never stretch with the rect.
	vec2  p = UV * rect_size;
	float ink = split_ring_ink(p, stripe_time(TIME), scroll_speed, ring_cell, ring_diameter, ring_spin_period);
	if (stripes_only) {
		// x COLOR.a: the rect's modulate, so fading the stripes in or out actually works.
		COLOR = vec4(stripe_color.rgb, clamp(ink * stripe_color.a, 0.0, 1.0) * COLOR.a);
	} else {
		col = mix(col, stripe_color.rgb, ink * stripe_color.a);
		COLOR = vec4(col, 1.0);
	}
}

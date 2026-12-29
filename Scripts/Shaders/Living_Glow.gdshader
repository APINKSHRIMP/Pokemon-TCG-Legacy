shader_type canvas_item;
render_mode blend_add, unshaded;
// The light a fire throws round itself (Living_Map.gd): it breathes and shivers, and counts for more after dark.
// INSTANCE_CUSTOM: x = its own chance, y = how strong, z = how much of it is left by day.

#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform bool still = false;   // the option for less movement
varying flat float light;

void vertex() {
	float now = still ? 0.0 : TIME;
	float ph = INSTANCE_CUSTOM.x * TAU;
	float shiver = 0.86 + 0.07 * sin(now * 7.3 + ph) + 0.05 * sin(now * 12.1 + ph * 3.0) + 0.08 * sin(now * 2.1 + ph);
	light = INSTANCE_CUSTOM.y * shiver * mix(INSTANCE_CUSTOM.z, 1.0, clamp(tod_curve.w, 0.0, 1.0));
	VERTEX *= 0.97 + 0.04 * sin(now * 5.1 + ph);
}

void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	COLOR = vec4(COLOR.rgb * light * d * d * (3.0 - 2.0 * d), 1.0);
}

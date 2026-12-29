shader_type canvas_item;
render_mode unshaded;
// The glowing mushrooms (Forest_Magic.gd): the time-of-day colours, and after dark the lit picture over them.
#include "res://Scripts/Shaders/Time_Of_Day_Grade.gdshaderinc"

uniform sampler2D lit : filter_nearest, repeat_disable;
uniform float strength = 0.0;

varying vec4 shown;

void vertex() {
	shown = COLOR;
}

void fragment() {
	vec4 light = texture(lit, UV);
	COLOR.rgb = mix(tod_grade(COLOR.rgb), light.rgb * shown.rgb, light.a * strength);
}

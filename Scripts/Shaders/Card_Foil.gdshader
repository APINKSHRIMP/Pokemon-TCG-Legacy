shader_type canvas_item;

#include "res://Scripts/Shaders/Card_Foil.gdshaderinc"

uniform vec4 border = vec4(0.0);

void fragment() {
	COLOR.rgb = card_foil(COLOR.rgb, UV, border, TIME);
}

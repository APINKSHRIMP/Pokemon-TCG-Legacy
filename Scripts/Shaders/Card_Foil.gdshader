shader_type canvas_item;

#include "res://Scripts/Shaders/Card_Foil.gdshaderinc"

void fragment() {
	COLOR.rgb = card_foil(COLOR.rgb, UV, TIME);
}

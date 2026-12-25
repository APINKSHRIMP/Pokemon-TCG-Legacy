shader_type canvas_item;
// The reflection in the hotel's fourth room: everything behind the glass, without its colour.

uniform float grey_amount : hint_range(0.0, 1.0) = 1.0;
uniform float brightness : hint_range(0.0, 2.0) = 0.7;

void fragment() {
	float luma = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(luma) * vec3(0.95, 0.98, 1.06), grey_amount) * brightness;
}

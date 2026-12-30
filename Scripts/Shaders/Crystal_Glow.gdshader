shader_type canvas_item;
render_mode blend_add, unshaded;
// The dull light of a crystal in its own colour (Crystal_Glow.gd), swelling and fading slowly.
// INSTANCE_CUSTOM: x = where in its breath this one is.

uniform float strength = 1.0;
uniform float breath = 0.22;      // 0 = still
uniform float breath_speed = 1.1;

varying flat float swell;

void vertex() {
	swell = 1.0 - breath + breath * sin(TIME * breath_speed + INSTANCE_CUSTOM.x * TAU);
}

void fragment() {
	float near = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	COLOR = vec4(COLOR.rgb * near * near * swell * strength, 1.0);
}

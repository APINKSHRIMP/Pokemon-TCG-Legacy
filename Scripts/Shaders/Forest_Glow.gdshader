shader_type canvas_item;
render_mode blend_add, unshaded;
// Soft pools of light round the glowing mushrooms (Forest_Magic.gd): off by day, on from dusk.

uniform float strength = 0.0;
uniform float breath = 0.14;      // how much a pool swells and fades (0 = still)
uniform float breath_speed = 0.7;

varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float swell = 1.0 - breath + breath * sin(TIME * breath_speed + spot.x * 0.017 + spot.y * 0.023);
	COLOR.rgb *= COLOR.a * swell * strength;
	COLOR.a = 1.0;
}

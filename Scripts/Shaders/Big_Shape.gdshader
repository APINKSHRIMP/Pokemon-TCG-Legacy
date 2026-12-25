shader_type canvas_item;
render_mode unshaded;
// Something huge swimming over a glass tunnel: dark behind the two windows, only a shadow on the floor between them.

uniform vec2 upper;             // top and bottom of the windows, in the map's pixels
uniform vec2 lower;
uniform vec2 sides;             // where the glass begins and ends
uniform float darkness = 0.88;
uniform float on_the_floor = 0.42;
uniform vec4 water : source_color = vec4(0.01, 0.02, 0.06, 1.0);
uniform vec4 shine : source_color = vec4(0.55, 0.8, 1.0, 1.0);

varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float body(sampler2D shape, vec2 uv) {
	uv.y += sin(uv.x * 5.0 + TIME * 1.1) * 0.03 * (1.0 - uv.x);
	return uv.y < 0.0 || uv.y > 1.0 ? 0.0 : texture(shape, uv).a;
}

void fragment() {
	float here = body(TEXTURE, UV);
	float glass = step(upper.x, place.y) * step(place.y, upper.y) + step(lower.x, place.y) * step(place.y, lower.y);
	float floor_part = step(upper.y, place.y) * step(place.y, lower.x);
	float inside = step(sides.x, place.x) * step(place.x, sides.y);
	float back = clamp(here - body(TEXTURE, UV - vec2(0.0, 0.045)), 0.0, 1.0) * glass;
	back *= 0.65 + 0.35 * sin(place.x * 0.05 + TIME * 1.7);
	COLOR = vec4(mix(water.rgb, shine.rgb, back * 0.55), here * inside * (glass * darkness + floor_part * on_the_floor));
}

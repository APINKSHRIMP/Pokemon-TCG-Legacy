shader_type canvas_item;
render_mode blend_mul, unshaded;
// Cooler, darker ground under the trees and darker crowns deep in the forest (Forest_Magic.gd).
// The picture says how much: red on the ground near trees, green on the crowns away from the paths.
uniform bool crowns = false;
uniform float amount = 0.3;
uniform vec3 tint = vec3(0.45, 0.68, 0.80);

void fragment() {
	vec4 map = texture(TEXTURE, UV);
	COLOR = vec4(mix(vec3(1.0), tint, (crowns ? map.g : map.r) * amount), 1.0);
}

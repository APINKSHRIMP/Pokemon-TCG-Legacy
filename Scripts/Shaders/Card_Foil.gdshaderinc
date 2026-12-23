// The rainbow foil on holo cards: a band of colour and star glints sweeping across the frame and across the
// holo part of the picture. Used by Card_Foil.gdshader and Trade_Screen.gd; CardFoil.dress() sets the uniforms.

uniform vec4 border = vec4(0.0);       // frame depth left, top, right, bottom on a 600 x 825 card; all zero = no foil
uniform sampler2D foil_mask : filter_linear, repeat_disable;   // white = foil, black = plain ink
uniform vec4 foil_window = vec4(0.0);  // the picture on the card, uv left, top, right, bottom
uniform vec4 foil_cell = vec4(0.0);    // the card's own cell in the mask sheet, uv x, y, width, height

const vec2 FOIL_CARD = vec2(600.0, 825.0);
const float FOIL_SPEED = 0.30;       // card widths a second
const float FOIL_GAP = 1.50;         // card widths from one band to the next
const float FOIL_BAND = 0.30;        // half-width of a band
const float FOIL_STRENGTH = 0.80;
const float FOIL_ART_REST = 0.20;    // how much of the rainbow stays on the picture between bands
const float FOIL_ART_SWEEP = 0.62;
const float FOIL_GLINT_CELL = 17.0;  // one possible star per cell, card px
const float FOIL_GLINT_SIZE = 8.0;

float foil_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float foil_glints(vec2 p, float time) {
	vec2 cell = floor(p / FOIL_GLINT_CELL);
	float pick = foil_hash(cell);
	vec2 jitter = vec2(foil_hash(cell + 17.0), foil_hash(cell + 43.0)) - 0.5;
	vec2 d = abs(p - (cell + 0.5 + jitter * 0.4) * FOIL_GLINT_CELL);
	float size = FOIL_GLINT_SIZE * (0.35 + 0.65 * foil_hash(cell + 71.0));
	float star = clamp(1.0 - (sqrt(d.x) + sqrt(d.y)) / sqrt(size), 0.0, 1.0);
	float twinkle = 0.55 + 0.45 * sin(time * 4.25 + pick * 40.0);
	return step(0.35, pick) * smoothstep(0.0, 0.45, star) * twinkle;
}

float foil_on_picture(vec2 uv) {
	vec2 at = (uv - foil_window.xy) / max(foil_window.zw - foil_window.xy, vec2(0.0001));
	vec2 half_texel = 0.5 / vec2(textureSize(foil_mask, 0));
	float mask = textureLod(foil_mask, foil_cell.xy + clamp(at * foil_cell.zw, half_texel, foil_cell.zw - half_texel), 0.0).r;
	vec2 inside = step(vec2(0.0), at) * step(at, vec2(1.0));
	return mask * inside.x * inside.y * step(0.0001, foil_cell.z);
}

vec3 card_foil(vec3 rgb, vec2 uv, float time) {
	vec2 p = uv * FOIL_CARD;
	vec2 inside = min(p - border.xy, FOIL_CARD - border.zw - p);
	float frame = 1.0 - smoothstep(-1.5, 1.5, min(inside.x, inside.y));
	frame *= step(0.5, border.x);
	float picture = foil_on_picture(uv);
	float from_band = mod(uv.x + 0.48 * uv.y - FOIL_SPEED * time, FOIL_GAP) - 0.5 * FOIL_GAP;
	float band = 1.0 - smoothstep(0.0, FOIL_BAND, abs(from_band));

	vec3 wheel = vec3(0.0, 2.09, 4.19) + 9.0 * uv.y - 5.0 * uv.x - 0.85 * time;
	rgb = mix(rgb, 0.55 + 0.45 * cos(wheel), frame * band * FOIL_STRENGTH);

	// On the picture the colours bend with its light and shade, and light it up instead of covering it.
	float light = dot(rgb, vec3(0.299, 0.587, 0.114));
	vec3 rainbow = 0.5 + 0.5 * cos(wheel + 3.5 * light);
	vec3 lit = 1.0 - (1.0 - rgb) * (1.0 - rainbow * mix(0.55, 0.8, light));
	rgb = mix(rgb, lit, picture * (FOIL_ART_REST + FOIL_ART_SWEEP * band));

	return rgb + max(frame, picture) * band * foil_glints(p, time);
}

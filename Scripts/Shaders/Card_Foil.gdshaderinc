// Rainbow sheen for holo card borders: a band of colour and star glints sweeping across the frame.
// Used by Card_Foil.gdshader and Trade_Screen.gd. `border` = frame depth left, top, right, bottom
// on a 600 x 825 card; all zero = no foil.

const vec2 FOIL_CARD = vec2(600.0, 825.0);
const float FOIL_SWEEPS_PER_SECOND = 0.17;
const float FOIL_BAND = 0.30;        // half-width of the sweeping band, in card widths
const float FOIL_STRENGTH = 0.80;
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
	float twinkle = 0.55 + 0.45 * sin(time * 5.0 + pick * 40.0);
	return step(0.35, pick) * smoothstep(0.0, 0.45, star) * twinkle;
}

vec3 card_foil(vec3 rgb, vec2 uv, vec4 border, float time) {
	vec2 p = uv * FOIL_CARD;
	vec2 inside = min(p - border.xy, FOIL_CARD - border.zw - p);
	float frame = 1.0 - smoothstep(-1.5, 1.5, min(inside.x, inside.y));
	frame *= step(0.5, border.x);
	float phase = mix(-FOIL_BAND, 1.48 + FOIL_BAND, fract(FOIL_SWEEPS_PER_SECOND * time));
	float band = 1.0 - smoothstep(0.0, FOIL_BAND, abs(uv.x + 0.48 * uv.y - phase));
	vec3 hue = 0.55 + 0.45 * cos(vec3(0.0, 2.09, 4.19) + 9.0 * uv.y - 5.0 * uv.x - time);
	rgb = mix(rgb, hue, frame * band * FOIL_STRENGTH);
	return rgb + frame * band * foil_glints(p, time);
}

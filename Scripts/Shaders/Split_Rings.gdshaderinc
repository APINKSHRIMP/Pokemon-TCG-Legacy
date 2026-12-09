// ============================================================
// SPLIT RINGS (2026-12-09, user) — the background pattern that replaced the chevrons
// ============================================================
// Shared by UI_Field.gdshader and UI_Chrome_Bar.gdshader. Taken literally from the
// Legacy UI Lab mockup's "Split rings" background:
//
//   * a ring (outer radius = dia/2, hole radius = 0.2 * dia) cut across the middle
//     by a straight gap 0.1 * dia tall - two halves with a hole in the centre
//   * laid out on a grid `cell` px apart, every other row shifted half a cell
//   * each ring starts at its own random angle and spins in place, one turn every
//     `spin_period` seconds, while the whole grid drifts at `speed` px/s
//
// The spin direction follows the drift, so the rings ROLL along: drifting left
// (speed < 0, the field) they turn anticlockwise; drifting right (the bars) they
// turn clockwise. Speed 0 (reduced motion) stops the drift AND the spin.
//
// The ring is found by which grid cell the pixel is in; rings are much smaller than
// a cell (38 in 150x130 on the field), so a ring never crosses into a neighbour.
// ============================================================

float split_ring_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

// 0..1 ink coverage of the split-ring pattern at pixel p, at time t.
float split_ring_ink(vec2 p, float t, float speed, vec2 cell, float dia, float spin_period) {
	vec2 q = p - vec2(t * speed, 0.0);
	float row = floor(q.y / cell.y);
	float stagger = mod(row, 2.0) * cell.x * 0.5;
	float col = floor((q.x - stagger) / cell.x);
	vec2 centre = vec2((col + 0.5) * cell.x + stagger, (row + 0.5) * cell.y);
	vec2 l = q - centre;

	float moving = step(0.0001, abs(speed));
	float ang = split_ring_hash(vec2(col, row)) * 6.2831853
		+ sign(speed) * moving * t * 6.2831853 / max(spin_period, 0.0001);
	// Into the ring's own frame: rotate the point the other way.
	float cs = cos(ang);
	float sn = sin(ang);
	vec2 r = vec2(cs * l.x + sn * l.y, -sn * l.x + cs * l.y);

	float dist = length(l);
	float outer = dia * 0.5;
	float hole = dia * 0.2;
	float half_gap = dia * 0.05;
	float ink = (1.0 - smoothstep(outer - 0.5, outer + 0.5, dist))
		* smoothstep(hole - 0.5, hole + 0.5, dist)
		* smoothstep(half_gap - 0.5, half_gap + 0.5, abs(r.y));
	return ink;
}

class_name Spin3D
extends Control

# ============================================================
# SPIN 3D - a flat thing (coin, costume) drawn as a thin solid that turns (2026-11-30).
#
# Same trick as MedalCoin3D, generalised: the visible face is the art squashed by
# cos(angle), and behind it sits a stack of rim slices - the art's silhouette in an
# edge colour - offset by sin(angle), so mid-turn you see a real edge with thickness.
# Past 90 degrees the BACK shows (its own art, or the front mirrored for a cut-out
# like a costume).
#
# Edge colour (`edge`):
#   "average" - every rim slice is ONE colour, the average of the art's outer ring
#               (coins: their coloured edge; zz rares with no coloured edge just
#               average whatever is there). Cheap, like the theme box's edges.
#   "darken"  - the rim is the art itself darkened, so each part of a costume gets
#               a matching edge colour.
#   "card"    - one colour, the average of a rectangle's outer border band (a card's
#               yellow/silver frame), on a hairline CARD_THICKNESS edge.
#
# Spins about the vertical axis by default (turning left/right). `axis_x` tumbles it
# end over end instead - the in-match and overworld coin tosses, which always
# squashed vertically.
#
# Use it standalone, or as an OVERLAY on an existing TextureRect (overlay_on / clear),
# which hides the rect's own drawing and leaves its layout, tweens and meta alone -
# so screens built on TextureRects keep working untouched.
# ============================================================

## TWEAKABLES
const COIN_THICKNESS := 0.04       # rim depth as a share of the turning dimension (coins)
const CARD_THICKNESS := 0.012      # cards: card stock is thin - a hairline edge
const COSTUME_THICKNESS := 0.025   # costumes: "a very thin 3d edge"
const SLICES := 12                 # fewest rim slices; more are added edge-on (see _draw)
const MAX_SLICES := 160
const DARKEN := 0.5                # "darken" edge: art brightness on the rim
const EDGE_RING := 0.1             # "average" edge: outer share of the radius sampled
## SPEED RAMP (user, 2026-12-09): a flat thing faked as 3D only looks right face-on, so
## the turn LINGERS on the front/back and WHIPS through edge-on. `angle` stays the true,
## evenly-moving angle (spin_speed and turn_to tweens are unchanged, and a flip still
## lands exactly on its face); what is DRAWN is shown_angle(angle), which runs at
## (1 - SPIN_EASE) x the speed face-on and (1 + SPIN_EASE) x edge-on - 0.85 makes the
## edge pass ~12x faster than the faces. The average speed, and so every spin's period,
## is unchanged. 0 = the old even spin; must stay below 1.
const SPIN_EASE := 0.85

var front: Texture2D:
	set(v):
		front = v
		_rim_tex = null
		queue_redraw()
## null = the front mirrored (a cut-out seen from behind).
var back: Texture2D:
	set(v):
		back = v
		queue_redraw()
var edge := "average"
var thickness := COIN_THICKNESS
var axis_x := false
var spin_speed := 0.0              # rad/s; 0 = only moves when `angle` is set/tweened
var angle := 0.0:
	set(v):
		angle = v
		queue_redraw()

## A UIKit drop shadow, re-drawn here so it TURNS with the silhouette (the host's own flat
## "drop_shadow" child is hidden while the overlay is up - a still, round shadow behind a
## coin seen edge-on gives the game away). Shares of the host's size, as UIKit places it.
var shadow_alpha := 0.0
var shadow_scale := Vector2.ONE       # shadow size / host size
var shadow_shift := Vector2.ZERO      # shadow centre - host centre, as a share of host size

var _rim_tex: Texture2D
var _rim_col := Color(0.5, 0.5, 0.5)

static var _edge_cache: Dictionary = {}     # texture path/rid -> [rim texture, colour]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if spin_speed != 0.0 and is_visible_in_tree():
		angle = fmod(angle + spin_speed * delta, TAU * 64.0)


## Lays a Spin3D over `host` (filling it) and hides the host's own art. The host keeps
## its size, position, tweens and meta. Returns the overlay; clear(host) undoes it.
static func overlay_on(host: Control, front_tex: Texture2D, back_tex: Texture2D = null,
		edge_mode: String = "average", tumble: bool = false) -> Spin3D:
	clear(host)
	var s := Spin3D.new()
	s.name = "Spin3D"
	s.front = front_tex
	s.back = back_tex
	s.edge = edge_mode
	s.thickness = {"average": COIN_THICKNESS, "card": CARD_THICKNESS}.get(edge_mode, COSTUME_THICKNESS)
	s.axis_x = tumble
	host.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh := host.get_node_or_null("drop_shadow") as Control
	if sh != null and sh.visible and host.size.x > 0.0 and host.size.y > 0.0:
		s.shadow_alpha = sh.modulate.a
		s.shadow_scale = sh.size / host.size
		s.shadow_shift = (sh.position + sh.size * 0.5 - host.size * 0.5) / host.size
		sh.visible = false
		host.set_meta("spin3d_hid_shadow", true)
	host.set_meta("spin3d_self_modulate", host.self_modulate)
	var sm := host.self_modulate
	sm.a = 0.0
	host.self_modulate = sm
	return s


## Removes a Spin3D overlay from `host` and shows its own art again.
static func clear(host: Control) -> void:
	if host == null or not is_instance_valid(host):
		return
	var old := host.get_node_or_null("Spin3D")
	if old != null:
		host.remove_child(old)
		old.queue_free()
	if host.has_meta("spin3d_hid_shadow"):
		var sh := host.get_node_or_null("drop_shadow") as Control
		if sh != null:
			sh.visible = true
		host.remove_meta("spin3d_hid_shadow")
	if host.has_meta("spin3d_self_modulate"):
		host.self_modulate = host.get_meta("spin3d_self_modulate")
		host.remove_meta("spin3d_self_modulate")


## The overlay on `host`, or null.
static func on(host: Control) -> Spin3D:
	if host == null or not is_instance_valid(host):
		return null
	return host.get_node_or_null("Spin3D") as Spin3D


## Tween `angle` so the coin turns `half_turns` half-turns and comes to rest on
## heads (front, `land_front`) or tails. Even half-turns from 0 rest on the front.
func turn_to(tween: Tween, half_turns: int, land_front: bool, duration: float) -> Tweener:
	var start := snappedf(angle / PI, 1.0) * PI
	var n := half_turns
	var lands_front_now := (int(round(start / PI)) + n) % 2 == 0
	if lands_front_now != land_front:
		n += 1
	return tween.tween_property(self, "angle", start + n * PI, duration)


# ------------------------------------------------------------ drawing

## The angle actually drawn for a true angle `a` - see SPIN_EASE. Monotonic, and equal
## to `a` at every quarter turn, so faces and edges land where they always did; in
## between, the slope is 1 - SPIN_EASE * cos(2a): slow face-on, fast edge-on.
## Also used by MedalCoin3D.
static func shown_angle(a: float) -> float:
	return a - SPIN_EASE * 0.5 * sin(2.0 * a)


func _draw() -> void:
	if front == null:
		return
	_ensure_rim()
	var shown := shown_angle(angle)
	var c := cos(shown)
	var s := sin(shown)
	var shade := 0.55 + 0.45 * pow(absf(c), 0.6)
	# The art fitted (aspect kept) into this control.
	var ts := front.get_size()
	var fit := minf(size.x / ts.x, size.y / ts.y) if ts.x > 0 and ts.y > 0 else 1.0
	var full := ts * fit
	var centre := size * 0.5
	var span := full.y if axis_x else full.x                 # the dimension that foreshortens
	var thick := span * thickness
	var vis := thick * 0.5 * s * (1.0 if c >= 0.0 else -1.0)  # how far the face sits off the rim's middle
	var face := Vector2(full.x, maxf(full.y * absf(c), 1.0)) if axis_x else Vector2(maxf(full.x * absf(c), 1.0), full.y)
	# A cut-out seen from behind shows the front MIRRORED - and so must its rim,
	# or the rim's silhouette sits back-to-front behind the face (ghost arms).
	var mirror := c < 0.0 and back == null
	if shadow_alpha > 0.0:
		# The turning silhouette in black, grown and dropped as the host's flat shadow was.
		var sh_size := face * shadow_scale
		var sh_rect := Rect2(centre + shadow_shift * size - sh_size * 0.5, sh_size)
		_draw_art(front, sh_rect, Color(0, 0, 0, shadow_alpha), mirror)
	# SOLID EDGE (user, 2026-11-30: "you can kinda look through it like glass"): the slices
	# must OVERLAP. Edge-on the face is only a pixel or two wide, so a fixed 12 slices
	# spread over a big coin's rim leave background stripes between them. Enough slices
	# that neighbours sit at most half a face-width (and never more than a pixel) apart.
	var face_w := face.y if axis_x else face.x
	var step := clampf(face_w * 0.5, 0.35, 1.0)
	var slices := clampi(int(ceil(absf(vis) * 2.0 / step)) + 1, SLICES, MAX_SLICES)
	for i in range(slices):
		var f := float(i) / float(slices - 1)
		var d := lerpf(-vis, vis, f)
		var off := Vector2(0, d) if axis_x else Vector2(d, 0)
		var k := lerpf(0.62, 1.0, f) * shade
		var mod := (Color.WHITE if edge == "darken" else _rim_col) * Color(k, k, k, 1.0)
		mod.a = 1.0
		_draw_art(_rim_tex, Rect2(centre - face * 0.5 + off, face), mod, mirror)
	var face_off := Vector2(0, vis) if axis_x else Vector2(vis, 0)
	var rect := Rect2(centre - face * 0.5 + face_off, face)
	var tint := Color(shade, shade, shade, 1.0)
	if c >= 0.0:
		draw_texture_rect(front, rect, false, tint)
	elif back != null:
		draw_texture_rect(back, rect, false, tint)
	else:
		_draw_art(front, rect, tint, true)


## Draws `tex` into `rect`, optionally mirrored across the turning axis.
func _draw_art(tex: Texture2D, rect: Rect2, mod: Color, mirrored: bool) -> void:
	if not mirrored:
		draw_texture_rect(tex, rect, false, mod)
		return
	var flip := Vector2(1, -1) if axis_x else Vector2(-1, 1)
	draw_set_transform(rect.get_center(), 0.0, flip)
	draw_texture_rect(tex, Rect2(-rect.size * 0.5, rect.size), false, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Builds (once per art, cached) the rim texture: the silhouette in white for "average"
## (tinted by _rim_col when drawn), or the art darkened for "darken".
func _ensure_rim() -> void:
	if _rim_tex != null:
		return
	var key := (front.resource_path if front.resource_path != "" else str(front.get_rid())) + "|" + edge
	if _edge_cache.has(key):
		_rim_tex = _edge_cache[key][0]
		_rim_col = _edge_cache[key][1]
		return
	var img := front.get_image()
	if img == null:
		_rim_tex = front
		return
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	if edge == "average" or edge == "card":
		_rim_col = _outer_ring_average(img) if edge == "average" else _border_average(img)
		for y in range(h):
			for x in range(w):
				var a := img.get_pixel(x, y).a
				img.set_pixel(x, y, Color(1, 1, 1, a))
	else:
		for y in range(h):
			for x in range(w):
				var p := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(p.r * DARKEN, p.g * DARKEN, p.b * DARKEN, p.a))
	_rim_tex = ImageTexture.create_from_image(img)
	_edge_cache[key] = [_rim_tex, _rim_col]


## Average colour of a rectangle's outer border band (a card's frame), 4% of the
## shorter side deep, from its opaque bounding box.
static func _border_average(img: Image) -> Color:
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Color(0.5, 0.5, 0.5)
	var band := maxi(1, int(minf(used.size.x, used.size.y) * 0.04))
	var sum := Color(0, 0, 0, 0)
	var n := 0.0
	var step := maxi(1, int(minf(used.size.x, used.size.y) / 120.0))
	for y in range(used.position.y, used.end.y, step):
		for x in range(used.position.x, used.end.x, step):
			var inner: bool = x >= used.position.x + band and x < used.end.x - band 					and y >= used.position.y + band and y < used.end.y - band
			if inner:
				continue
			var p := img.get_pixel(x, y)
			if p.a < 0.5:
				continue
			sum += p
			n += 1.0
	if n == 0.0:
		return Color(0.5, 0.5, 0.5)
	return Color(sum.r / n, sum.g / n, sum.b / n, 1.0)


## Leaves a turning overlay resting face up and drifting round at `speed` - where a
## skipped flip jumps to. Snaps to the nearest front-facing whole turn.
func settle_spinning(speed: float) -> void:
	angle = round(angle / TAU) * TAU
	spin_speed = speed


## Average colour of the outer EDGE_RING of an (assumed round) coin, found from its
## opaque bounding box so padding doesn't matter.
static func _outer_ring_average(img: Image) -> Color:
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Color(0.5, 0.5, 0.5)
	var centre := Vector2(used.position) + Vector2(used.size) * 0.5
	var r := minf(used.size.x, used.size.y) * 0.5
	var inner := r * (1.0 - EDGE_RING)
	var sum := Color(0, 0, 0, 0)
	var n := 0.0
	var step := maxi(1, int(r / 40.0))
	for y in range(used.position.y, used.end.y, step):
		for x in range(used.position.x, used.end.x, step):
			var p := img.get_pixel(x, y)
			if p.a < 0.5:
				continue
			var d := Vector2(x, y).distance_to(centre)
			if d >= inner and d <= r:
				sum += p
				n += 1.0
	if n == 0.0:
		return Color(0.5, 0.5, 0.5)
	return Color(sum.r / n, sum.g / n, sum.b / n, 1.0)

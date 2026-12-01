class_name CardShadow
extends ColorRect

# ============================================================
# CARD SHADOW - the soft shadow every match card casts on the board (2026-11-30)
# ============================================================
# A child of the card, drawn BEHIND it (show_behind_parent), as a blurred
# rounded rectangle from a tiny shader. One number drives it:
#
#   lift = 0   resting on the board: a small, tight shadow a few px down-right
#   lift = 1   picked up / in flight: further out, a touch bigger, blurrier, lighter
#   lift > 1   held higher still (a dragged card far from where it was picked up)
#
# The light is fixed (top-left), so the shadow's OFFSET is worked out in screen
# space and turned back into the card's own space: a card that tilts (the drag
# swing, a Card_FX teeter) turns its shadow with it, but the shadow does not
# swing round to the wrong side.
#
# Being a child, it inherits the card's modulate - a card faded, hidden or dimmed
# takes its shadow with it.
#
# Use:  CardShadow.attach(node)            add (or re-fit) the shadow on a card node
#       CardShadow.on(node)                the shadow, or null
#       CardShadow.flight_curve(t, start)  the shared "lift and set down" arc for flights
# ============================================================

const NODE_NAME := "card_shadow"

# ── TWEAKABLE ────────────────────────────────────────────────────────────────
## Card width the pixel figures below are written for; other sizes scale with it
## (clamped to SIZE_SCALE_MIN..MAX), so a prize card's shadow is smaller than the Active's.
const REF_WIDTH := 120.0
const SIZE_SCALE_MIN := 0.55
const SIZE_SCALE_MAX := 1.8

## Resting shadow: px right/down, blur radius (px), darkness.
## (2026-11-30 v2: darker, 0.45 -> 0.55. Offset was tried at (5.4, 6.4) and dialled back to (3, 4).)
const BASE_OFFSET := Vector2(3.0, 4.0)
const BASE_BLUR := 1.5
const BASE_ALPHA := 0.55

## Added per 1.0 of lift: extra px right/down, extra blur, how much bigger (fraction of width).
const LIFT_OFFSET := Vector2(7.0, 10.0)
const LIFT_BLUR := 6.0
const LIFT_GROW := 0.035
## Darkness at lift 1 (it keeps lightening past 1, down to MIN_ALPHA).
const LIFTED_ALPHA := 0.38
const MIN_ALPHA := 0.24

## Corner rounding of the shadow, as a fraction of the card's width.
const CORNER_FRAC := 0.05

## Flights (animate_card_a_to_b, prize deal): how far the CARD rises mid-flight (px,
## scaled by card size), and what fraction of the flight the rise and the set-down take.
const FLIGHT_RISE_PX := 10.0
const FLIGHT_RISE_PORTION := 0.25
const FLIGHT_SETTLE_PORTION := 0.35
## A played card that lingers large before it flies is already "held up" at this lift.
const HOLD_LIFT := 1.0
## How much bigger a card grows at the top of a flight (0.06 = 6%), as if nearer the camera.
const FLIGHT_GROW := 0.06

# ── State ────────────────────────────────────────────────────────────────────
## See the header. Setting it re-fits the shadow at once.
var lift: float = 0.0:
	set(v):
		lift = maxf(v, 0.0)
		_relayout()
## Multiplies the darkness (1 = normal, 0 = gone). For a card sinking behind another.
var fade: float = 1.0:
	set(v):
		fade = clampf(v, 0.0, 1.0)
		_relayout()
## Extra size of the casting shape beyond the host's art (the deck's fanned stack).
var extend: Vector2 = Vector2.ZERO:
	set(v):
		extend = v
		_relayout()
## Px trimmed off every side of the host's rect (a panel inflated for its own glow).
var inset: float = 0.0:
	set(v):
		inset = v
		_relayout()
## Corner radius in px; < 0 = the card default (CORNER_FRAC of the width).
var corner_px: float = -1.0:
	set(v):
		corner_px = v
		_relayout()
## Squash of the casting shape (1, 1 = none) - a tumbling coin seen edge-on is a thin bar.
var squash: Vector2 = Vector2.ONE:
	set(v):
		squash = v
		_relayout()
## A round caster (the coin): the corners are half the shorter side.
var round_shape: bool = false:
	set(v):
		round_shape = v
		_relayout()

static var _shader: Shader = null
## Materials shared by every shadow with the same (rounded) numbers - a board of
## resting cards of one size uses one material.
static var _mats: Dictionary = {}
const _MAT_CACHE_MAX := 400

const _SHADER_CODE := """
shader_type canvas_item;
uniform vec2 rect_size;
uniform vec2 box_size;
uniform float corner;
uniform float blur;
uniform float alpha;
void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;
	vec2 q = abs(p) - box_size * 0.5 + vec2(corner);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float b = max(blur, 0.5);
	float a = 1.0 - smoothstep(-b, b, d);
	COLOR = vec4(0.0, 0.0, 0.0, a * alpha * COLOR.a);
}
"""


# ── API ──────────────────────────────────────────────────────────────────────

## Adds the shadow to `host` (or re-fits the one already there) and returns it.
static func attach(host: Control) -> CardShadow:
	if host == null or not is_instance_valid(host):
		return null
	var s := host.get_node_or_null(NODE_NAME) as CardShadow
	if s == null:
		s = CardShadow.new()
		s.name = NODE_NAME
		host.add_child(s)
		host.move_child(s, 0)
	s._relayout()
	return s


static func on(host: Node) -> CardShadow:
	if host == null or not is_instance_valid(host):
		return null
	return host.get_node_or_null(NODE_NAME) as CardShadow


static func remove(host: Node) -> void:
	var s := on(host)
	if s != null:
		host.remove_child(s)
		s.queue_free()


## The shared flight arc at progress `t` (0..1): x = how far the CARD is raised
## (0..1, times FLIGHT_RISE_PX), y = the shadow's lift. The card rises over the
## first FLIGHT_RISE_PORTION, rides high, and sets down over the last
## FLIGHT_SETTLE_PORTION; the shadow starts from `start_lift` (a held or dragged
## card is already up) and is back to resting (0) exactly as the card lands.
static func flight_curve(t: float, start_lift: float = 0.0) -> Vector2:
	var rise: float = smoothstep(0.0, FLIGHT_RISE_PORTION, t)
	var settle: float = 1.0 - smoothstep(1.0 - FLIGHT_SETTLE_PORTION, 1.0, t)
	var peak: float = maxf(1.0, start_lift)
	var card_up: float = minf(rise, settle)
	var shadow: float = minf(lerpf(start_lift, peak, rise), settle * peak)
	return Vector2(card_up, shadow)


## Pixels a card of width `w` rises at the top of a flight.
static func flight_rise_px(w: float) -> float:
	return FLIGHT_RISE_PX * clampf(w / REF_WIDTH, SIZE_SCALE_MIN, SIZE_SCALE_MAX)


# ── Internals ────────────────────────────────────────────────────────────────

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	color = Color.WHITE
	focus_mode = Control.FOCUS_NONE


func _enter_tree() -> void:
	var p := get_parent() as Control
	if p != null and not p.resized.is_connected(_relayout):
		p.resized.connect(_relayout)
	_relayout()


func _exit_tree() -> void:
	var p := get_parent() as Control
	if p != null and p.resized.is_connected(_relayout):
		p.resized.disconnect(_relayout)


## The rect the host's art actually covers, in the host's own space (a card node
## can be taller than its art - see UIKit.drawn_texture_rect).
static func _art_rect(host: Control) -> Rect2:
	var r := Rect2(Vector2.ZERO, host.size)
	var tr := host as TextureRect
	if tr != null and tr.texture != null and tr.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT,
			TextureRect.STRETCH_KEEP_ASPECT_CENTERED, TextureRect.STRETCH_KEEP_ASPECT_COVERED]:
		var ts: Vector2 = tr.texture.get_size()
		if ts.x > 0.0 and ts.y > 0.0 and host.size.x > 0.0 and host.size.y > 0.0:
			var s: float = minf(host.size.x / ts.x, host.size.y / ts.y)
			var drawn: Vector2 = ts * s
			var pos := Vector2.ZERO
			if tr.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT:
				pos = (host.size - drawn) * 0.5
			r = Rect2(pos, drawn)
	return r


func _relayout() -> void:
	if not is_inside_tree():
		return
	var host := get_parent() as Control
	if host == null:
		return
	var art := _art_rect(host).grow(-inset)
	art.size += extend
	if art.size.x <= 1.0 or art.size.y <= 1.0:
		visible = false
		return
	visible = true
	var w: float = art.size.x
	var k: float = clampf(w / REF_WIDTH, SIZE_SCALE_MIN, SIZE_SCALE_MAX)
	var off_screen: Vector2 = (BASE_OFFSET + LIFT_OFFSET * lift) * k
	var blur: float = (BASE_BLUR + LIFT_BLUR * lift) * k
	var grow: float = w * LIFT_GROW * lift
	var a: float
	if lift <= 1.0:
		a = lerpf(BASE_ALPHA, LIFTED_ALPHA, lift)
	else:
		a = maxf(MIN_ALPHA, LIFTED_ALPHA - (LIFTED_ALPHA - MIN_ALPHA) * (lift - 1.0))
	a *= fade

	# Screen-space offset -> the host's space, so the light stays top-left whatever
	# the card's rotation and scale.
	var xf := host.get_global_transform()
	var sc: Vector2 = xf.get_scale()
	var off_local: Vector2 = off_screen.rotated(-xf.get_rotation()) \
		/ Vector2(maxf(absf(sc.x), 0.001), maxf(absf(sc.y), 0.001))

	var box := Vector2(roundf((art.size.x + grow) * squash.x), roundf((art.size.y + grow * art.size.y / w) * squash.y))
	box = box.max(Vector2(2.0, 2.0))
	var pad: float = ceilf(blur) + 1.0
	var rect_size := box + Vector2(pad, pad) * 2.0
	position = art.get_center() + off_local - rect_size * 0.5
	size = rect_size
	var corner: float = roundf(w * CORNER_FRAC)
	if corner_px >= 0.0:
		corner = corner_px
	if round_shape:
		corner = floorf(minf(box.x, box.y) * 0.5)
	material = _material(rect_size, box, corner, blur, a)


static func _material(rect_size: Vector2, box: Vector2, corner: float, blur: float, a: float) -> ShaderMaterial:
	var qb: float = roundf(blur * 4.0) / 4.0
	var qa: float = roundf(a * 100.0) / 100.0
	# roundi, not int(): qb * 4.0 can land on 2.9999 and truncate into another shape's key.
	var key := "%d|%d|%d|%d|%d|%d|%d" % [roundi(rect_size.x), roundi(rect_size.y), roundi(box.x),
		roundi(box.y), roundi(corner * 4.0), roundi(qb * 4.0), roundi(qa * 100.0)]
	var m: ShaderMaterial = _mats.get(key)
	if m != null:
		return m
	if _shader == null:
		_shader = Shader.new()
		_shader.code = _SHADER_CODE
	if _mats.size() >= _MAT_CACHE_MAX:
		_mats.clear()
	m = ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("rect_size", rect_size)
	m.set_shader_parameter("box_size", box)
	m.set_shader_parameter("corner", corner)
	m.set_shader_parameter("blur", qb)
	m.set_shader_parameter("alpha", qa)
	_mats[key] = m
	return m

extends Control

# ============================================================
# LEAGUE RANK (the opponent's difficulty stars) -- shown on their Yes/No challenge box
# ============================================================
# A row of stars in a small capsule badge straddling the message box's top edge at its
# right-hand end (see TWEAKABLE). 1-5 are gold, with the ones not earned drawn dim so the
# scale can be read. The 6th (orange), 7th (red) and 8th (purple) are secret and a step
# larger: they only appear on the opponents that have them -- the Card Elders (6), the gym
# leaders (7), and Mewtwo alone (8). Rank is how far up the league an opponent has come: it
# tracks difficulty closely but does not dictate it. (2026-11-20: was 1-7 + 8/9/10.)
# A child of the message box, so it goes when the box goes. MapManager builds one per
# challenge (_show_difficulty_stars); the rating is Opponent_Ratings.stars_for().
# ============================================================

# TWEAKABLE
# 2026-12-04: compact and modern. The stars sit in a small capsule of the box's own
# fill (Dark or Light), ringed in the speaker's colour, straddling the box's top edge at
# its right-hand end - a little badge rather than a row of big loose shapes. All five
# normal stars are one size; the secret ones are a touch larger. Thin outlines.
## Outer diameter of each star, 1st to 8th (screen px).
const STAR_SIZES := [22.0, 22.0, 22.0, 22.0, 22.0, 25.0, 25.0, 25.0]
## How many stars are the normal (gold) scale; the rest are the secret colours.
const NORMAL_STARS := 5
const GAP := 3.0
## Distance in from the box's right edge.
const INSET_RIGHT := 28.0
## The capsule round the stars: padding either side / above and below, and its ring.
const CAPSULE_PAD_X := 11.0
const CAPSULE_PAD_Y := 6.0
const CAPSULE_RING := 2.0
const GOLD := Color(1.0, 0.82, 0.25)
const ORANGE := Color(1.0, 0.55, 0.12)
const RED := Color(0.95, 0.18, 0.18)
const PURPLE := Color(0.7, 0.3, 1.0)
## The empty slot, for callers drawing on a dark ground (the match intro, Info). On the
## box itself the empty slot takes the box's ink instead, so it reads on Light too.
const EMPTY := Color(1.0, 1.0, 1.0, 0.28)
const EMPTY_ALPHA := 0.22
## Kept for other callers; the box's own stars outline in a darker shade of their fill.
const OUTLINE := Color(0.08, 0.06, 0.1, 0.9)
const OUTLINE_WIDTH := 1.2
const OUTLINE_DARKEN := 0.45
const FADE_IN := 0.15
## Inner radius of the star's points as a share of the outer. A touch plumper than a
## classic star, which is what makes them read as soft at this small size.
const INNER_RATIO := 0.5

var stars: int = 0
var _message_box: Control = null


func setup(message_box: Control, star_count: int) -> void:
	_message_box = message_box
	stars = clampi(star_count, 0, STAR_SIZES.size())
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	UIKit.on_screen_resized(_place)
	_place()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE_IN)


## How many stars are drawn: always the normal five, plus the secret ones that were earned.
func _shown() -> int:
	return maxi(NORMAL_STARS, stars)


func _stars_w() -> float:
	var w := 0.0
	for n in _shown():
		w += STAR_SIZES[n] + (GAP if n > 0 else 0.0)
	return w


func _stars_h() -> float:
	var h := 0.0
	for n in _shown():
		h = maxf(h, STAR_SIZES[n])
	return h


func _place() -> void:
	size = Vector2(_stars_w() + CAPSULE_PAD_X * 2.0, _stars_h() + CAPSULE_PAD_Y * 2.0)
	var corner: Vector2 = _message_box.call("panel_top_right")
	# The capsule's middle sits on the box's top edge, like the pills on the left.
	position = Vector2(corner.x - INSET_RIGHT - size.x, corner.y - size.y * 0.5)
	queue_redraw()


func _draw() -> void:
	var ui: Node = Engine.get_main_loop().get_root().get_node_or_null("/root/UITheme")
	var fill: Color = ui.msgbox_col("fill") if ui != null else Color(0.08, 0.06, 0.13, 0.94)
	fill.a = maxf(fill.a, 0.92)
	var ink: Color = ui.msgbox_col("ink") if ui != null else Color.WHITE
	var ring: Color = _message_box.call("speaker_colour") if _message_box.has_method("speaker_colour") else GOLD

	# The capsule: ring, then fill inset by the ring width.
	_draw_capsule(Rect2(Vector2.ZERO, size), ring)
	_draw_capsule(Rect2(Vector2(CAPSULE_RING, CAPSULE_RING),
			size - Vector2(CAPSULE_RING, CAPSULE_RING) * 2.0), fill)

	var empty := ink
	empty.a = EMPTY_ALPHA
	var x := CAPSULE_PAD_X
	var mid_y := size.y * 0.5
	for n in _shown():
		var d: float = STAR_SIZES[n]
		var centre := Vector2(x + d * 0.5, mid_y + d * 0.04)   # a star's mass sits low
		var points := star_points(centre, d * 0.5)
		if n < stars:
			var colour := colour_for(n + 1)
			draw_colored_polygon(points, colour)
			var outline := points.duplicate()
			outline.append(points[0])
			draw_polyline(outline, colour.darkened(OUTLINE_DARKEN), OUTLINE_WIDTH, true)
		else:
			draw_colored_polygon(points, empty)
		x += d + GAP


func _draw_capsule(r: Rect2, colour: Color) -> void:
	var rad := r.size.y * 0.5
	draw_rect(Rect2(r.position + Vector2(rad, 0.0), Vector2(maxf(r.size.x - rad * 2.0, 0.0), r.size.y)), colour)
	draw_circle(r.position + Vector2(rad, rad), rad, colour)
	draw_circle(r.position + Vector2(r.size.x - rad, rad), rad, colour)


## The fill for the Nth star (1-based): gold, then the secret orange / red / purple.
static func colour_for(nth: int) -> Color:
	if nth <= NORMAL_STARS:
		return GOLD
	return [ORANGE, RED, PURPLE][clampi(nth - NORMAL_STARS - 1, 0, 2)]


## A five-pointed star's outline. Static so the placement tool's star picker draws the same shape.
static func star_points(centre: Vector2, outer: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 10:
		var r := outer if k % 2 == 0 else outer * INNER_RATIO
		var a := -PI * 0.5 + k * PI / 5.0
		pts.append(centre + Vector2(cos(a), sin(a)) * r)
	return pts

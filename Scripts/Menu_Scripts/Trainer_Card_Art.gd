class_name TrainerCardArt
extends Control
## 2026-12-09 (user): THE TRAINER CARD IS A CARD AGAIN.
##
## Drawn in code from the shapes of the old Trainer_card_blue.png, laid out as in
## the "Legacy UI Lab" mockup's trainer card: a big rounded blue card with a hard
## drop shadow; the old half-triangle emblem down the left edge (kept exactly as the
## old art had it - dark band, light band, the pale triangle between them); the
## arrow bar the trainer stands on; the pale name plate under the trainer; and the
## stat rows down the right (those are real Controls, built by Info_Script).
##
## Everything here is in CARD coordinates - 1540x800, the card's own top left is
## (0, 0) - so the numbers read straight off the mockup. The card's colours are its
## own, not the UI theme's: it is a printed card, like the old art was.

const CARD_SIZE := Vector2(1540.0, 800.0)
const RADIUS := 96.0
const SHADOW_DROP := 14.0
const SHADOW := Color(0.0, 0.0, 0.0, 0.28)

## The blue card's palette, from the mockup (itself read off the old art).
const C_CARD   := Color("4F94D4")   # the card
const C_DARK   := Color("22609B")   # the emblem's dark upper band
const C_LIGHT  := Color("A9C8E8")   # the emblem's light lower band
const C_ROW    := Color("B3D6F7")   # a stat row
const C_FILL   := Color("EAF5FF")   # a stat row's progress fill
const C_PALE   := Color("DDEBF7")   # the emblem's triangle and the arrow bar
const C_PLATE_A := Color("F0FFFF")  # the name plate, top left...
const C_PLATE_B := Color("CFFAFF")  # ...to bottom right
const C_INK    := Color("0E2A47")   # every word printed on the card

## The old art's shapes, unchanged in proportion.
const EMBLEM_DARK  := [Vector2(0, 124), Vector2(248, 402), Vector2(123, 402), Vector2(0, 264)]
const EMBLEM_LIGHT := [Vector2(0, 549), Vector2(123, 414), Vector2(248, 414), Vector2(0, 686)]
const EMBLEM_TRI   := [Vector2(0, 324), Vector2(86, 408), Vector2(0, 489)]
const ARROW_BAR    := [Vector2(246, 392), Vector2(676, 392), Vector2(690, 408), Vector2(676, 424),
	Vector2(246, 424), Vector2(259, 408)]
## The plate's trapezoid; drawn grown by PLATE_ROUND on every side with round joins,
## which is how the mockup rounds it (a 30px round-joined stroke in its own fill).
const PLATE := [Vector2(183, 657), Vector2(564, 657), Vector2(574, 751), Vector2(173, 751)]
const PLATE_ROUND := 15.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = CARD_SIZE


func _draw() -> void:
	var card := Rect2(Vector2.ZERO, CARD_SIZE)
	_rounded(SHADOW).draw(get_canvas_item(), Rect2(Vector2(0, SHADOW_DROP), CARD_SIZE))
	_rounded(C_CARD).draw(get_canvas_item(), card)
	# The emblem sits flush with the card's left edge, inside the rounded corner's
	# straight run, so it never needs clipping.
	draw_colored_polygon(PackedVector2Array(EMBLEM_DARK), C_DARK)
	draw_colored_polygon(PackedVector2Array(EMBLEM_LIGHT), C_LIGHT)
	draw_colored_polygon(PackedVector2Array(EMBLEM_TRI), C_PALE)
	draw_colored_polygon(PackedVector2Array(ARROW_BAR), C_PALE)
	_draw_plate()


func _draw_plate() -> void:
	var grown := Geometry2D.offset_polygon(PackedVector2Array(PLATE), PLATE_ROUND, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return
	var pts: PackedVector2Array = grown[0]
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
	# A top-left to bottom-right gradient, as the old plate had.
	var span := hi - lo
	var cols := PackedColorArray()
	for p in pts:
		var t := ((p.x - lo.x) / maxf(span.x, 1.0) + (p.y - lo.y) / maxf(span.y, 1.0)) * 0.5
		cols.append(C_PLATE_A.lerp(C_PLATE_B, t))
	draw_polygon(pts, cols)


func _rounded(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(RADIUS))
	sb.corner_detail = 16
	sb.anti_aliasing = true
	return sb

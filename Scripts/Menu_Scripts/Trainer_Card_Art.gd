class_name TrainerCardArt
extends Control
##
## Drawn in code from the shapes of the old Trainer_card_blue.png, laid out as in
## the "Legacy UI Lab" mockup's trainer card: a big rounded card with a hard
## drop shadow; the old half-triangle emblem down the left edge (kept exactly as the
## old art had it - dark band, light band, the pale triangle between them); the
## arrow bar the trainer stands on; the pale name plate under the trainer; and the
## stat rows down the right (those are real Controls, built by Info_Script).
##
## Everything here is in CARD coordinates - 1540x800, the card's own top left is (0,
## 0) - so the numbers read straight off the mockup.

const CARD_SIZE := Vector2(1540.0, 800.0)
const RADIUS := 96.0
const SHADOW_DROP := 14.0
const SHADOW := Color(0.0, 0.0, 0.0, 0.28)

## The card's colours: blue from the mockup (itself read off the old art), silver for the Silver and Gold theme.
const BLUE := {
	"card":  Color("4F94D4"),
	"dark":  Color("22609B"),     # the emblem's dark upper band
	"light": Color("A9C8E8"),     # the emblem's light lower band
	"row":   Color("B3D6F7"),     # a stat row
	"fill":  Color("EAF5FF"),     # a stat row's progress fill
	"pale":  Color("DDEBF7"),     # the emblem's triangle and the arrow bar
	"plate_a": Color("F0FFFF"),   # the name plate, top left...
	"plate_b": Color("CFFAFF"),   # ...to bottom right
	"ink":   Color("0E2A47"),     # every word printed on the card
}
const SILVER := {
	"card":  Color("A9B4C2"),
	"dark":  Color("5C6878"),
	"light": Color("E2BC52"),
	"row":   Color("D3DAE3"),
	"fill":  Color("F6E09A"),
	"pale":  Color("F4F6F9"),
	"plate_a": Color("FFFBEA"),
	"plate_b": Color("F3D98A"),
	"ink":   Color("1E2733"),
}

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


static func colour(part: String) -> Color:
	var silver: bool = UITheme.theme_look_of(UITheme.current) == UITheme.SILVER_GOLD
	return (SILVER if silver else BLUE)[part]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = CARD_SIZE


func _draw() -> void:
	var card := Rect2(Vector2.ZERO, CARD_SIZE)
	_rounded(SHADOW).draw(get_canvas_item(), Rect2(Vector2(0, SHADOW_DROP), CARD_SIZE))
	_rounded(colour("card")).draw(get_canvas_item(), card)
	# The emblem sits flush with the card's left edge, inside the rounded corner's
	# straight run, so it never needs clipping.
	draw_colored_polygon(PackedVector2Array(EMBLEM_DARK), colour("dark"))
	draw_colored_polygon(PackedVector2Array(EMBLEM_LIGHT), colour("light"))
	draw_colored_polygon(PackedVector2Array(EMBLEM_TRI), colour("pale"))
	draw_colored_polygon(PackedVector2Array(ARROW_BAR), colour("pale"))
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
		cols.append(colour("plate_a").lerp(colour("plate_b"), t))
	draw_polygon(pts, cols)


func _rounded(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(RADIUS))
	sb.corner_detail = 16
	sb.anti_aliasing = true
	return sb

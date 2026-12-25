class_name PhoneIcon
extends Button

## An app's icon on the home screen, drawn in code: a rounded tile in the app's colour with a white picture on it.

const COLOURS := {
	"map":      Color("3E9B5F"),
	"guide":    Color("D8504A"),
	"calls":    Color("2FAE66"),
	"messages": Color("3A8DDE"),
	"music":    Color("D65A9A"),
	"camera":   Color("6B7280"),
	"games":    Color("8A5BD6"),
	"uplink":   Color("1FA3A8"),
	"dolls":    Color("D9668F"),
	"scan":     Color("2B6F8F"),
	"swap":     Color("2F9E6E"),
}
const INK := Color(1, 1, 1, 0.96)
const RADIUS := 15
const BADGE := Color("E5484D")

var app_id: String = ""
var badge: int = 0


func _init() -> void:
	set_meta("ring_radius_frac", RADIUS / 68.0)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _draw() -> void:
	var base: Color = COLOURS.get(app_id, Color.GRAY)
	if is_hovered():
		base = base.lightened(0.15)
	var tile := StyleBoxFlat.new()
	tile.bg_color = base
	tile.border_color = base.lightened(0.25)
	tile.set_border_width_all(2)
	tile.set_corner_radius_all(RADIUS)
	tile.shadow_color = Color(0, 0, 0, 0.35)
	tile.shadow_size = 4
	tile.shadow_offset = Vector2(0, 2)
	draw_style_box(tile, Rect2(Vector2.ZERO, size))
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * size.x / 68.0)
	_picture(base)
	draw_set_transform(Vector2.ZERO)
	if badge > 0:
		var at := Vector2(size.x - 6.0, 6.0)
		draw_circle(at, 11.0, BADGE, true, -1.0, true)
		var font := UITheme.font("name")
		var text := str(mini(badge, 99))
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, at + Vector2(-w * 0.5, 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


## Drawn about the middle of a 68 px tile.
func _picture(base: Color) -> void:
	match app_id:
		"map":
			draw_colored_polygon(PackedVector2Array([Vector2(-11, -5), Vector2(11, -5), Vector2(0, 19)]), INK)
			draw_circle(Vector2(0, -7), 13.0, INK, true, -1.0, true)
			draw_circle(Vector2(0, -7), 5.0, base, true, -1.0, true)
		"guide":
			draw_circle(Vector2.ZERO, 19.0, INK, true, -1.0, true)
			draw_rect(Rect2(-19, -2.5, 38, 5), base)
			draw_circle(Vector2.ZERO, 8.0, base, true, -1.0, true)
			draw_circle(Vector2.ZERO, 4.5, INK, true, -1.0, true)
		"calls":
			draw_arc(Vector2(5, -5), 18.0, deg_to_rad(85), deg_to_rad(185), 24, INK, 8.0, true)
			draw_line(Vector2(2, 14), Vector2(12, 8), INK, 11.0, true)
			draw_line(Vector2(-14, -2), Vector2(-8, -12), INK, 11.0, true)
		"messages":
			var bubble := StyleBoxFlat.new()
			bubble.bg_color = INK
			bubble.set_corner_radius_all(9)
			draw_style_box(bubble, Rect2(-20, -16, 40, 27))
			draw_colored_polygon(PackedVector2Array([Vector2(-12, 8), Vector2(0, 8), Vector2(-13, 20)]), INK)
			for x in [-9.0, 0.0, 9.0]:
				draw_circle(Vector2(x, -2.5), 2.8, base, true, -1.0, true)
		"music":
			draw_circle(Vector2(-9, 12), 6.5, INK, true, -1.0, true)
			draw_circle(Vector2(11, 8), 6.5, INK, true, -1.0, true)
			draw_line(Vector2(-4.5, 12), Vector2(-4.5, -14), INK, 4.0)
			draw_line(Vector2(15.5, 8), Vector2(15.5, -18), INK, 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-6.5, -16), Vector2(17.5, -20), Vector2(17.5, -12), Vector2(-6.5, -8)]), INK)
		"camera":
			var case := StyleBoxFlat.new()
			case.bg_color = INK
			case.set_corner_radius_all(6)
			draw_style_box(case, Rect2(-21, -11, 42, 28))
			draw_rect(Rect2(-8, -17, 16, 8), INK)
			draw_circle(Vector2(0, 3), 9.5, base, true, -1.0, true)
			draw_circle(Vector2(0, 3), 5.0, INK, true, -1.0, true)
		"games":
			var pad := StyleBoxFlat.new()
			pad.bg_color = INK
			pad.set_corner_radius_all(13)
			draw_style_box(pad, Rect2(-22, -11, 44, 25))
			draw_rect(Rect2(-15, -1, 12, 4), base)
			draw_rect(Rect2(-11, -5, 4, 12), base)
			draw_circle(Vector2(7, 4), 3.0, base, true, -1.0, true)
			draw_circle(Vector2(14, -2), 3.0, base, true, -1.0, true)
		"uplink":
			draw_arc(Vector2(0, 8), 20.0, deg_to_rad(215), deg_to_rad(325), 24, INK, 4.5, true)
			draw_arc(Vector2(0, 8), 12.0, deg_to_rad(215), deg_to_rad(325), 24, INK, 4.5, true)
			draw_circle(Vector2(0, 8), 5.5, INK, true, -1.0, true)
		"dolls":
			for side in [-1.0, 1.0]:
				draw_circle(Vector2(13.0 * side, -12), 7.0, INK, true, -1.0, true)
			draw_circle(Vector2(0, 0), 17.0, INK, true, -1.0, true)
			for side in [-1.0, 1.0]:
				draw_circle(Vector2(6.0 * side, -3), 2.6, base, true, -1.0, true)
			draw_circle(Vector2(0, 5), 3.6, base, true, -1.0, true)
		"scan":
			var card := StyleBoxFlat.new()
			card.bg_color = INK
			card.set_corner_radius_all(4)
			draw_style_box(card, Rect2(-13, -19, 26, 38))
			for y in 7:
				draw_rect(Rect2(-10, -15 + y * 4.5, 4 if y % 2 == 0 else 2.5, 2.5), base)
			draw_rect(Rect2(-3, -14, 12, 11), base)
			draw_rect(Rect2(-20, 3, 40, 4), Color("7df0e2"))
		"swap":
			for side in [-1.0, 1.0]:
				draw_circle(Vector2(11.0 * side, -9), 6.0, INK, true, -1.0, true)
				draw_arc(Vector2(11.0 * side, 9), 8.0, deg_to_rad(180), deg_to_rad(360), 20, INK, 5.0, true)
				draw_polyline(PackedVector2Array([Vector2(10.0 * side, 16), Vector2(-10.0 * side, 16 + 4.0 * side)]), INK, 2.5, true)

class_name HPPip
extends Panel
## 2026-12-04: one HP / damage-counter circle (UIKit.make_damage_counters / paint_hp_block).
##
## Drawn with draw_circle rather than a rounded StyleBoxFlat: a StyleBoxFlat overlaps its own pieces, so a
## TRANSLUCENT fill (the "glass" HP circle) showed a darker seam down the middle.

var fill := Color.WHITE
var rim := Color.TRANSPARENT
var rim_w := 1.0


func set_look(new_fill: Color, new_rim: Color, new_rim_w: float = 1.0) -> void:
	fill = new_fill
	rim = new_rim
	rim_w = new_rim_w
	queue_redraw()


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	resized.connect(queue_redraw)


func _draw() -> void:
	var c := size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	draw_circle(c, r - rim_w * 0.5, fill, true, -1.0, true)
	if rim.a > 0.0 and rim_w > 0.0:
		draw_arc(c, r - rim_w * 0.5, 0.0, TAU, 32, rim, rim_w, true)

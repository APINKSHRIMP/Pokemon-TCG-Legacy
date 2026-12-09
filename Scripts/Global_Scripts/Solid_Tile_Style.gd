@tool
class_name SolidTileStyle
extends StyleBox
## 2026-12-09 (user): THE "SOLID TILE" SURFACE, replacing the glass panel everywhere.
##
## Taken literally from the Legacy UI Lab mockup's "Solid tile" panel style:
##
##   background: color-mix(field, white 10%);   border-radius: 12px;
##   box-shadow: inset 0 -5px 0 rgba(0,0,0,.28), inset 0 1px 0 rgba(255,255,255,.08);
##
## An opaque tile with the same chunky darker bottom edge the baked buttons have,
## and a one-pixel lighter lip along the top. StyleBoxFlat has one border colour,
## so it cannot do both insets - this draws three rounded rects instead, which is
## exactly what the two inset shadows look like:
##
##   1. the whole tile in the EDGE colour (fill with 28% black over it)
##   2. the tile minus the bottom edge in the LIP colour (fill with 8% white)
##   3. the tile minus edge and lip in the FILL
##
## `outline` is optional and off by default. It exists for the places where a
## border carried MEANING before the change (the match's usable-attack accent
## ring), not as decoration.
##
## Build one through UIKit.make_tile_style(); nothing else should set the fill.

@export var fill: Color = Color(0.2, 0.2, 0.2):
	set(v):
		fill = v
		emit_changed()
@export var radius: float = 12.0:
	set(v):
		radius = v
		emit_changed()
@export var edge_px: float = 5.0:
	set(v):
		edge_px = v
		emit_changed()
@export var edge_alpha: float = 0.28:
	set(v):
		edge_alpha = v
		emit_changed()
@export var lip_px: float = 1.0:
	set(v):
		lip_px = v
		emit_changed()
@export var lip_alpha: float = 0.08:
	set(v):
		lip_alpha = v
		emit_changed()
@export var outline: Color = Color(0, 0, 0, 0):
	set(v):
		outline = v
		emit_changed()
@export var outline_px: int = 0:
	set(v):
		outline_px = v
		emit_changed()


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var edge := Color(fill.r * (1.0 - edge_alpha), fill.g * (1.0 - edge_alpha), fill.b * (1.0 - edge_alpha), fill.a)
	var lip := Color(fill.r + (1.0 - fill.r) * lip_alpha, fill.g + (1.0 - fill.g) * lip_alpha,
		fill.b + (1.0 - fill.b) * lip_alpha, fill.a)
	_rounded(edge).draw(to_canvas_item, rect)
	var top := Rect2(rect.position, Vector2(rect.size.x, maxf(0.0, rect.size.y - edge_px)))
	_rounded(lip).draw(to_canvas_item, top)
	_rounded(fill).draw(to_canvas_item, Rect2(top.position + Vector2(0, lip_px),
		Vector2(top.size.x, maxf(0.0, top.size.y - lip_px))))
	if outline_px > 0 and outline.a > 0.0:
		var ring := _rounded(Color(0, 0, 0, 0))
		ring.draw_center = false
		ring.set_border_width_all(outline_px)
		ring.border_color = outline
		ring.draw(to_canvas_item, rect)


func _rounded(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(round(radius)))
	sb.anti_aliasing = true
	return sb

extends Control

# ============================================================
# CART REVIEW — everything in a shop's cart on one screen
# ============================================================
# The Cosmetic Shop lays this over its content band when the player buys more than one thing:
# a grid of every item with an "x3" pill, and the sale's arithmetic down the right-hand side.
# The shop owns the Buy / Cancel buttons and the purchase itself.
# ============================================================

const PANEL_W  := 300.0
const PANEL_Y  := 140.0
const EDGE     := 60.0
const GAP      := 34.0
const MAX_CELL := 260.0
## Below this the grid scrolls instead of shrinking further.
const MIN_CELL := 130.0
## Room inside the scroll box for the pills that overhang their cells.
const GRID_PAD := 24.0

var _grid : GridContainer = null


## `rows`: [{"name": String, "kind": String, "label": String, "texture": Texture2D, "count": int, "cost": int (each)}].
func show_cart(rows: Array, cash: int) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copies := 0
	var total := 0
	for row in rows:
		copies += int(row["count"])
		total += int(row["count"]) * int(row["cost"])
	_build_grid(rows)
	var panel := ShopChrome.make_totals_panel(PANEL_W, [
		["Items", str(copies), "field_fg"],
		["Total cost", "$%d" % total, "good"],
		["Balance after", "$%d" % (cash - total), "field_fg"]])
	panel.position = Vector2(UIKit.screen_w() - EDGE - PANEL_W, PANEL_Y)
	add_child(panel)


## The first tile, for the menu cursor.
func first_tile() -> Control:
	return _grid.get_child(0) as Control if _grid != null and _grid.get_child_count() > 0 else null


func _build_grid(rows: Array) -> void:
	var box := ScrollContainer.new()
	box.position = Vector2(EDGE - GRID_PAD, UIKit.CONTENT_TOP)
	box.size = Vector2(UIKit.screen_w() - EDGE * 3.0 - PANEL_W + GRID_PAD * 2.0, UIKit.content_h())
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(box)

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, int(GRID_PAD))
	box.add_child(pad)

	var fit := _fit(rows.size(), box.size - Vector2.ONE * GRID_PAD * 2.0)
	_grid = GridContainer.new()
	_grid.columns = int(fit["columns"])
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", int(GAP))
	_grid.add_theme_constant_override("v_separation", int(GAP))
	pad.add_child(_grid)
	for row in rows:
		_grid.add_child(_make_tile(row, float(fit["cell"])))


## The column count giving the biggest square cells for `count` items inside `area`.
func _fit(count: int, area: Vector2) -> Dictionary:
	var best := {"columns": 1, "cell": 0.0}
	for columns in range(1, count + 1):
		var lines := ceili(float(count) / float(columns))
		var cell := minf((area.x - GAP * (columns - 1)) / columns, (area.y - GAP * (lines - 1)) / lines)
		if cell > float(best["cell"]):
			best = {"columns": columns, "cell": cell}
	if float(best["cell"]) < MIN_CELL:
		return {"columns": int((area.x + GAP) / (MIN_CELL + GAP)), "cell": MIN_CELL}
	best["cell"] = minf(float(best["cell"]), MAX_CELL)
	return best


func _make_tile(row: Dictionary, cell: float) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(cell, cell)
	tile.size = Vector2(cell, cell)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.set_meta("item_name", row["name"])
	tile.set_meta("item_kind", row["kind"])
	tile.set_meta("item_label", row["label"])
	UIKit.make_nav_tile(tile, false)

	var tex: Texture2D = row["texture"]
	if tex != null:
		var s := minf(cell / tex.get_size().x, cell / tex.get_size().y)
		if s >= 1.0:
			s = floorf(s)   # pixel art: whole-number enlargement
		var art := TextureRect.new()
		art.texture = tex
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.size = tex.get_size() * s
		art.position = (tile.size - art.size) * 0.5
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(art)
		UIKit.add_drop_shadow(art)

	var rect := Rect2(Vector2.ZERO, tile.size)
	var pill_top := ShopChrome.add_count_pill(tile, rect, "x%d" % int(row["count"]))
	ShopChrome.add_name_label(tile, rect, pill_top, String(row["label"]))
	return tile

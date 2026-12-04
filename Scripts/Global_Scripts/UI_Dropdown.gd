class_name UIDropdown
extends Button

## A themed drop-down for game screens (UIKit.make_dropdown builds one).
##
## Why not OptionButton: its list is a PopupMenu - a separate Window - placed in window
## coordinates. Under the project's canvas_items stretch that placement drifted half a
## screen sideways at some window sizes (the list "flew off screen"), and a PopupMenu
## cannot centre its item text. This list is an ordinary Control drawn on the screen
## itself, so it lines up with its box at any resolution.
##
## The open list reads as the box EXPANDING (the user's requirement, 2026-12-03): exactly
## the box's width and edges, flush against its bottom edge (or its top edge when there
## is more room above), painted the box's own face colour, rows the box's height touching
## edge to edge, text in the box's font and size, centred like the box's, set captions as
## full rows. It grows out of the box, scrolls in whole rows, and opens with the current
## item LEAD_ROWS from the top.
##
## Mouse: click the box to open, a row to pick, anywhere else to close; the wheel scrolls.
## Keys / pad: A / Enter opens, the arrows walk the rows, A / Enter picks, B / Esc closes.

signal item_selected(id: int)

const LEAD_ROWS := 2
const OPEN_TIME := 0.14
const LIST_ALPHA := 0.9          # the open list: the screen shows through, just
const MAX_LIST_FRAC := 0.72
const SCREEN_MARGIN := 8.0
const CHEVRON_W := 14.0
const CHEVRON_PAD := 22.0

var text_role := "name"

var _items: Array = []          # [{text, id, sep}]
var _selected: int = -1         # index into _items
var _layer: Control = null      # full-screen catcher while open
var _panel: Panel = null
var _scroll: ScrollContainer = null
var _rows: Array[Control] = []
var _face: Color
var _ink: Color


func _init(min_w: float = 0.0, role: String = "name") -> void:
	text_role = role
	UIKit.style_button(self, "secondary")
	custom_minimum_size.x = min_w
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	clip_text = true
	var ui := _ui()
	add_theme_font_override("font", ui.font(text_role))
	add_theme_font_size_override("font_size", ui.size(text_role))


# ── Items ────────────────────────────────────────────────────────────────────────────────────

## `box_text`: what the closed box shows for this item when it differs from its row
## (the music list's rows say just the song, under a game caption; the box says both).
func add_item(label: String, id: int, box_text: String = "") -> void:
	_items.append({"text": label, "id": id, "sep": false, "box": box_text if box_text != "" else label})


## A set caption: a full row in the list, not pickable.
func add_separator(label: String) -> void:
	_items.append({"text": label, "id": -1, "sep": true})


func select_id(id: int) -> void:
	for i in range(_items.size()):
		if not _items[i]["sep"] and int(_items[i]["id"]) == id:
			_selected = i
			text = str(_items[i]["box"])
			return


func get_selected_id() -> int:
	return int(_items[_selected]["id"]) if _selected >= 0 else -1


func is_open() -> bool:
	return _layer != null


## Widens the box (never narrows it) so its longest item fits beside the chevron.
func fit_width() -> void:
	var font := get_theme_font("font")
	var fsize := get_theme_font_size("font_size")
	var longest := 0.0
	for it in _items:
		if not it["sep"]:
			for s in [str(it["text"]), str(it["box"])]:
				longest = maxf(longest, font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
	# Centred text: the chevron's room is needed on BOTH sides to keep it clear.
	var need := longest + 2.0 * (CHEVRON_W + CHEVRON_PAD + 12.0)
	custom_minimum_size.x = maxf(custom_minimum_size.x, ceilf(need))


# ── Box ──────────────────────────────────────────────────────────────────────────────────────

func _draw() -> void:
	# The chevron: points down when closed, up while open.
	var c := Vector2(size.x - CHEVRON_PAD - CHEVRON_W * 0.5, size.y * 0.5)
	var h := CHEVRON_W * 0.28 * (-1.0 if is_open() else 1.0)
	var col := get_theme_color("font_color")
	col.a *= 0.85
	draw_polyline(PackedVector2Array([c + Vector2(-CHEVRON_W * 0.5, -h), c + Vector2(0.0, h),
			c + Vector2(CHEVRON_W * 0.5, -h)]), col, 2.0, true)


func _pressed() -> void:
	if is_open():
		close()
	else:
		open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_EXIT_TREE:
		if is_open():
			close()


# ── List ─────────────────────────────────────────────────────────────────────────────────────

func open() -> void:
	if is_open() or _items.is_empty() or disabled:
		return
	_face = _button_face_colour()
	_ink = UIKit.ink_on(_face)
	var host := _host()
	var box := Rect2(global_position - host.global_position, size)
	var row_h := roundf(size.y)   # whole pixels, as the list's VBox places rows
	var area := Rect2(Vector2.ZERO, host.size).grow(-SCREEN_MARGIN)

	var full_h := row_h * _items.size()
	var below := area.end.y - box.end.y
	var above := box.position.y - area.position.y
	var down := full_h <= below or below >= above
	var h := minf(full_h, minf(area.size.y * MAX_LIST_FRAC, below if down else above))
	h = maxf(row_h, floorf(h / row_h) * row_h)   # whole rows only

	# Catcher: everything else on screen is out of reach while the list is open.
	_layer = Control.new()
	_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.position = Vector2.ZERO
	_layer.size = host.size
	_layer.gui_input.connect(_on_layer_input)
	host.add_child(_layer)

	_panel = Panel.new()
	_panel.clip_contents = true
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var r := int(_ui().mi("panel_radius"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(_face, LIST_ALPHA)
	sb.anti_aliasing = true
	sb.corner_radius_top_left = 0 if down else r
	sb.corner_radius_top_right = 0 if down else r
	sb.corner_radius_bottom_left = r if down else 0
	sb.corner_radius_bottom_right = r if down else 0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0.0, 4.0)
	_panel.add_theme_stylebox_override("panel", sb)
	_layer.add_child(_panel)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.follow_focus = true   # arrow / D-pad walking past the visible rows scrolls them in
	_panel.add_child(_scroll)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(col)

	_rows.clear()
	for i in range(_items.size()):
		var it: Dictionary = _items[i]
		var row: Control = _make_caption(str(it["text"]), row_h) if it["sep"] \
				else _make_row(i, str(it["text"]), row_h)
		col.add_child(row)
		_rows.append(row)
	# Keys / pad stay inside the list: without this, Up on the first row or Down on the last
	# (or Left / Right anywhere) jumps focus to a control under the catcher, behind the list.
	var pickable: Array[Control] = []
	for row in _rows:
		if row is Button:
			pickable.append(row)
	for row in pickable:
		var here := row.get_path_to(row)
		row.focus_neighbor_left = here
		row.focus_neighbor_right = here
		row.focus_next = here
		row.focus_previous = here
	if not pickable.is_empty():
		pickable[0].focus_neighbor_top = pickable[0].get_path_to(pickable[0])
		pickable[-1].focus_neighbor_bottom = pickable[-1].get_path_to(pickable[-1])

	# Grow out of the box: the panel starts as a sliver on the box's edge.
	var final := Rect2(box.position.x, box.end.y if down else box.position.y - h, box.size.x, h)
	if _ui().motion_reduced():
		_panel.position = final.position
		_panel.size = final.size
	else:
		_panel.position = Vector2(final.position.x, box.end.y if down else box.position.y)
		_panel.size = Vector2(final.size.x, 0.0)
		var tw := _panel.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_panel, "size:y", h, OPEN_TIME)
		if not down:
			tw.tween_property(_panel, "position:y", final.position.y, OPEN_TIME)
	queue_redraw()

	# Current item LEAD_ROWS from the top, once the rows have laid out.
	var top_row := maxi(0, _selected - LEAD_ROWS)
	get_tree().process_frame.connect(func() -> void:
		# The row's real position: containers place rows on whole pixels, so top_row * row_h
		# drifts by a fraction a row and is half a row out a hundred rows down.
		if _scroll != null and top_row < _rows.size():
			_scroll.scroll_vertical = int(_rows[top_row].position.y)
		if _selected >= 0 and _selected < _rows.size() and UIKit.nav_active():
			_rows[_selected].grab_focus(), CONNECT_ONE_SHOT)


func close() -> void:
	if _layer == null:
		return
	_layer.queue_free()
	_layer = null
	_panel = null
	_scroll = null
	_rows.clear()
	queue_redraw()
	if UIKit.nav_active():
		grab_focus()


func _on_layer_input(event: InputEvent) -> void:
	# A press anywhere off the list closes it (and goes no further).
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		_layer.accept_event()
		close()


func _input(event: InputEvent) -> void:
	if is_open() and UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()
		close()


func _pick(i: int) -> void:
	_selected = i
	text = str(_items[i]["box"])
	close()
	item_selected.emit(int(_items[i]["id"]))


func _make_row(i: int, label: String, row_h: float) -> Button:
	var b := Button.new()
	b.text = label
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.clip_text = true
	b.custom_minimum_size = Vector2(0.0, row_h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # the wheel still reaches the scroller
	b.focus_mode = Control.FOCUS_ALL
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	b.add_theme_font_override("font", get_theme_font("font"))
	b.add_theme_font_size_override("font_size", get_theme_font_size("font_size"))
	var sel := UIKit.selection_colour()
	var flat := func(c: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		return s
	var current := i == _selected
	var idle: Color = Color(_face.lerp(sel, 0.30), LIST_ALPHA) if current else Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", flat.call(idle))
	b.add_theme_stylebox_override("hover", flat.call(sel))
	b.add_theme_stylebox_override("pressed", flat.call(sel.darkened(0.1)))
	b.add_theme_stylebox_override("focus", flat.call(sel))
	b.add_theme_stylebox_override("hover_pressed", flat.call(sel))
	var on_sel := UIKit.ink_on(sel)
	b.add_theme_color_override("font_color", _ink)
	for k in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, on_sel)
	b.pressed.connect(func() -> void: _pick(i))
	return b


## A set caption row: dim small-caps text centred between two hairlines.
func _make_caption(label: String, row_h: float) -> Control:
	var c := _Caption.new()
	c.text = _ui().cased("small_label", label)
	c.font = _ui().font("small_label")
	c.font_size = _ui().size("small_label")
	c.colour = _ink.lerp(_face, 0.45)
	c.custom_minimum_size = Vector2(0.0, row_h)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


class _Caption extends Control:
	var text := ""
	var font: Font
	var font_size := 14
	var colour := Color.WHITE
	const GAP := 14.0
	const INSET := 22.0

	func _draw() -> void:
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var mid := size * 0.5
		var base_y := mid.y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
		draw_string(font, Vector2(mid.x - tw * 0.5, base_y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)
		var line := colour
		line.a *= 0.55
		draw_line(Vector2(INSET, mid.y), Vector2(mid.x - tw * 0.5 - GAP, mid.y), line, 1.0)
		draw_line(Vector2(mid.x + tw * 0.5 + GAP, mid.y), Vector2(size.x - INSET, mid.y), line, 1.0)


# ── Helpers ──────────────────────────────────────────────────────────────────────────────────

## The screen-sized Control at the top of this box's tree: the list goes in as its LAST
## child so it draws over, and is clicked before, everything else on the screen.
func _host() -> Control:
	var n: Control = self
	while n.get_parent() is Control:
		n = n.get_parent()
	return n


## The colour the box's baked face SHOWS (its translucent art centre laid over the field
## colour), opaque because the list covers other things.
func _button_face_colour() -> Color:
	var field: Color = _ui().col("field")
	var face := field.lightened(0.10)
	var sb := get_theme_stylebox("normal")
	if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null:
		var img := (sb as StyleBoxTexture).texture.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			face = img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	elif sb is StyleBoxFlat:
		face = (sb as StyleBoxFlat).bg_color
	var out := field.lerp(Color(face, 1.0), face.a)
	out.a = 1.0
	return out


func _ui() -> Node:
	return Engine.get_main_loop().get_root().get_node_or_null("/root/UITheme")

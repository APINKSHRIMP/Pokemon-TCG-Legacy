class_name PhoneApp
extends Control

## One app on the phone's screen. `phone` is the Phone it sits in; the node fills the screen under the status bar.

const TITLE_H := 40.0
const PAD := 12.0

var phone: Phone = null
var body: Control = null
var _title: Label = null
var _back_button: Button = null


## The heading, also shown over the controls beside the phone.
func app_title() -> String:
	return ""


## Rows for the controls panel: [a Phone.key_name() key, what it does].
func hints() -> Array:
	return [["move", "Choose"], ["accept", "Select"]]


func open() -> void:
	build_frame()


## Escape / B: true when the app dealt with it itself (a page of its own closed).
func back() -> bool:
	return false


## First look at every event. True = used.
func app_input(_event: InputEvent) -> bool:
	return false


## The app or the whole phone is going away.
func closing() -> void:
	pass


## The first thing on the page the cursor can sit on.
func focus_first() -> void:
	if not UIKit.nav_active():
		return
	var first: Control = InputDevice.first_focusable_in(body)
	if first != null:
		first.grab_focus()


# ============================================================
# BUILDING BLOCKS
# ============================================================

## A plain dark page with a title bar; `body` is the area under it.
func build_frame() -> void:
	var ground := ColorRect.new()
	ground.color = UITheme.col("field")
	ground.size = size
	add_child(ground)
	var bar := ColorRect.new()
	bar.color = UITheme.col("btn_primary_bot")
	bar.size = Vector2(size.x, TITLE_H)
	add_child(bar)
	_title = Label.new()
	_title.size = Vector2(size.x, TITLE_H)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_title)
	set_title(app_title())
	_back_button = Button.new()
	_back_button.flat = true
	_back_button.text = "<"
	_back_button.add_theme_font_override("font", UITheme.font("name"))
	_back_button.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		_back_button.add_theme_color_override(state, UITheme.col("btn_primary_fg"))
	for state in ["normal", "hover", "pressed"]:
		_back_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_back_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_back_button.focus_mode = FOCUS_NONE
	_back_button.size = Vector2(TITLE_H + 6.0, TITLE_H)
	_back_button.pressed.connect(func() -> void:
		if not back():
			phone.close_app())
	add_child(_back_button)
	new_page()


func set_title(text: String) -> void:
	UIKit.set_label(_title, "subtitle", text, "btn_primary_fg", 18)


## Empties the page and returns the fresh body.
func new_page() -> Control:
	if body != null:
		remove_child(body)
		body.queue_free()
	body = Control.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.position.y = TITLE_H
	body.size = size - Vector2(0.0, TITLE_H)
	add_child(body)
	return body


## A scrolling column filling the page.
func scroll_column(gap: int = 8) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size = body.size
	body.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.mouse_filter = MOUSE_FILTER_PASS
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(PAD))
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_PASS
	column.add_theme_constant_override("separation", gap)
	margin.add_child(column)
	return column


## A full-width button, with an optional sprite portrait on the left.
func list_button(parent: Control, text: String, on_press: Callable, sprite: String = "", variant: String = "secondary",
		height: float = 46.0) -> Button:
	var b := Button.new()
	b.text = text
	UIKit.style_button(b, variant)
	b.custom_minimum_size = Vector2(0.0, height)
	b.add_theme_font_size_override("font_size", 16)
	b.clip_text = true
	b.mouse_filter = MOUSE_FILTER_PASS
	b.pressed.connect(on_press)
	parent.add_child(b)
	if sprite != "":
		var face := portrait(sprite, height - 6.0)
		face.position = Vector2(6.0, 3.0)
		b.add_child(face)
	return b


## The head and shoulders of an overworld sprite, `side` px square.
static func portrait(sprite: String, side: float) -> TextureRect:
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.size = Vector2(side, side)
	var frames := SpriteSheetLoader.load_sprite_frames(sprite)
	if frames != null and frames.has_animation("idle_down") and frames.get_frame_count("idle_down") > 0:
		face.texture = frames.get_frame_texture("idle_down", 0)
	return face


func text_label(parent: Control, text: String, size_px: int = 15, colour: String = "field_fg",
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	UIKit.set_label(l, "body", text, colour, size_px)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = align
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

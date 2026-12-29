extends Control
## THE PASSPORT: the second player's name, birthday and look, filled in on an open passport (SecondPlayer.begin).
## The photo is leafed through with its two arrows; "Stamp it" brings the stamp down and moves on to `next_scene`.

const BOOK := Vector2(1380, 800)
const PAGE_PAD := 56.0
const PHOTO := Vector2(440, 480)
const FIELD := Vector2(520, 60)
const COVER := Color("1f4d43")
const PAPER := Color("f3ecd9")
const PAPER_LINE := Color("d3dcc6")
const INK := Color("33413c")
const INK_SOFT := Color("7b8a80")
const STAMP := Color("b23a48")
const NAME_MAX := 15
const STRIP_LENGTH := 36
const STAMP_FALL := 0.16
const STAMP_REST := 1.3

static var next_scene: String = "res://Scenes/Intro_And_Animation_Scenes/Plane_Scene.tscn"

var _book: Control
var _photo: TextureRect
var _name: LineEdit
var _birthday: LineEdit
var _strip: Label
var _stamp_button: Button
var _looks: Array = []
var _look := 0
var _leaving := false


func _ready() -> void:
	var bars := UIKit.convert_legacy_screen(self, "Passport")
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_STARTING_MENU)
	_looks = SecondPlayer.starting_looks()
	_looks.sort()
	_build_book()
	_stamp_button = UIKit.make_footer_button("Stamp it", "primary")
	_stamp_button.custom_minimum_size.x = 420.0
	_stamp_button.pressed.connect(_stamp)
	bars["footer"].centre.add_child(_stamp_button)
	_show_look(0)
	_refresh("")


func _build_book() -> void:
	_book = Control.new()
	_book.size = BOOK
	var room := Vector2(UIKit.screen_w(), UIKit.content_h())
	_book.position = Vector2((room.x - BOOK.x) * 0.5, UIKit.content_bottom() - room.y + (room.y - BOOK.y) * 0.5)
	_book.draw.connect(_draw_book)
	add_child(_book)

	_heading("PASSPORT", Vector2(_photo_rect().position.x, 60), 36, INK)
	_photo = TextureRect.new()
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_photo.size = PHOTO - Vector2(40, 40)
	_photo.position = _photo_rect().position + Vector2(20, 20)
	_photo.mouse_filter = MOUSE_FILTER_IGNORE
	_book.add_child(_photo)
	var middle := _photo_rect().get_center().y - 36.0
	_arrow("<", Vector2(_photo_rect().position.x - 78.0, middle), -1)
	_arrow(">", Vector2(_photo_rect().end.x + 14.0, middle), 1)

	var x := BOOK.x * 0.5 + PAGE_PAD + 28.0
	_heading("Name", Vector2(x, 88), 20, INK_SOFT)
	_name = _field("Who are you?", NAME_MAX, Vector2(x, 118), {"title": "Name", "submit": false})
	_heading("Birthday", Vector2(x, 206), 20, INK_SOFT)
	_birthday = _field("DD / MM", 5, Vector2(x, 236),
		{"title": "Birthday (day / month)", "mode": "date", "submit": false})
	_heading("From", Vector2(x, 324), 20, INK_SOFT)
	_heading("The seats at the back", Vector2(x, 352), 27, INK)
	_heading("Reason for your visit", Vector2(x, 412), 20, INK_SOFT)
	_heading("Cards", Vector2(x, 440), 27, INK)
	_heading("Anything to declare", Vector2(x, 500), 20, INK_SOFT)
	_heading("One kettle", Vector2(x, 528), 27, INK)

	_strip = _heading("", Vector2(PAGE_PAD, BOOK.y - 84.0), 34, INK)
	_strip.size.x = BOOK.x - PAGE_PAD * 2.0
	_strip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _photo_rect() -> Rect2:
	return Rect2(Vector2((BOOK.x * 0.5 - PHOTO.x) * 0.5, 124), PHOTO)


func _heading(text: String, at: Vector2, size_px: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", UITheme.font("name"))
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", colour)
	_book.add_child(label)
	return label


func _field(placeholder: String, longest: int, at: Vector2, keyboard: Dictionary) -> LineEdit:
	var box := LineEdit.new()
	box.position = at
	box.size = FIELD
	box.max_length = longest
	box.placeholder_text = placeholder
	box.add_theme_font_override("font", UITheme.font("name"))
	box.add_theme_font_size_override("font_size", 30)
	box.add_theme_color_override("font_color", INK)
	box.add_theme_color_override("font_uneditable_color", INK)
	box.add_theme_color_override("caret_color", INK)
	box.add_theme_color_override("font_placeholder_color", INK_SOFT)
	box.text_changed.connect(_refresh)
	_book.add_child(box)
	OnScreenKeyboard.attach(box, keyboard)
	box.add_theme_stylebox_override("normal", _field_box(Color(1, 1, 1, 0.6), INK_SOFT))
	box.add_theme_stylebox_override("read_only", _field_box(Color(1, 1, 1, 0.6), INK_SOFT))
	box.add_theme_stylebox_override("focus", _field_box(Color.WHITE, COVER))
	return box


func _field_box(fill: Color, line: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.border_width_bottom = 3
	box.set_corner_radius_all(6)
	box.content_margin_left = 14.0
	return box


func _arrow(text: String, at: Vector2, step: int) -> void:
	var button := Button.new()
	button.text = text
	button.size = Vector2(64, 72)
	button.position = at
	UIKit.style_button(button, "primary")
	button.add_theme_font_size_override("font_size", 34)
	button.pressed.connect(func() -> void:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
		_show_look(step))
	_book.add_child(button)


func _draw_book() -> void:
	var cover := StyleBoxFlat.new()
	cover.bg_color = COVER
	cover.set_corner_radius_all(26)
	cover.shadow_color = Color(0, 0, 0, 0.45)
	cover.shadow_size = 26
	_book.draw_style_box(cover, Rect2(Vector2(-18, -18), BOOK + Vector2(36, 36)))
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(14)
	_book.draw_style_box(paper, Rect2(Vector2.ZERO, BOOK))
	for wave in 26:
		var line := PackedVector2Array()
		for step in 93:
			var x := step * 15.0
			line.append(Vector2(x, 20.0 + wave * 26.0 + sin(x * 0.011 + wave * 0.42) * 16.0))
		_book.draw_polyline(line, PAPER_LINE, 1.5, true)
	for shade in 14:
		var fade := Color(0.25, 0.22, 0.14, 0.13 * (1.0 - shade / 14.0))
		_book.draw_rect(Rect2(BOOK.x * 0.5 - shade * 3.0 - 3.0, 0, 3, BOOK.y), fade)
		_book.draw_rect(Rect2(BOOK.x * 0.5 + shade * 3.0, 0, 3, BOOK.y), fade)
	var photo := StyleBoxFlat.new()
	photo.bg_color = Color("dfe8ea")
	photo.border_color = Color.WHITE
	photo.set_border_width_all(12)
	photo.shadow_color = Color(0, 0, 0, 0.25)
	photo.shadow_size = 6
	_book.draw_style_box(photo, _photo_rect())
	_book.draw_rect(Rect2(0, BOOK.y - 104.0, BOOK.x, 78.0), Color(1, 1, 1, 0.55))


func _show_look(step: int) -> void:
	_look = posmod(_look + step, _looks.size())
	_photo.texture = UIKit.visible_sprite(load("%s/%s" % [GameState.COSTUME_ASSET_FOLDER, _looks[_look]]))


func _refresh(_text: String) -> void:
	var who := _name.text.strip_edges().to_upper().replace(" ", "<")
	_strip.text = ("P<TCG<<" + who).rpad(STRIP_LENGTH, "<")
	_stamp_button.disabled = who.is_empty() or not UIInput.is_birthday(_birthday.text)


func _stamp() -> void:
	if _leaving:
		return
	_leaving = true
	_stamp_button.disabled = true
	SoundManagerScript.stop_bgm()
	var mark := Label.new()
	mark.text = "EX LEAGUE\nCARDS ONLY"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_font_override("font", UITheme.font("name"))
	mark.add_theme_font_size_override("font_size", 46)
	mark.add_theme_color_override("font_color", STAMP)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = STAMP
	frame.set_border_width_all(7)
	frame.set_corner_radius_all(16)
	frame.set_content_margin_all(20)
	mark.add_theme_stylebox_override("normal", frame)
	mark.position = Vector2(BOOK.x * 0.5 + 300.0, 430.0)
	mark.rotation = deg_to_rad(-11.0)
	mark.modulate.a = 0.0
	mark.scale = Vector2(2.4, 2.4)
	_book.add_child(mark)
	mark.pivot_offset = mark.size * 0.5
	var fall := create_tween().set_parallel()
	fall.tween_property(mark, "scale", Vector2.ONE, STAMP_FALL).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.tween_property(mark, "modulate:a", 0.88, STAMP_FALL)
	await fall.finished
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	var shake := create_tween()
	shake.tween_property(_book, "position:y", _book.position.y + 7.0, 0.04)
	shake.tween_property(_book, "position:y", _book.position.y, 0.09)
	SecondPlayer.begin({"name": _name.text.strip_edges(), "date_of_birth": _birthday.text,
		"sprite": str(_looks[_look]).trim_suffix(".webp")})
	await get_tree().create_timer(STAMP_REST).timeout
	SceneCache.change_scene(next_scene)

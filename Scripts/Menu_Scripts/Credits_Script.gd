extends Control

## The Credits screen, opened from the main menu: a thank-you, then everyone in CreditsData by section.

const MAIN_MENU_SCENE := "res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn"

const INSET          := 28.0
const TILE_W         := 560.0
const TILE_GAP       := 18
const TILE_PAD       := 22
const SECTION_GAP    := 34
const THANKS_FONT    := 44
const SECTION_FONT   := 30
const NAME_FONT      := 25
const WORK_FONT      := 20
const LINK_ALPHA     := 0.6
const SCROLL_SPEED   := 1400.0   # px per second, held arrow / d-pad / stick
## Room between the tiles and the scrollbar.
const SCROLLBAR_ROOM := 20

var _scroll : ScrollContainer = null
var _grids  : Array[GridContainer] = []
var _scroll_at : float = 0.0


func _ready() -> void:
	SoundManagerScript.start_menu_bgm(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bars := UIKit.convert_legacy_screen(self, "Credits")
	var cancel := UIKit.make_footer_button("Cancel", "negative")
	cancel.pressed.connect(_on_cancel_pressed)
	bars["footer"].centre.add_child(cancel)
	_build()
	_layout()
	UIKit.on_screen_resized(_layout)


func _build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	var pad := _margins(0)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", SCROLLBAR_ROOM)
	_scroll.add_child(pad)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", SECTION_GAP)
	pad.add_child(column)

	var credits := CreditsData.data()
	column.add_child(_thanks_panel(credits))
	for section in credits.get("sections", []):
		column.add_child(_section(section))
	column.add_child(_text("body", String(credits.get("footnote", "")), WORK_FONT, true, LINK_ALPHA))


func _thanks_panel(credits: Dictionary) -> Control:
	var panel := UIKit.make_panel()
	var inner := _margins(TILE_PAD)
	panel.add_child(inner)
	var lines := VBoxContainer.new()
	inner.add_child(lines)
	lines.add_child(_text("title", String(credits.get("thanks_title", "")), THANKS_FONT, true))
	lines.add_child(_text("body", String(credits.get("thanks", "")), -1, true))
	return panel


func _section(section: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.add_child(_text("title", String(section["title"]), SECTION_FONT))
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", TILE_GAP)
	grid.add_theme_constant_override("v_separation", TILE_GAP)
	for entry in section["entries"]:
		grid.add_child(_entry_tile(entry))
	box.add_child(grid)
	_grids.append(grid)
	return box


func _entry_tile(entry: Dictionary) -> Control:
	var tile := UIKit.make_panel()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_filter = Control.MOUSE_FILTER_PASS   # the wheel must reach the scroll box
	var inner := _margins(TILE_PAD)
	tile.add_child(inner)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	inner.add_child(lines)
	lines.add_child(_text("name", String(entry["name"]), NAME_FONT))
	lines.add_child(_text("body", String(entry["work"]), WORK_FONT))
	var link := _text("small_label", String(entry["link"]), -1, false, LINK_ALPHA)
	link.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	lines.add_child(link)
	return tile


func _margins(amount: int) -> MarginContainer:
	var box := MarginContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		box.add_theme_constant_override(side, amount)
	return box


## `font_size` -1 keeps the role's own size.
func _text(role: String, text: String, font_size: int = -1, centred: bool = false, alpha: float = 1.0) -> Label:
	var label := Label.new()
	UIKit.set_label(label, role, text, "field_fg", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if centred:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.modulate.a = alpha
	return label


func _layout() -> void:
	_scroll.position = Vector2(INSET, UIKit.CONTENT_TOP + INSET * 0.6)
	_scroll.size = Vector2(UIKit.screen_w() - INSET * 2.0, UIKit.content_h() - INSET * 1.2)
	var columns := maxi(1, int((_scroll.size.x - SCROLLBAR_ROOM + TILE_GAP) / (TILE_W + TILE_GAP)))
	for grid in _grids:
		grid.columns = columns


func _process(delta: float) -> void:
	var direction := Input.get_axis("ui_up", "ui_down")
	if is_zero_approx(direction):
		_scroll_at = _scroll.scroll_vertical
		return
	var bar := _scroll.get_v_scroll_bar()
	_scroll_at = clampf(_scroll_at + direction * SCROLL_SPEED * delta, 0.0, maxf(0.0, bar.max_value - bar.page))
	_scroll.scroll_vertical = int(_scroll_at)


func _on_cancel_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	if GameState.close_sub_menu():
		return
	SceneCache.change_scene(MAIN_MENU_SCENE)


func _input(event: InputEvent) -> void:
	if UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()

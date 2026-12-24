class_name CollectionScreen
extends Control

## The shared collection grid behind the coin case, costumes, sleeves and the field guide:
## header with an "n / N" chip and a Show all / owned-only toggle, a scrolling grid that fits any
## screen, the loading overlay, the hold-Shift preview, picking one item, and saving it.
##
## A screen extends this, sets the numbers in _configure() and fills in the hooks below. Its scene
## needs "grid", "cancel_button", "hide_button" and, when something can be picked, "save_button".

## The grid has just been filled.
signal built

# ─── Set by the screen in _configure() ───────────────────────────────────────

var title          : String  = ""
var show_all_text  : String  = "Show all"
var show_less_text : String  = "Show owned only"
## Shown in place of an empty grid.
var none_text      : String  = ""
## The Player_Current_Data field the pick is saved under; "" = a look-only screen.
var save_key       : String  = ""
var cell_base      : Vector2 = Vector2(200.0, 200.0)
var gap_base       : Vector2 = Vector2(12.0, 12.0)
var inset          : Vector2 = Vector2(0.0, 18.0)
## Width kept clear for the scrollbar when fitting the columns.
var scrollbar_room : float   = 0.0
## Space around the grid inside the scroll box, so edge tiles can grow without being clipped.
var edge_room      : float   = 0.0
## Fixed, so the toggle does not resize between its two labels.
var filter_btn_w   : float   = 340.0

# ─── State ───────────────────────────────────────────────────────────────────

## Live tile size, grown and fitted to the screen (UIKit.fit_grid).
var cell       : Vector2 = Vector2.ZERO
var selected   : Control = null
var saved_name : String  = ""
## A cutscene is driving the screen: its own keys are off.
var walkthrough_active : bool = false

var _items        : Array = []       # every item there is, in grid order
var _owned_only   : bool = true      # opens on the owned ones: far fewer tiles to build
var _building     : bool = false
var _resized_mid_build : bool = false
var _leaving      : bool = false
var _last_clicked : Control = null
var _pulse        : Tween = null
var _chip_holder  : Control = null
var _scroll       : ScrollContainer = null
var _zoom         : HoldZoomPreview = null
var _loading      : MenuLoadingOverlay = MenuLoadingOverlay.new()
var _none_label   : Label = null

@onready var grid       : GridContainer = $grid
@onready var cancel_btn : Button        = $cancel_button
@onready var hide_btn   : Button        = $hide_button
@onready var save_btn   : Button        = get_node_or_null("save_button")


# ─── Hooks ───────────────────────────────────────────────────────────────────

func _configure() -> void:
	pass

## Every item name, in the order shown.
func _list_items() -> Array:
	return []

func _is_owned(_item_name: String) -> bool:
	return false

func _owned_count() -> int:
	return 0

## The tile for one item, or null to skip it. Tags, clicks and focus are added by this class.
func _build_tile(_item_name: String, _owned: bool) -> Control:
	return null

## What the preview shows for a tile (see HoldZoomPreview._art).
func _zoom_art(_tile: Control) -> Dictionary:
	return {}

func _show_picked(_tile: Control) -> void:
	pass

func _show_unpicked(_tile: Control) -> void:
	pass

func _can_auto_select(_item_name: String) -> bool:
	return true

## The screen changed size: rebuild by default, since tile contents are sized to the cell.
func _relayout_tiles() -> void:
	_rebuild_grid()


# ─── Lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	_configure()
	SoundManagerScript.start_menu_bgm(self)
	UIKit.set_shortcut(hide_btn, UIInput.MENU_PAD_ALT, [KEY_H])
	cancel_btn.pressed.connect(_on_cancel_pressed)
	hide_btn.pressed.connect(_on_hide_pressed)
	if _can_pick():
		MenuHelp.cosmetic_first_time(self)
		saved_name = String(GameState.current_data().get(save_key, ""))
		save_btn.pressed.connect(_on_save_pressed)

	_build_chrome()
	_scroll = UIKit.wrap_in_scroll(grid, edge_room)
	_apply_grid_layout()
	_zoom = HoldZoomPreview.for_art(self, "item_name", _zoom_art)
	UIKit.on_screen_resized(_on_screen_resized)
	_rebuild_grid()


func _can_pick() -> bool:
	return save_key != ""


func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, title)
	var old_title := get_node_or_null("large_header_text_label")
	if old_title != null:
		old_title.queue_free()
	_chip_holder = bars["header"].left

	_refresh_hide_button()
	UIKit.adopt_button(hide_btn, bars["header"].right, "neutral", false)
	hide_btn.custom_minimum_size.x = filter_btn_w

	# Cancel first: the footer slot is an HBox, so insertion order is left-to-right.
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")
	if save_btn != null:
		UIKit.adopt_button(save_btn, bars["footer"].centre, "primary")
		save_btn.disabled = true


# ─── Grid ────────────────────────────────────────────────────────────────────

## Tile size, columns and gaps for the live screen: tiles grow with UIKit.item_scale() and as many
## columns fit as the width holds.
func _apply_grid_layout() -> void:
	var area := Vector2(UIKit.screen_w(), UIKit.content_h()) - inset * 2.0
	var fit := UIKit.fit_grid(area - Vector2(scrollbar_room, 0.0), cell_base, gap_base)
	var gap: Vector2 = fit["gap"]
	cell = (fit["cell"] as Vector2).floor()
	grid.columns = int(fit["columns"])
	grid.add_theme_constant_override("h_separation", int(floor(gap.x)))
	grid.add_theme_constant_override("v_separation", int(round(gap.y)))
	var room := Vector2.ONE * edge_room
	_scroll.position = Vector2(inset.x, UIKit.CONTENT_TOP + inset.y) - room
	_scroll.size = area + room * 2.0


func _on_screen_resized() -> void:
	_apply_grid_layout()
	if _building:
		_resized_mid_build = true
	elif grid.get_child_count() > 0:
		_relayout_tiles()


## Empties the grid and fills it again under the current filter, keeping the pick.
func _rebuild_grid() -> void:
	_building = true
	hide_btn.disabled = true

	var keep := _name_of(selected)
	if keep == "":
		keep = saved_name
	if selected != null and is_instance_valid(selected):
		_show_unpicked(selected)
	_stop_pulse()
	selected = null
	_last_clicked = null
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	_scroll.scroll_vertical = 0

	_loading.show_for_library(self)
	await get_tree().process_frame
	await _fill_grid()
	_loading.hide()
	if not is_inside_tree():
		return
	built.emit()

	# The grid lays its tiles out over this frame; the pick's ring and focus need their real place.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _can_pick():
		_select_by_name(keep)
		_refresh_save_button()
	hide_btn.disabled = false
	_building = false
	if _resized_mid_build:
		_resized_mid_build = false
		_relayout_tiles()


func _fill_grid() -> void:
	if _items.is_empty():
		_items = _list_items()
	UIKit.set_count_chip(_chip_holder, "%d / %d" % [_owned_count(), _items.size()])
	if _none_label != null:
		_none_label.queue_free()
		_none_label = null

	SceneCache.start_build_budget()
	for item in _items:
		if _leaving or not is_inside_tree():
			return
		var item_name := String(item)
		var owned := _is_owned(item_name)
		if _owned_only and not owned:
			continue
		var tile := _build_tile(item_name, owned)
		if tile == null:
			continue
		tile.set_meta("item_name", item_name)
		tile.set_meta("is_owned", owned)
		if not owned:
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			if _can_pick():
				tile.gui_input.connect(_on_tile_input.bind(tile))
			UIKit.make_nav_tile(tile, _can_pick())
		grid.add_child(tile)
		await SceneCache.yield_if_over_budget()
	if grid.get_child_count() == 0 and none_text != "":
		_none_label = Label.new()
		UIKit.set_label(_none_label, "body", none_text)
		_none_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_none_label.position = Vector2(0.0, UIKit.CONTENT_TOP + UIKit.content_h() * 0.4)
		_none_label.size = Vector2(UIKit.screen_w(), 60.0)
		add_child(_none_label)


## A tile's art, centred in the cell. `fill` covers the cell, otherwise the whole picture shows at
## `fraction` of it.
func _make_art(tex: Texture2D, fraction: float = 1.0, fill: bool = false) -> TextureRect:
	var ratio := cell / tex.get_size()
	var shown := tex.get_size() * (maxf(ratio.x, ratio.y) if fill else minf(ratio.x, ratio.y)) * fraction
	var rect := TextureRect.new()
	rect.texture      = tex
	rect.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size         = shown
	rect.position     = (cell - shown) / 2.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# ─── Owned-only filter ───────────────────────────────────────────────────────

## The label names the action, not the state.
func _refresh_hide_button() -> void:
	hide_btn.text = show_all_text if _owned_only else show_less_text
	UIKit.style_button(hide_btn, "neutral")


func _on_hide_pressed() -> void:
	if _building:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_owned_only = not _owned_only
	_refresh_hide_button()
	_rebuild_grid()


# ─── Picking ─────────────────────────────────────────────────────────────────

func _name_of(tile: Control) -> String:
	return String(tile.get_meta("item_name", "")) if tile != null and is_instance_valid(tile) else ""


## The save drops the file extension and some names changed case, so names compare without either.
func _same_item(a: String, b: String) -> bool:
	return a.trim_suffix(".webp").to_lower() == b.trim_suffix(".webp").to_lower()


func _on_tile_input(event: InputEvent, tile: Control) -> void:
	if not _is_left_press(event):
		return
	_last_clicked = tile
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	if selected != null and selected != tile:
		_stop_pulse()
		_show_unpicked(selected)
	_select(tile)
	_refresh_save_button()


func _select(tile: Control) -> void:
	_stop_pulse()
	selected = tile
	_show_picked(tile)


func _select_by_name(item_name: String) -> void:
	if item_name == "" or not _can_auto_select(item_name):
		return
	for tile in grid.get_children():
		if _same_item(_name_of(tile), item_name):
			_select(tile)
			UIKit.focus_and_reveal(tile)
			return


## The picked tile's looping glow: a fresh tween for the screen to fill in.
func _start_pulse() -> Tween:
	_stop_pulse()
	_pulse = create_tween().set_loops()
	return _pulse


func _stop_pulse() -> void:
	if _pulse != null:
		_pulse.kill()
		_pulse = null


# ─── Save / Cancel ───────────────────────────────────────────────────────────

func _refresh_save_button() -> void:
	var changed := selected != null and not _same_item(_name_of(selected), saved_name)
	save_btn.disabled = not changed
	UIKit.style_button(save_btn, "good" if changed else "primary")


func _on_save_pressed() -> void:
	var picked := _name_of(selected)
	if picked == "" or not GameState.update_current_data({save_key: picked.trim_suffix(".webp")}):
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	saved_name = picked
	_refresh_save_button()


func _on_cancel_pressed() -> void:
	_leaving = true
	if GameState.close_sub_menu(): return
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


# ─── Input ───────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if walkthrough_active or _zoom.handle(event):
		return
	if UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()   # the map underneath must not see the same B / Esc
		if not _zoom.close_if_open():
			_on_cancel_pressed()
		return
	if _can_pick() and _is_left_press(event):
		_check_click_miss.call_deferred()


func _is_left_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed


func _check_click_miss() -> void:
	if _last_clicked == null:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	_last_clicked = null

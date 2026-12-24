extends Control

@onready var audio_player = AudioStreamPlayer.new()

const DEFAULT_MAP_SCENE = "res://Scenes/Map_Scenes/Celeste_Harbour.tscn"
const TITLE_SCENE = "res://Scenes/Intro_And_Animation_Scenes/Game_Start_Load_Splash_Scene.tscn"

const QUIT_PANEL_SIZE := Vector2(520, 380)
const QUIT_BTN_W := 360.0       # all three buttons share one width
const QUIT_BTN_GAP := 14
const QUIT_FADE := 0.8          # Quit to Main Menu: the game fading to black
const QUIT_FADE_REDUCED := 0.2

const LINE_GAP := -62      # pulls "Cards & / Deck" together: the font is tall
const ART := "res://Image_Assets/Main_Menu_Images/"
const LOCKED_TINT := Color(0.4, 0.4, 0.4, 1.0)

const PAGE_MAIN := "main"
const PAGE_STATS := "stats"
const PAGE_STYLE := "style"

## Every tile, at 1920x1080. `opens`: a scene, or a page of this menu ("page:<name>"), or one of the
## actions in _open_tile. `radius`: how round the box art is, as a share of its short side.
## `after_intro`: greyed until Olly's intro match is over.
const TILES := {
	"cards": {"page": PAGE_MAIN, "art": "Box_Cards", "rect": Rect2(31, 47, 670, 788), "radius": 0.135,
		"icon": "Icon_Cards", "icon_rect": Rect2(97, 323, 600, 492),
		"text": "Cards &\nDeck", "text_rect": Rect2(88, 58, 556, 250), "font": 130, "after_intro": true,
		"opens": "res://Scenes/Main_Menu_Scenes/Deck_Build_And_Card_View_Scene.tscn"},
	"options": {"page": PAGE_MAIN, "art": "Box_Options", "rect": Rect2(31, 854, 673, 123), "radius": 0.135,
		"icon": "Icon_Options", "icon_rect": Rect2(47, 841, 149, 149),
		"text": "Options", "text_rect": Rect2(149, 857, 564, 123), "font": 96,
		"opens": "res://Scenes/Main_Menu_Scenes/Options_Scene.tscn"},
	"stats": {"page": PAGE_MAIN, "art": "Bar_Stats", "rect": Rect2(750, 47, 1140, 288), "radius": 0.305,
		"icon": "Icon_ID", "icon_rect": Rect2(810, 91, 292, 200),
		"text": "Stats", "text_rect": Rect2(1130, 47, 720, 278), "font": 150, "opens": "page:stats"},
	"style": {"page": PAGE_MAIN, "art": "Bar_Style", "rect": Rect2(750, 368, 1140, 288), "radius": 0.305,
		"icon": "Icon_Costumes", "icon_rect": Rect2(752, 352, 420, 296),
		"text": "Customise", "text_rect": Rect2(1130, 368, 740, 278), "font": 144, "opens": "page:style"},
	"phone": {"page": PAGE_MAIN, "art": "Bar_Phone", "rect": Rect2(750, 689, 1140, 288), "radius": 0.305,
		"icon": "Icon_Phone", "icon_rect": Rect2(822, 703, 268, 260),
		"text": "Phone", "text_rect": Rect2(1130, 689, 720, 278), "font": 150, "opens": "phone"},

	"info": {"page": PAGE_STATS, "art": "Tall_Stats", "rect": Rect2(31, 47, 670, 788), "radius": 0.135,
		"icon": "Icon_ID", "icon_rect": Rect2(106, 390, 520, 356),
		"text": "Player\nInfo", "text_rect": Rect2(88, 66, 556, 250), "font": 130,
		"opens": "res://Scenes/Main_Menu_Scenes/Info_Scene.tscn"},
	"medals": {"page": PAGE_STATS, "art": "Big_Medals", "rect": Rect2(750, 47, 1140, 441), "radius": 0.225,
		"icon": "Icon_Medals", "icon_rect": Rect2(790, 95, 440, 330),
		"text": "Medals", "text_rect": Rect2(1230, 47, 630, 431), "font": 150,
		"opens": "res://Scenes/Main_Menu_Scenes/Medals_Scene.tscn"},
	"bag": {"page": PAGE_STATS, "art": "Big_Bag", "rect": Rect2(750, 536, 1140, 441), "radius": 0.225,
		"icon": "Icon_Bag", "icon_rect": Rect2(800, 582, 430, 350),
		"text": "Bag", "text_rect": Rect2(1230, 536, 630, 431), "font": 150,
		"opens": "res://Scenes/Main_Menu_Scenes/Bag_Scene.tscn"},

	"costumes": {"page": PAGE_STYLE, "art": "Tall_Style", "rect": Rect2(31, 47, 670, 788), "radius": 0.135,
		"icon": "Icon_Costumes", "icon_rect": Rect2(36, 300, 660, 490),
		"text": "Costumes", "text_rect": Rect2(51, 89, 630, 160), "font": 126,
		"opens": "res://Scenes/Main_Menu_Scenes/Costume_Scene.tscn"},
	"coins": {"page": PAGE_STYLE, "art": "Big_Coins", "rect": Rect2(750, 47, 1140, 441), "radius": 0.225,
		"icon": "Icon_Coins", "icon_rect": Rect2(765, 125, 500, 285), "after_intro": true,
		"text": "Coins", "text_rect": Rect2(1260, 47, 600, 431), "font": 150,
		"opens": "res://Scenes/Main_Menu_Scenes/Coin_Case_Scene.tscn"},
	"sleeves": {"page": PAGE_STYLE, "art": "Big_Sleeves", "rect": Rect2(750, 536, 1140, 441), "radius": 0.225,
		"icon": "Icon_Sleeves", "icon_rect": Rect2(765, 584, 500, 337), "after_intro": true,
		"text": "Sleeves", "text_rect": Rect2(1260, 536, 600, 431), "font": 144,
		"opens": "res://Scenes/Main_Menu_Scenes/Sleeves_Scene.tscn"},

	"back": {"page": "sub", "art": "Box_Options", "rect": Rect2(31, 854, 673, 123), "radius": 0.135,
		"icon": "Icon_Back", "icon_rect": Rect2(77, 871, 90, 90),
		"text": "Back", "text_rect": Rect2(149, 857, 564, 123), "font": 96, "opens": "page:main"},

	"close": {"page": "all", "art": "Icon_Close", "rect": Rect2(330, 999, 60, 62), "radius": 0.115,
		"text": "Close menu", "text_rect": Rect2(402, 999, 340, 62), "font": 58, "opens": "close"},
	"credits": {"page": "all", "art": "Icon_Credits", "rect": Rect2(861, 999, 60, 62), "radius": 0.115,
		"text": "Credits", "text_rect": Rect2(933, 999, 220, 62), "font": 58,
		"opens": "res://Scenes/Main_Menu_Scenes/Credits_Scene.tscn"},
	"exit": {"page": "all", "art": "Icon_Power", "rect": Rect2(1263, 999, 60, 62), "radius": 0.115,
		"text": "Exit Game", "text_rect": Rect2(1335, 999, 300, 62), "font": 58, "opens": "quit"},
}

## The cursor's route on each page: the two columns, top to bottom, over the shared bottom row.
const NAV_LEFT := {PAGE_MAIN: ["cards", "options"], PAGE_STATS: ["info", "back"], PAGE_STYLE: ["costumes", "back"]}
const NAV_RIGHT := {PAGE_MAIN: ["stats", "style", "phone"], PAGE_STATS: ["medals", "bag"], PAGE_STYLE: ["coins", "sleeves"]}
const NAV_ROW := ["close", "credits", "exit"]

var _tiles: Dictionary = {}      # tile id -> its container
var _page: String = PAGE_MAIN
## The main page's tile that was opened, so Back lands on it again.
var _page_tile: String = "cards"
## The tile that opened the sub-menu on show, so leaving it lands the cursor there again.
var _opened_from: Control = null
var tweens: Dictionary = {}
var quit_dialog: CanvasLayer = null
var is_overlay: bool = false
var close_overlay_callback: Callable = Callable()
var _quitting: bool = false     # Quit to Main Menu is fading out; ignore everything
var _tile_base_pos: Dictionary = {}


func _input(event: InputEvent) -> void:
	if _quitting:
		get_viewport().set_input_as_handled()
		return

	# The quit confirmation owns the keys while it is up: accept says Quit to
	# Desktop, cancel is Return.
	if quit_dialog != null and is_instance_valid(quit_dialog):
		# A keyboard / pad player whose cursor is on one of the dialog's buttons presses
		# THAT button - otherwise A on "Return" would quit the game.
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if UIInput.is_accept(event) and UIKit.nav_active() and focus_owner is BaseButton \
				and quit_dialog.is_ancestor_of(focus_owner):
			return
		if UIInput.is_cancel(event):
			get_viewport().set_input_as_handled()
			_on_quit_cancelled()
		elif UIInput.is_accept(event):
			get_viewport().set_input_as_handled()
			get_tree().quit()
		return

	# Escape / Backspace / pad B / pad Start close the menu, as does Enter (it opened it).
	if UIInput.is_cancel(event) and _page != PAGE_MAIN:
		get_viewport().set_input_as_handled()
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		show_page(PAGE_MAIN)
		return
	var closes: bool = UIInput.is_cancel(event) or UIInput.is_pause(event)
	# Enter only closes the menu while the cursor is on nothing - with a tile focused it
	# opens that tile (the tile's own gui_input takes it), the same as Space and pad A.
	if not closes and event is InputEventKey and event.pressed and not event.is_echo() \
			and get_viewport().gui_get_focus_owner() == null:
		closes = event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER
	if closes:
		get_viewport().set_input_as_handled()
		if is_overlay:
			_close_overlay()
		else:
			_return_to_world_map()


func _build_tiles() -> void:
	for id in TILES:
		var spec: Dictionary = TILES[id]
		var rect: Rect2 = spec["rect"]
		var box := Control.new()
		box.name = id
		box.pivot_offset = rect.get_center()
		add_child(box)
		_tiles[id] = box
		var art := _picture(spec["art"], rect, TextureRect.STRETCH_SCALE)
		art.name = id + "_tile"
		art.mouse_filter = Control.MOUSE_FILTER_STOP
		box.add_child(art)
		if spec.has("icon"):
			box.add_child(_picture(spec["icon"], spec["icon_rect"], TextureRect.STRETCH_KEEP_ASPECT_CENTERED))
		var text_rect: Rect2 = spec["text_rect"]
		var label := Label.new()
		label.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_UI_BOLD))
		label.add_theme_constant_override("line_spacing", LINE_GAP)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 20)
		label.add_theme_font_size_override("font_size", int(spec["font"]))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if spec["page"] == "all" else HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = spec["text"]
		label.position = text_rect.position
		label.size = text_rect.size
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)

		if _is_locked(id):
			box.modulate = LOCKED_TINT
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		art.mouse_entered.connect(_on_mode_hover.bind(box, true))
		art.mouse_exited.connect(_on_mode_hover.bind(box, false))
		art.gui_input.connect(_on_tile_input.bind(id))
		# D-pad / arrows move between the tiles (the hover grow follows), A / Space opens.
		UIKit.make_nav_tile(art)
		_hook_tile_ring(art, float(spec["radius"]))


func _picture(art: String, rect: Rect2, stretch: TextureRect.StretchMode) -> TextureRect:
	var out := TextureRect.new()
	out.texture = load(ART + art + ".png")
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = stretch
	out.position = rect.position
	out.size = rect.size
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


func _is_locked(id: String) -> bool:
	if id == "phone":
		return not is_overlay or not close_overlay_callback.is_valid()
	return TILES[id].has("after_intro") and not GameState.has_flag(GameState.INTRO_DONE_FLAG)


func _art_of(id: String) -> TextureRect:
	return _tiles[id].get_child(0)


## Swaps the tiles over; the shared bottom row stays.
func show_page(page: String) -> void:
	var held := get_viewport().gui_get_focus_owner()
	if held != null and is_ancestor_of(held):
		if _page == PAGE_MAIN:
			_page_tile = String(held.get_parent().name)
		held.release_focus()
	_page = page
	for id in _tiles:
		var on: String = TILES[id]["page"]
		_tiles[id].visible = on in [page, "all"] or (on == "sub" and page != PAGE_MAIN)
		if not _is_locked(id):
			_on_mode_hover(_tiles[id], false)
	_wire_navigation()
	if InputDevice.using_nav():
		var land: String = _open_tiles(NAV_LEFT[page] + NAV_RIGHT[page])[0]
		if page == PAGE_MAIN:
			land = _page_tile
		if _art_of(land).focus_mode != FOCUS_NONE:
			_art_of(land).grab_focus()


func _return_to_world_map() -> void:
	var target: String = GameState.menu_return_scene_path if GameState.has_menu_return_state else DEFAULT_MAP_SCENE
	SceneCache.change_scene(target)


func _close_overlay() -> void:
	if close_overlay_callback.is_valid():
		close_overlay_callback.call()


# ============================================================
# MUSIC
# ============================================================
# BaseMapScene calls these on the way into a sub-menu and on the way back.
func pause_music() -> void:
	if audio_player != null and is_instance_valid(audio_player) and audio_player.playing:
		audio_player.stream_paused = true


func back_from_submenu() -> void:
	if audio_player != null and is_instance_valid(audio_player):
		audio_player.stream_paused = false
	if InputDevice.using_nav() and _opened_from != null and is_ancestor_of(_opened_from):
		_opened_from.grab_focus()


## ANY SCREEN SHAPE: the tile mosaic is authored at 1920x1080.
func _fit_tiles_to_screen() -> void:
	var bg := get_node_or_null("black_background") as Control
	if bg != null:
		bg.offset_right = UIKit.screen_w() + 1.0
		bg.offset_bottom = UIKit.screen_h()
	var extra: Vector2 = UIKit.screen_extra()
	var shift: Vector2 = (extra * 0.5).floor()
	for group in get_children():
		if not (group is Control) or group == bg or group.name in ["ui_field", "menu_backdrop"]:
			continue
		var c := group as Control
		if not _tile_base_pos.has(c):
			_tile_base_pos[c] = c.position
		c.position = _tile_base_pos[c] + shift


func _ready() -> void:
	# Redirect to the saved map scene and reopen the menu as an overlay on top of it — this also reloads
	# the map so any world-changing options take effect.
	if not is_overlay and GameState.has_menu_return_state:
		GameState.reopen_menu_overlay = true
		SceneCache.change_scene(GameState.menu_return_scene_path)
		return

	# Predict the next screen: while the player reads the tiles, the deck builder's,
	# coin case's, costumes' and sleeves' art loads on background threads, so whichever
	# one they pick opens from memory.
	SceneCache.predict_menu_screens.call_deferred()

	add_child(audio_player)
	if is_overlay:
		SoundManagerScript.play_bgm(SoundManagerScript.menu_bgm())
	else:
		var audio_stream = load(SoundManagerScript.BGM_MAIN_MENU)
		audio_player.stream = audio_stream
		audio_player.bus = SoundManagerScript.MUSIC_BUS
		if audio_stream != null:
			audio_stream.loop = true
			audio_player.play()

	# Over the map, the tiles sit on the blurred, zoomed overworld (MenuTransition's picture)
	# instead of the black dim - the same ground every sub-menu then builds behind itself.
	if is_overlay and MenuBackdrop.has():
		var dim := get_node_or_null("black_background") as CanvasItem
		if dim != null:
			dim.visible = false
		MenuBackdrop.add_field(self)

	_build_tiles()
	show_page(PAGE_MAIN)
	_fit_tiles_to_screen()
	# Deferred one frame so UIKit's screen size has caught up with the new window.
	get_viewport().size_changed.connect(func() -> void:
		if is_inside_tree():
			_fit_tiles_to_screen.call_deferred())


## px between the box's edge and the ring's centreline.
const TILE_RING_GAP := 3.0
var _tile_ring: Control = null
var _tile_ring_for: Control = null


func _hook_tile_ring(rect: TextureRect, radius_frac: float) -> void:
	rect.set_meta("own_ring", true)
	rect.focus_entered.connect(func() -> void: _show_tile_ring(rect, radius_frac))
	rect.focus_exited.connect(func() -> void:
		if _tile_ring_for == rect:
			_clear_tile_ring())


func _clear_tile_ring() -> void:
	if _tile_ring != null and is_instance_valid(_tile_ring):
		_tile_ring.queue_free()
	_tile_ring = null
	_tile_ring_for = null


func _show_tile_ring(rect: TextureRect, radius_frac: float) -> void:
	_clear_tile_ring()
	var container := rect.get_parent() as Control
	if container == null or rect.texture == null:
		return
	# Where the box art is actually drawn inside its rect (keep-aspect centred, or stretched).
	var drawn: Vector2 = rect.size
	var pos: Vector2 = rect.position
	if rect.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT, TextureRect.STRETCH_KEEP_ASPECT_CENTERED]:
		var ts: Vector2 = rect.texture.get_size()
		var s: float = minf(rect.size.x / ts.x, rect.size.y / ts.y)
		drawn = ts * s
		if rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED:
			pos += (rect.size - drawn) * 0.5
	var art := Rect2(pos, drawn).grow(TILE_RING_GAP)
	var inset: float = UITheme.SEL_RING_PX + 2.0
	var ring := UIKit.add_selection_ring_rect(container, Rect2())
	ring.z_index = 0          # draw order decides: just above the box, below the icon and label
	ring.position = art.position - Vector2(inset, inset)
	ring.size = art.size + Vector2(inset, inset) * 2.0
	container.move_child(ring, rect.get_index() + 1)
	UIKit.strengthen_ring(ring)
	UIKit.set_ring_radius(ring, minf(drawn.x, drawn.y) * radius_frac + TILE_RING_GAP)
	ring.visible = InputDevice.using_nav()
	_tile_ring = ring
	_tile_ring_for = rect


## Olly's intro walkthrough (OllyIntroCutscene._open_menu_on): the tile's page comes up, and it shows
## its own cursor ring - the exact one a controller gets - whatever the device. Returns its container.
var _walk_ring_forced: bool = false

func walkthrough_ring(id: String) -> Control:
	var page: String = TILES[id]["page"]
	if page != _page:
		show_page(page)
	_walk_ring_forced = true
	_show_tile_ring(_art_of(id), float(TILES[id]["radius"]))
	_tile_ring.visible = true
	return _tiles[id]


func _process(_delta: float) -> void:
	# The ring is the keyboard / pad cursor: hidden while the player is on the mouse.
	if _tile_ring != null and is_instance_valid(_tile_ring):
		_tile_ring.visible = _walk_ring_forced or InputDevice.using_nav()



func _open_tiles(ids: Array) -> Array:
	return ids.filter(func(id: String) -> bool: return not _is_locked(id))


func _wire_navigation() -> void:
	var left := _open_tiles(NAV_LEFT[_page])
	var right := _open_tiles(NAV_RIGHT[_page])
	var row := _open_tiles(NAV_ROW)
	for column in [left, right]:
		for i in column.size():
			# Across: the bottom tile of a column goes to the other's bottom one, the rest to its top.
			var across: Array = right if column == left else left
			var beside: String = column[i]
			if not across.is_empty():
				beside = across[-1] if i > 0 and i == column.size() - 1 else across[0]
			_link(column[i],
				column[i - 1] if i > 0 else column[i],
				column[i + 1] if i < column.size() - 1 else (row[0] if column == left else row[-1]),
				beside if column == right else column[i],
				beside if column == left else column[i])
	for i in row.size():
		var above: Array = left if i == 0 else right
		_link(row[i], above[-1] if not above.is_empty() else row[i], row[i],
			row[maxi(i - 1, 0)], row[mini(i + 1, row.size() - 1)])


func _link(id: String, up: String, down: String, to_left: String, to_right: String) -> void:
	var art := _art_of(id)
	art.focus_neighbor_top = art.get_path_to(_art_of(up))
	art.focus_neighbor_bottom = art.get_path_to(_art_of(down))
	art.focus_neighbor_left = art.get_path_to(_art_of(to_left))
	art.focus_neighbor_right = art.get_path_to(_art_of(to_right))


func _on_mode_hover(container: Control, hovered: bool) -> void:
	var key = container.name
	if tweens.has(key) and tweens[key]:
		tweens[key].kill()

	if hovered:
		var tween = create_tween()
		tween.set_loops()
		tweens[key] = tween
		tween.tween_property(container, "modulate", Color.WHITE * 1.2, 0.2)
		tween.parallel().tween_property(container, "scale", Vector2(1.02, 1.02), 0.2)
		tween.tween_property(container, "modulate", Color.WHITE * 1.0, 0.3)
		tween.parallel().tween_property(container, "scale", Vector2(1.0, 1.0), 0.2)
	else:
		tweens.erase(key)
		container.modulate = Color.WHITE
		container.scale = Vector2(1.0, 1.0)


func _on_tile_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _quitting or quit_dialog != null:
			return
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
		_open_tile(TILES[id]["opens"])


func _open_tile(opens: String) -> void:
	_opened_from = get_viewport().gui_get_focus_owner()
	if opens.begins_with("page:"):
		show_page(opens.trim_prefix("page:"))
	elif opens == "phone":
		MapManager.open_phone_from_menu(close_overlay_callback)
	elif opens == "quit":
		_show_quit_dialog()
	elif opens == "close":
		if is_overlay:
			_close_overlay()
		else:
			_return_to_world_map()
	elif not (is_overlay and GameState.open_sub_menu(opens)):
		SceneCache.change_scene(opens)


func _show_quit_dialog() -> void:
	if quit_dialog != null and is_instance_valid(quit_dialog):
		return

	quit_dialog = CanvasLayer.new()
	quit_dialog.layer = 100
	add_child(quit_dialog)

	# Dim the screen behind the popup. 0.78, matching every other modal in the game
	# — at 0.6 the menu behind competed with the question.
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.78)
	overlay.anchor_right  = 1.0
	overlay.anchor_bottom = 1.0
	quit_dialog.add_child(overlay)

	# Centred panel. make_modal_panel, NOT make_panel: the translucent surface is
	# for grouping content on a screen, and over a dimmed menu it reads as a ghost.
	var panel := UIKit.make_modal_panel()
	panel.custom_minimum_size = QUIT_PANEL_SIZE
	panel.anchor_left   = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -QUIT_PANEL_SIZE.x * 0.5
	panel.offset_top    = -QUIT_PANEL_SIZE.y * 0.5
	panel.offset_right  = QUIT_PANEL_SIZE.x * 0.5
	panel.offset_bottom = QUIT_PANEL_SIZE.y * 0.5
	quit_dialog.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var msg := Label.new()
	UIKit.set_label(msg, "body", "Quit the game?", "field_fg")
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(msg)

	# One column, most final at the top.
	var btn_col := VBoxContainer.new()
	btn_col.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_col.add_theme_constant_override("separation", QUIT_BTN_GAP)
	vbox.add_child(btn_col)

	var desktop_btn := UIKit.make_footer_button("Quit to Desktop", "danger")
	desktop_btn.pressed.connect(func(): get_tree().quit())
	var title_btn := UIKit.make_footer_button("Quit to Main Menu", "negative")
	title_btn.pressed.connect(_quit_to_title)
	var return_btn := UIKit.make_footer_button("Return", "primary")
	return_btn.pressed.connect(_on_quit_cancelled)
	for b in [desktop_btn, title_btn, return_btn]:
		b.custom_minimum_size.x = QUIT_BTN_W
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_col.add_child(b)


## Back to the boot splash, already sitting on "Press any key".
func _quit_to_title() -> void:
	if _quitting:
		return
	_quitting = true
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	audio_player.stop()
	SoundManagerScript.stop_bgm()

	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under it takes a click mid-fade
	layer.add_child(black)

	var seconds: float = QUIT_FADE_REDUCED if UITheme.motion_reduced() else QUIT_FADE
	var tween := create_tween()
	tween.tween_property(black, "color:a", 1.0, seconds)
	await tween.finished

	# The overlay host and the paused world are session state about the map that is
	# about to go; the next map's initialise() would clear them, but the splash and
	# save select come first.
	GameState.clear_menu_return_state()
	GameState.menu_overlay_host = null
	MapManager.set_overworld_paused(false)
	MenuBackdrop.clear()
	MatchBackdrop.clear()
	GameState.skip_title_intro = true
	SceneCache.change_scene(TITLE_SCENE)


func _on_quit_cancelled() -> void:
	if quit_dialog != null and is_instance_valid(quit_dialog):
		quit_dialog.queue_free()
	quit_dialog = null

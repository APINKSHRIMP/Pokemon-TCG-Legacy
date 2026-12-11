extends Control

# ─── Constants ───────────────────────────────────────────────────────────────

const COIN_FOLDER        := "res://Image_Assets/Coins"
const COIN_BACK_IMAGE    := "Back Basic.webp"
const COIN_SIZE_BASE     := Vector2(100, 100)
## Live coin size, columns and gap: the design numbers above grown and fitted to the
## screen by UIKit.fit_grid() in _apply_grid_layout().
var COIN_SIZE            := COIN_SIZE_BASE
const COIN_SEPARATION_BASE := 10
var COIN_SEPARATION      := COIN_SEPARATION_BASE
var COIN_SEPARATION_V    := COIN_SEPARATION_BASE
const COLUMNS_BASE       := 17
var COLUMNS              := COLUMNS_BASE
const PULSE_ROOM         := 12.0

# Inset of the coin grid inside the band between the two chrome bars.
const GRID_INSET_X       := 26.0
const GRID_INSET_Y       := 18.0

# Fixed width for the owned-only toggle, so it does not resize between its two
# labels.
const FILTER_BTN_W       := 300.0

# Absolute paths to player data files.
var PLAYER_DATA_PATH: String:
	get: return GameState.PLAYER_CURRENT_DATA_PATH
var PLAYER_PROGRESS_PATH: String:
	get: return GameState.PROGRESS_PATH

# ─── State ───────────────────────────────────────────────────────────────────

# Full res:// path of the coin currently selected/animated
var selected_coin_path   : String = ""
var selected_coin_rect   : TextureRect = null

var saved_coin_name      : String = ""

var _active_tween        : Tween = null
var _scroll              : ScrollContainer = null
var _active_particles    : CPUParticles2D = null
# Tracks which rect received the most recent click — reset each frame in _input
var _last_clicked_rect   : TextureRect = null

var _loading_overlay     : MenuLoadingOverlay = MenuLoadingOverlay.new()

# Flat set of owned coin filenames e.g. {"Pikachu Gold 1.webp": true}
# Using a Dictionary as a set gives O(1) lookups vs iterating an Array
var _owned_coins         : Dictionary = {}

# ─── Owned-only filter ───────────────────────────────────────────────────────
# The scene always opens with unowned coins hidden so the grid only builds the handful
# the player actually owns rather than hundreds of placeholder backs.
var _hide_unowned        : bool = true
var _is_rebuilding       : bool = false

# Header slot that holds the "n / N" owned chip, plus the size of the universe
# it counts against. _total_coins is filled while the folder is scanned.
var _count_chip_holder   : Control = null
var _total_coins         : int = 0

# ─── Zoom state ──────────────────────────────────────────────────────────────
var zoom_overlay     : CanvasLayer = null
var is_zoomed        : bool = false
var last_zoomed_coin : TextureRect = null
# The preview is sticky: hovering the gap between coins keeps the current one rather than closing it
# (closing and reopening flashed the bright UI underneath).
var zoom_held       : bool = false
var zoomed_coin      : TextureRect = null
var zoom_image       : TextureRect = null

# ─── Node references ─────────────────────────────────────────────────────────

@onready var grid        : GridContainer = $"coin_grid_container"
@onready var save_btn    : Button        = $"coin_save_button"
@onready var cancel_btn  : Button        = $"coin_cancel_button"
@onready var hide_btn    : Button        = $"hide_button"
@onready var audio_player = AudioStreamPlayer.new()

# ─── Lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	MenuHelp.cosmetic_first_time(self)
	# Shortcut: H / pad Back toggles Show all / Show owned only (UIKit.set_shortcut).
	UIKit.set_shortcut(hide_btn, UIInput.MENU_PAD_ALT, [KEY_H])
	add_child(audio_player)

	var audio_stream = load(SoundManagerScript.menu_bgm())
	audio_player.stream = audio_stream
	audio_player.bus = SoundManagerScript.MUSIC_BUS
	audio_player.stream.loop = true
	if not SoundManagerScript.play_menu_family_bgm():
		audio_player.play()
	_load_owned_coins_list()
	_load_player_data()

	save_btn.disabled = true
	save_btn.pressed.connect(_on_save_pressed)
	cancel_btn.pressed.connect(_on_cancel_pressed)
	hide_btn.pressed.connect(_on_hide_pressed)
	_refresh_hide_button()

	_build_chrome()
	_wrap_grid_in_scroll_container()
	_apply_grid_layout()
	UIKit.on_screen_resized(_apply_grid_layout)
	# Retest: shrink the blocker 142px top / 134px bottom so the banner buttons (Cancel) stay clickable.
	hide_btn.disabled = true
	_loading_overlay.show_for_library(self)
	await get_tree().process_frame
	await _load_coins()
	_loading_overlay.hide()
	if not is_inside_tree():
		return
	hide_btn.disabled = false
	coins_built.emit()

	# After all coins are in the grid, auto-select the player's saved coin
	if saved_coin_name != "":
		await _select_coin_by_name(saved_coin_name)


## Swaps the old bordered chrome for the Spectrum Night bars and moves this
## screen's own controls into them.
##
## Runs BEFORE _wrap_grid_in_scroll_container(), because that helper copies the
## grid's position and size onto the ScrollContainer it creates — so the grid
## has to be sitting in its final band by the time it is called.
func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, "Coin case")

	# The title now lives in the header bar, so the old floating label goes.
	var old_title := get_node_or_null("large_header_text_label")
	if old_title != null:
		old_title.queue_free()

	# Owned count, top left (the collection-wall header shape).
	_count_chip_holder = bars["header"].left
	_refresh_count_chip()

	UIKit.adopt_button(hide_btn, bars["header"].right, "neutral", false)
	# Fixed width: the two labels are different lengths and a button that resizes
	# under the cursor as you toggle it is disorienting.
	hide_btn.custom_minimum_size.x = FILTER_BTN_W

	# Cancel first: the footer slot is an HBox, so insertion order is left-to-right.
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")
	UIKit.adopt_button(save_btn, bars["footer"].centre, "primary")

	grid.position = Vector2(GRID_INSET_X, UIKit.CONTENT_TOP + GRID_INSET_Y)
	grid.size = _grid_area()


## The band the coins fill: the whole screen width and the whole content band,
## less the insets.
func _grid_area() -> Vector2:
	return Vector2(UIKit.screen_w() - GRID_INSET_X * 2.0, UIKit.content_h() - GRID_INSET_Y * 2.0)


## Coin size, columns and gaps for the live screen (UIKit.fit_grid: the coins grow
## with UIKit.item_scale() and as many columns fit as the width holds), applied to
## the scroll box, the grid and every coin already in it.
func _apply_grid_layout() -> void:
	var area := _grid_area()
	var fit := UIKit.fit_grid(area, COIN_SIZE_BASE,
		Vector2(COIN_SEPARATION_BASE, COIN_SEPARATION_BASE))
	COIN_SIZE = (fit["cell"] as Vector2).floor()
	COLUMNS = int(fit["columns"])
	COIN_SEPARATION = int(floor((fit["gap"] as Vector2).x))
	COIN_SEPARATION_V = int(round((fit["gap"] as Vector2).y))
	if _scroll != null and is_instance_valid(_scroll):
		var room := Vector2(PULSE_ROOM, PULSE_ROOM)
		_scroll.position = Vector2(GRID_INSET_X, UIKit.CONTENT_TOP + GRID_INSET_Y) - room
		_scroll.size = area + room * 2.0
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", COIN_SEPARATION)
	grid.add_theme_constant_override("v_separation", COIN_SEPARATION_V)
	for child in grid.get_children():
		if child is Control:
			var tile := child as Control
			tile.custom_minimum_size = COIN_SIZE
			tile.size = COIN_SIZE
			tile.pivot_offset = COIN_SIZE / 2.0
			for sub in tile.get_children():
				if sub is Control:
					(sub as Control).custom_minimum_size = COIN_SIZE
					(sub as Control).size = COIN_SIZE


## Rebuilds the "n / N" owned chip in the header.
func _refresh_count_chip() -> void:
	if _count_chip_holder == null or not is_instance_valid(_count_chip_holder):
		return
	for c in _count_chip_holder.get_children():
		c.queue_free()
	_count_chip_holder.add_child(
		UIKit.make_chip("%d / %d" % [_owned_coins.size(), _total_coins], "on_chrome"))


func _process(_delta: float) -> void:
	# Keep particles locked to the selected coin's screen position every frame.
	if _active_particles and selected_coin_rect:
		_active_particles.global_position = selected_coin_rect.global_position + selected_coin_rect.size / 2.0

	# The is_zoom_held() re-check catches an alt-tab that swallowed the key release, which would
	# otherwise leave the preview stuck open.
	if zoom_held:
		if UIInput.is_zoom_held():
			_refresh_hover_preview()
		else:
			zoom_held = false
			_hide_zoom()


# ─── Data loading ────────────────────────────────────────────────────────────

# Reads the "Coins" array from Player_Game_Progress.json into _owned_coins dictionary.
func _load_owned_coins_list() -> void:
	var file := FileAccess.open(PLAYER_PROGRESS_PATH, FileAccess.READ)
	if file == null:
		push_error("CoinCase: cannot open " + PLAYER_PROGRESS_PATH + " | error: " + str(FileAccess.get_open_error()))
		return
	var raw_text := file.get_as_text()
	file.close()

	var data = JSON.parse_string(raw_text)

	if not data is Dictionary:
		push_error("CoinCase: JSON did not parse to Dictionary, got: " + str(data))
		return
	if not data.has("coins"):
		push_error("CoinCase: 'Coins' key missing. Keys found: " + str(data.keys()))
		return

	for coin_name in data["coins"]:
		_owned_coins[coin_name] = true


# Reads player_data.json and stores the current coin name so we know what is
# already saved and can detect when the player picks something different.
func _load_player_data() -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("CoinCase: cannot open " + PLAYER_DATA_PATH)
		return
	var json_text := file.get_as_text()
	file.close()

	# JSON.parse_string returns a Variant — we cast to Dictionary after checking
	var data = JSON.parse_string(json_text)
	if data is Dictionary and data.has("coin"):
		# player_data stores the name without extension, so we append .webp
		var raw : String = data["coin"]
		if not raw.ends_with(".webp"):
			raw = raw + ".webp"
		saved_coin_name = raw


# ─── Scroll container setup ──────────────────────────────────────────────────

func _wrap_grid_in_scroll_container() -> void:
	var parent = grid.get_parent()

	# The scroll box grows outward by PULSE_ROOM and a MarginContainer pads the
	# grid back in by the same amount, so the grid sits where it always did but
	# every coin has room to grow inside the clip.
	var room := PULSE_ROOM
	var scroll := ScrollContainer.new()
	scroll.name = "coin_scroll_container"
	scroll.position = grid.position - Vector2(room, room)
	scroll.size = grid.size + Vector2(room, room) * 2.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO
	_scroll = scroll

	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, int(room))

	parent.remove_child(grid)
	parent.add_child(scroll)
	scroll.add_child(pad)
	pad.add_child(grid)

	grid.position = Vector2.ZERO
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", COIN_SEPARATION)
	grid.add_theme_constant_override("v_separation", COIN_SEPARATION)


# ─── Coin loading ─────────────────────────────────────────────────────────────

func _load_coins() -> void:
	# Collect all filenames first so we can sort them for a consistent order
	var files : Array = []
	for f in GameState.list_asset_files(COIN_FOLDER):
		# Skip the back-of-coin image — it is only used as a placeholder
		# for unowned coins and should never appear as its own grid entry
		if String(f) != COIN_BACK_IMAGE:
			files.append(String(f))

	files.sort()

	# The folder listing IS the universe the header chip counts against, so it is
	# taken here rather than hardcoded — a coin added to the folder moves the
	# denominator with no other edit.
	_total_coins = files.size()
	_refresh_count_chip()

	SceneCache.start_build_budget()
	for fname in files:
		if not is_inside_tree():
			return
		# Owned-only mode skips unowned coins before the per-item frame yield below. That yield is
		# what makes a full build take seconds, so never queuing them is the entire speed-up.
		if _hide_unowned and not _owned_coins.has(fname):
			continue
		_add_coin_to_grid(fname)
		await SceneCache.yield_if_over_budget()


func _add_coin_to_grid(file_name: String) -> void:
	var is_owned : bool = _owned_coins.has(file_name)

	# Owned coins show their real image.
	var texture : Texture2D = null
	if is_owned:
		# Usually already in memory: the pause menu prewarms every owned coin.
		texture = SceneCache.cached_texture(COIN_FOLDER + "/" + file_name, "coin")
		if texture == null:
			return

	var rect := TextureRect.new()
	rect.texture             = texture
	rect.custom_minimum_size = COIN_SIZE
	rect.size                = COIN_SIZE
	rect.stretch_mode        = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
	rect.pivot_offset        = COIN_SIZE / 2.0

	# Tag with the real coin filename — used for matching against player data
	rect.set_meta("coin_name", file_name)
	rect.set_meta("is_owned",  is_owned)

	if is_owned:
		rect.modulate = Color(0.8, 0.8, 0.8)
		if file_name in GameState.coin_walk_hide:
			rect.modulate.a = 0.0
		rect.gui_input.connect(_on_coin_clicked.bind(rect))
		UIKit.make_nav_tile(rect)   # D-pad / arrows land on it, A / Space picks it
	else:
		# The empty ring is a CHILD of the TextureRect rather than replacing it,
		# so every `child is TextureRect` walk over this grid still sees a full
		# row of tiles and the is_owned meta stays the only ownership test.
		var slot := UIKit.make_slot(COIN_SIZE, true)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.add_child(slot)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	grid.add_child(rect)


# After the grid is fully populated, find the rect whose coin_name matches and
# trigger the selection animation on it automatically
func _select_coin_by_name(coin_name: String) -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if coin_name in GameState.coin_walk_hide:
		return
	for child in grid.get_children():
		if child is TextureRect and child.get_meta("coin_name", "") == coin_name:
			_select_coin(child)
			UIKit.focus_and_reveal(child)
			return


# ─── Owned-only filter ───────────────────────────────────────────────────────

# THE LABEL NAMES THE ACTION, NOT THE STATE.
func _refresh_hide_button() -> void:
	hide_btn.text = "Show all coins" if _hide_unowned else "Show owned only"
	UIKit.style_button(hide_btn, "neutral")


func _on_hide_pressed() -> void:
	if _is_rebuilding:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_hide_unowned = not _hide_unowned
	_refresh_hide_button()
	await _rebuild_grid()


# Tears the grid down and rebuilds it under the current filter.
func _rebuild_grid() -> void:
	_is_rebuilding   = true
	hide_btn.disabled = true

	var pending_name : String = ""
	if selected_coin_rect != null and is_instance_valid(selected_coin_rect):
		pending_name = String(selected_coin_rect.get_meta("coin_name", ""))

	# The tween and particles both reference rects that are about to be freed.
	if _active_tween:
		_active_tween.kill()
		_active_tween = null
	if _active_particles:
		_active_particles.queue_free()
		_active_particles = null
	selected_coin_rect = null
	selected_coin_path = ""
	_last_clicked_rect = null

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	if _scroll != null:
		_scroll.scroll_vertical = 0

	_loading_overlay.show_for_library(self)
	await get_tree().process_frame
	await _load_coins()
	_loading_overlay.hide()
	if not is_inside_tree():
		return

	if pending_name == "":
		pending_name = saved_coin_name
	if pending_name != "":
		await _select_coin_by_name(pending_name)
		if not is_inside_tree():
			return
	_refresh_save_button_state()

	hide_btn.disabled = false
	_is_rebuilding    = false


# ─── Click / selection ───────────────────────────────────────────────────────

func _on_coin_clicked(event: InputEvent, rect: TextureRect) -> void:
	if not (event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed):
		return
	# Mark this rect as the last thing clicked so _input knows a valid target was hit
	_last_clicked_rect = rect
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)

	if selected_coin_rect and selected_coin_rect != rect:
		_deselect_coin(selected_coin_rect)
		
	_select_coin(rect)
	_refresh_save_button_state()


# Enable save only when the chosen coin differs from what is already saved.
func _refresh_save_button_state() -> void:
	var chosen_name : String = ""
	if selected_coin_rect != null and is_instance_valid(selected_coin_rect):
		chosen_name = String(selected_coin_rect.get_meta("coin_name", ""))

	if chosen_name != "" and chosen_name != saved_coin_name:
		save_btn.disabled = false
		UIKit.style_button(save_btn, "good")
	else:
		# Nothing picked, or the player re-clicked the already-saved coin — no changes to save
		save_btn.disabled = true
		UIKit.style_button(save_btn, "primary")


func _select_coin(rect: TextureRect) -> void:
	selected_coin_rect = rect
	selected_coin_path = COIN_FOLDER + "/" + rect.get_meta("coin_name", "")
	_apply_selected_animation(rect)
	_start_sparkle(rect)


func _deselect_coin(rect: TextureRect) -> void:
	if _active_tween:
		_active_tween.kill()
		_active_tween = null
	if _active_particles:
		_active_particles.queue_free()
		_active_particles = null
	rect.modulate     = Color(0.8, 0.8, 0.8)
	rect.scale        = Vector2(1.0, 1.0)
	rect.pivot_offset = COIN_SIZE / 2.0
	Spin3D.clear(rect)


## 3D COINS: how fast the picked coin turns (rad/s).
const SELECT_SPIN_SPEED := 0.8

func _apply_selected_animation(rect: TextureRect) -> void:
	if _active_tween:
		_active_tween.kill()

	# The saved coin is auto-selected straight after the grid builds, before layout
	# has sized the rect, so rect.size / 2 put the pivot off-centre and that coin
	# swelled lopsidedly (looking much bigger) until it was clicked and the pivot was
	# recomputed.
	rect.pivot_offset = COIN_SIZE / 2.0
	rect.modulate     = Color.WHITE

	var tween := create_tween()
	tween.set_loops()
	_active_tween = tween

	# The glow pulse and the sparkle stay.
	var spin := Spin3D.overlay_on(rect, rect.texture,
			SceneCache.cached_texture(COIN_FOLDER + "/" + COIN_BACK_IMAGE, "coin"))
	spin.spin_speed = SELECT_SPIN_SPEED
	tween.tween_property(rect, "modulate", Color.WHITE * 1.1, 0.2)
	tween.tween_property(rect, "modulate", Color.WHITE * 1.0, 0.2)


# ─── Save / Cancel ───────────────────────────────────────────────────────────

func _on_save_pressed() -> void:
	if selected_coin_rect == null:
		return

	var new_coin_name : String = selected_coin_rect.get_meta("coin_name", "")
	if new_coin_name == "":
		return

	# Read the full JSON, update only the coin field, then write it back
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("CoinCase: cannot read " + PLAYER_DATA_PATH)
		return
	var json_text := file.get_as_text()
	file.close()
	
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	
	var data = JSON.parse_string(json_text)
	if not data is Dictionary:
		push_error("CoinCase: player_data.json is malformed")
		return

	# Strip .webp to stay consistent with how player_data.json stores the value
	data["coin"] = new_coin_name.trim_suffix(".webp")

	if not GameState.write_text_atomic(PLAYER_DATA_PATH, JSON.stringify(data, "\t")):
		push_error("CoinCase: cannot write " + PLAYER_DATA_PATH)
		return

	saved_coin_name   = new_coin_name
	save_btn.disabled = true
	UIKit.style_button(save_btn, "primary")


func _on_cancel_pressed() -> void:
	if GameState.close_sub_menu(): return
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


# ─── Escape / zoom-key input ─────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if walkthrough_active:
		return
	# ── Hold-to-preview ──
	# Shift, not Space.
	if UIInput.is_zoom_start(event):
		zoom_held = true
		_refresh_hover_preview()
		return
	if UIInput.is_zoom_end(event):
		zoom_held = false
		_hide_zoom()
		return

	# UIInput: Escape, Backspace or pad B.
	if UIInput.is_cancel(event):
		if is_zoomed:
			zoom_held = false
			_hide_zoom()
			return
		if GameState.close_sub_menu(): return
		SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")
		return

	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		call_deferred("_check_click_miss")


func _refresh_hover_preview() -> void:
	var rect := _get_hovered_coin()
	if rect == zoomed_coin:
		return
	if rect == null:
		return   # gap between coins — hold the current preview rather than flashing it off
	_show_zoom(rect)


func _check_click_miss() -> void:
	if _last_clicked_rect == null:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	_last_clicked_rect = null


# ─── Coin zoom ───────────────────────────────────────────────────────────────

func _get_hovered_coin() -> TextureRect:
	var hovered = UIKit.pointer_control(self)   # focused coin on keys / pad, else the mouse's
	if hovered == null:
		return null
	var node = hovered
	for i in range(5):
		if node == null:
			return null
		if node.has_meta("coin_name") and node.get_meta("is_owned", false):
			return node as TextureRect
		node = node.get_parent()
	return null


func _show_zoom(rect: TextureRect) -> void:
	if rect.texture == null:
		return

	last_zoomed_coin = rect
	zoomed_coin      = rect

	# Rebuilding the CanvasLayer showed the bright coin grid through for a frame every time the hover
	# moved to another coin.
	if is_zoomed and zoom_image != null and is_instance_valid(zoom_image):
		_apply_zoom_texture(rect.texture)
		return

	is_zoomed = true

	zoom_overlay = CanvasLayer.new()
	zoom_overlay.layer = 150
	add_child(zoom_overlay)

	var backdrop := ColorRect.new()
	backdrop.color         = Color(0, 0, 0, 0.95)
	backdrop.anchor_right  = 1.0
	backdrop.anchor_bottom = 1.0
	# The backdrop must never absorb hover, or gui_get_hovered_control() would report it instead of
	# the coin grid underneath and the live preview could never follow the mouse.
	backdrop.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	zoom_overlay.add_child(backdrop)

	zoom_image = TextureRect.new()
	zoom_image.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	zoom_image.stretch_mode = TextureRect.STRETCH_SCALE
	zoom_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zoom_overlay.add_child(zoom_image)
	_apply_zoom_texture(rect.texture)


# Scale to 5× the grid cell size (100×100), capped so it fits on screen
func _apply_zoom_texture(tex: Texture2D) -> void:
	var tex_size  := tex.get_size()
	var target    := Vector2(500.0, 500.0)
	var s         := minf(target.x / tex_size.x, target.y / tex_size.y)
	var disp_size := Vector2(tex_size.x * s, tex_size.y * s)

	zoom_image.texture  = tex
	zoom_image.size     = disp_size
	zoom_image.position = Vector2((1920.0 - disp_size.x) / 2.0, (1080.0 - disp_size.y) / 2.0)


func _hide_zoom() -> void:
	if not is_zoomed:
		return
	is_zoomed   = false
	zoomed_coin = null
	zoom_image  = null
	if zoom_overlay != null:
		zoom_overlay.queue_free()
		zoom_overlay = null

# ─── Sparkle particles ───────────────────────────────────────────────────────

func _start_sparkle(target: TextureRect) -> void:
	if _active_particles:
		_active_particles.queue_free()

	var particles := CPUParticles2D.new()
	add_child(particles)
	_active_particles = particles

	particles.global_position      = target.global_position + target.size / 2.0
	particles.z_index              = 50
	particles.amount               = 20
	particles.lifetime             = 0.9
	particles.one_shot             = false
	particles.explosiveness        = 0.0
	particles.emitting             = true
	particles.emission_shape       = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = target.size / 2.0
	particles.direction            = Vector2(0, 0)
	particles.initial_velocity_min = 0.0
	particles.initial_velocity_max = 0.0
	particles.gravity              = Vector2(0, 0)
	particles.scale_amount_min     = 3.0
	particles.scale_amount_max     = 6.0

	var sparkle_colour := _get_coin_sparkle_colour(selected_coin_path)
	var bright         := sparkle_colour.lightened(1.0)

	var gradient := Gradient.new()
	gradient.set_color(0, Color(bright.r, bright.g, bright.b, 0.0))
	gradient.add_point(0.3, sparkle_colour)
	gradient.add_point(0.5, bright)
	gradient.set_color(3, Color(sparkle_colour.r, sparkle_colour.g, sparkle_colour.b, 0.0))
	particles.color_ramp = gradient


func _get_coin_sparkle_colour(coin_path: String) -> Color:
	var n := coin_path.to_lower()
	if " red"    in n: return Color(1.0, 0.2,  0.2)
	if " gold"   in n: return Color(1.0, 0.85, 0.2)
	if " silver" in n: return Color(0.85, 0.85, 0.9)
	if " blue"   in n: return Color(0.3,  0.5,  1.0)
	if " green"  in n: return Color(0.2,  0.9,  0.3)
	if " pink"   in n: return Color(1.0,  0.2,  0.7)
	if " purple" in n: return Color(0.55, 0.1,  1.0)
	if " black"  in n: return Color(0.0,  0.0,  0.0)
	if " brown"  in n: return Color(0.5,  0.3,  0.2)
	return Color(1.0, 1.0, 1.0)


# ============================================================
# ============================================================
# Olly's intro opens the coin case and "puts the coins in": each owned coin's tile is hidden, then the
# coin appears large and faint as if held up to the player's eyes, fades in, and shrinks fast down into
# its slot.

signal coins_built

## Every coin glides in at once (a beat apart), shrinking from WALK_COIN_START_SCALE and fading up
## as it settles, eased out - no hold, no snap - and nothing is selected afterwards (the selected
## pulse was too busy for the walkthrough).
const WALK_COIN_START_SCALE := 2.0
const WALK_COIN_TIME        := 0.8    # one coin's glide into its slot
const WALK_COIN_STAGGER     := 0.18   # the next coin sets off this long after the last

var walkthrough_active: bool = false


func walkthrough_place_coins(coin_files: Array) -> void:
	walkthrough_active = true
	get_viewport().gui_release_focus()
	var rects: Array = []
	for child in grid.get_children():
		if child is TextureRect and String(child.get_meta("coin_name", "")) in coin_files:
			child.modulate.a = 0.0
			rects.append(child)
	await get_tree().process_frame
	var last: Tween = null
	for n in rects.size():
		var rect: TextureRect = rects[n]
		var fly := TextureRect.new()
		fly.texture = rect.texture
		fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly.z_index = 300
		add_child(fly)
		fly.size = COIN_SIZE
		fly.pivot_offset = COIN_SIZE / 2.0
		fly.global_position = rect.global_position
		fly.scale = Vector2.ONE * WALK_COIN_START_SCALE
		fly.modulate = Color(0.8, 0.8, 0.8, 0.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_interval(WALK_COIN_STAGGER * n)
		tw.chain().tween_property(fly, "scale", Vector2.ONE, WALK_COIN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(fly, "modulate:a", 1.0, WALK_COIN_TIME * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func():
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
			rect.modulate = Color(0.8, 0.8, 0.8, 1.0)
			fly.queue_free())
		last = tw
	if last != null:
		await last.finished
	# walkthrough_active stays on: Olly closes this screen himself (the instance is freed with it).

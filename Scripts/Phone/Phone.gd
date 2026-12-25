class_name Phone
extends CanvasLayer

## The player's phone: a home screen of apps on the handset the world map and the video calls use.
##
## Every app is a PhoneApp drawn inside the handset's screen, except the map (WorldMap draws its own
## handset in the same spot), the Field Guide (a full screen) and the camera (the whole view).
## An app is one entry in APPS plus its script.

const LAYER := WorldMap.LAYER
const STATUS_H := 26.0
const HOME_COLUMNS := 3
const ICON_SIZE := 68.0
const ICON_LABEL_SIZE := 14
const GUIDE_SCENE := "res://Scenes/Main_Menu_Scenes/Field_Guide_Scene.tscn"
## The home screen's order. "needs" is a key item, "flag" a story flag; without them the app is hidden.
const APPS := [
	{"id": "map",      "name": "Map",         "needs": "Map"},
	{"id": "guide",    "name": "Field Guide"},
	{"id": "calls",    "name": "Calls"},
	{"id": "messages", "name": "Messages"},
	{"id": "music",    "name": "Music"},
	{"id": "camera",   "name": "Camera"},
	{"id": "games",    "name": "Games"},
	{"id": "uplink",   "name": "Uplink", "flag": PokemonStorage.FLAG},
	{"id": "dolls",    "name": "Dolls", "flag": Dolls.FLAG},
	{"id": "scan",     "name": "Scan", "flag": CardScan.FLAG},
	{"id": "swap",     "name": "Swap", "flag": SecondPlayer.HANDED_OVER},
]
const APP_SCRIPTS := {
	"calls":    "res://Scripts/Phone/Phone_Calls_App.gd",
	"messages": "res://Scripts/Phone/Phone_Messages_App.gd",
	"music":    "res://Scripts/Phone/Phone_Music_App.gd",
	"camera":   "res://Scripts/Phone/Phone_Camera_App.gd",
	"games":    "res://Scripts/Phone/Phone_Games_App.gd",
	"uplink":   "res://Scripts/Phone/Phone_Uplink_App.gd",
	"dolls":    "res://Scripts/Phone/Phone_Dolls_App.gd",
	"scan":     "res://Scripts/Phone/Phone_Scan_App.gd",
	"swap":     "res://Scripts/Phone/Phone_Swap_App.gd",
}

static var _open: Phone = null
## The app the home screen's cursor starts on: the last one used.
static var _last_app: String = "map"

var player: Node = null
var host: Node = null
var app: PhoneApp = null
var screen_size := Vector2.ZERO
## Set before put_away(): called once the phone has gone, instead of handing movement back.
var after_close: Callable = Callable()

var _dim: ColorRect = null
var _rig: Control = null
var _screen: Control = null
var _wallpaper: TextureRect = null
var _home: Control = null
var _hints: PanelContainer = null
var _close_x: Button = null
var _status: Control = null
var _rest_y := 0.0
var _ready_for_input := false
var _closing := false
var _icons: Dictionary = {}


static func is_open() -> bool:
	return _open != null and is_instance_valid(_open)


static func open(on_host: Node, for_player: Node) -> Phone:
	if is_open():
		return _open
	var p := Phone.new()
	p.host = on_host
	p.player = for_player
	_open = p
	on_host.add_child(p)
	return p


static func app_unlocked(id: String) -> bool:
	for a: Dictionary in APPS:
		if a["id"] == id:
			return (not a.has("needs") or GameState.has_item(a["needs"])) \
				and (not a.has("flag") or GameState.has_flag(a["flag"]))
	return false


func _ready() -> void:
	layer = LAYER
	if player != null and player.has_method("lock_movement"):
		player.lock_movement()
	MapManager.set_overworld_paused(true)
	_build()
	InputDevice.push_scope(self)
	InputDevice.set_ring_layer(LAYER + 1)
	InputDevice.device_changed.connect(_on_device_changed)
	_slide_in()


func _exit_tree() -> void:
	InputDevice.pop_scope(self)
	InputDevice.set_ring_layer()
	if _open == self:
		_open = null


# ============================================================
# BUILD
# ============================================================

func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, WorldMap.DIM_ALPHA)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.modulate.a = 0.0
	add_child(_dim)
	var corner := Control.new()
	corner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	_close_x = UIKit.add_close_x(corner, put_away)

	var art: Texture2D = load(WorldMap.PHONE_ART)
	var phone_size := art.get_size() * WorldMap.PHONE_SCALE
	var hole := PhoneCall._find_screen_rect(art)
	screen_size = hole.size * WorldMap.PHONE_SCALE
	_rest_y = (UIKit.screen_h() - phone_size.y) * 0.5
	_rig = Control.new()
	_rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.size = phone_size
	_rig.position = Vector2((UIKit.screen_w() - phone_size.x) * 0.5, UIKit.screen_h() + WorldMap.PHONE_OFFSCREEN_PAD)
	add_child(_rig)

	_screen = Control.new()
	_screen.clip_contents = true
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.position = hole.position * WorldMap.PHONE_SCALE
	_screen.size = screen_size
	_rig.add_child(_screen)

	_wallpaper = TextureRect.new()
	_wallpaper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wallpaper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_wallpaper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wallpaper.size = screen_size
	_screen.add_child(_wallpaper)
	refresh_wallpaper()

	_home = Control.new()
	_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.size = screen_size
	_screen.add_child(_home)
	_build_home()

	_status = Control.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.size = Vector2(screen_size.x, STATUS_H)
	_screen.add_child(_status)
	_fill_status()

	var frame := TextureRect.new()
	frame.texture = art
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size = phone_size
	_rig.add_child(frame)

	_hints = WorldMap._hint_panel()
	_hints.modulate.a = 0.0
	_hints.resized.connect(_place_hints)
	add_child(_hints)
	refresh_hints()


func _build_home() -> void:
	var shown := APPS.filter(func(a: Dictionary) -> bool: return app_unlocked(a["id"]))
	var cell := Vector2(screen_size.x / HOME_COLUMNS, 112.0)
	for i in shown.size():
		var a: Dictionary = shown[i]
		var icon := PhoneIcon.new()
		icon.app_id = a["id"]
		icon.badge = PhoneLog.unread() if a["id"] == "messages" else 0
		icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		icon.size = icon.custom_minimum_size
		icon.position = Vector2((i % HOME_COLUMNS) * cell.x + (cell.x - ICON_SIZE) * 0.5,
			STATUS_H + 14.0 + floori(float(i) / HOME_COLUMNS) * cell.y)
		icon.pressed.connect(open_app.bind(String(a["id"])))
		_home.add_child(icon)
		_icons[a["id"]] = icon
		var name_label := Label.new()
		UIKit.set_label(name_label, "small_label", a["name"], "field_fg", ICON_LABEL_SIZE)
		name_label.add_theme_color_override("font_color", Color.WHITE)
		name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.position = Vector2(icon.position.x - 20.0, icon.position.y + ICON_SIZE + 2.0)
		name_label.size = Vector2(ICON_SIZE + 40.0, 20.0)
		_home.add_child(name_label)


func _fill_status() -> void:
	var bar := ColorRect.new()
	bar.color = Color(0, 0, 0, 0.45)
	bar.size = _status.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_child(bar)
	var texts := {HORIZONTAL_ALIGNMENT_LEFT: "Day %d" % GameState.get_date(), HORIZONTAL_ALIGNMENT_RIGHT: clock_text()}
	if Travel.clock_hidden():
		texts = {HORIZONTAL_ALIGNMENT_LEFT: "", HORIZONTAL_ALIGNMENT_RIGHT: "--:--"}
	for side in texts:
		var l := Label.new()
		UIKit.set_label(l, "small_label", texts[side], "field_fg", 14)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.horizontal_alignment = side
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position.x = 10.0
		l.size = Vector2(screen_size.x - 20.0, STATUS_H)
		_status.add_child(l)


## "14:20", to the nearest ten minutes.
static func clock_text() -> String:
	var minutes: int = int(GameState.clock_hours() * 6.0) * 10
	@warning_ignore("integer_division")
	return "%02d:%02d" % [(minutes / 60) % 24, minutes % 60]


func refresh_wallpaper() -> void:
	var photo := PhonePhotos.wallpaper()
	if photo != null:
		_wallpaper.texture = photo
		return
	var grad := Gradient.new()
	grad.set_color(0, UITheme.col("btn_primary_top"))
	grad.set_color(1, UITheme.col("field").darkened(0.2))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0.3, 1.0)
	_wallpaper.texture = tex


# ============================================================
# HINTS
# ============================================================

func refresh_hints() -> void:
	var rows: Array = app.hints() if app != null else [["move", "Choose an app"], ["accept", "Open"]]
	rows = rows + [["back", "Back" if app != null else "Put the phone away"]]
	if app != null:
		rows.append(["map", "Put the phone away"])
	fill_hints(_hints, app.app_title() if app != null else "Phone", rows)
	_place_hints()


## A controls panel's title and its [key_name() key, what it does] rows.
static func fill_hints(panel: PanelContainer, title: String, rows: Array) -> void:
	for c in panel.get_children():
		panel.remove_child(c)
		c.queue_free()
	var grid := WorldMap._hint_grid(WorldMap._hint_body(panel, title))
	for r: Array in rows:
		var key := Label.new()
		UIKit.set_label(key, "small_label", key_name(r[0]), "accent", WorldMap.HINT_KEY_SIZE)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(key)
		grid.add_child(WorldMap._hint_text(String(r[1])))


## The name of a control on whatever the player is holding.
static func key_name(what: String) -> String:
	if InputDevice.using_pad():
		var fam: String = InputDevice.pad_family()
		var pad := {"move": "dpad", "accept": "a", "back": "b", "map": "view", "zoom_in": "rt", "zoom_out": "lt", "second": "x"}
		return WorldMap.ControllerDiagram.button_name(pad.get(what, what), fam)
	return {"move": "Arrows / Mouse", "accept": "Space / Click", "back": "Esc", "map": "M", "zoom_in": "Wheel up",
		"zoom_out": "Wheel down", "second": "X"}.get(what, what)


func _place_hints() -> void:
	_hints.size = Vector2.ZERO
	_hints.position = Vector2(_rig.position.x - WorldMap.HINT_GAP - _hints.size.x,
		_rest_y + (_rig.size.y - _hints.size.y) * 0.5)


func _on_device_changed(_device: int) -> void:
	if not _closing:
		refresh_hints()


# ============================================================
# OPEN / CLOSE
# ============================================================

func _slide_in() -> void:
	_rig.modulate.a = 0.0
	create_tween().tween_property(_dim, "modulate:a", 1.0, WorldMap.SLIDE_IN_TIME)
	create_tween().tween_property(_rig, "modulate:a", 1.0, WorldMap.SLIDE_IN_TIME * 0.6)
	create_tween().tween_property(_hints, "modulate:a", 1.0, WorldMap.SLIDE_IN_TIME * 2.0)
	var rise := create_tween()
	rise.tween_property(_rig, "position:y", _rest_y - WorldMap.PHONE_OVERSHOOT, WorldMap.SLIDE_IN_TIME * 0.78) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	rise.tween_property(_rig, "position:y", _rest_y, WorldMap.SLIDE_IN_TIME * 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished
	if _closing:
		return
	_ready_for_input = true
	_focus_home()


func put_away() -> void:
	if _closing:
		return
	_closing = true
	_ready_for_input = false
	if app != null:
		app.closing()
	if _rig.visible:
		create_tween().tween_property(_dim, "modulate:a", 0.0, WorldMap.SLIDE_OUT_TIME)
		create_tween().tween_property(_hints, "modulate:a", 0.0, WorldMap.SLIDE_OUT_TIME * 0.5)
		create_tween().tween_property(_rig, "modulate:a", 0.0, WorldMap.SLIDE_OUT_TIME)
		var leave := create_tween()
		leave.tween_property(_rig, "position:y", _rest_y - WorldMap.PHONE_OVERSHOOT, WorldMap.SLIDE_OUT_TIME * 0.25)
		leave.tween_property(_rig, "position:y", UIKit.screen_h() + WorldMap.PHONE_OFFSCREEN_PAD, WorldMap.SLIDE_OUT_TIME * 0.75) \
			.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
		await leave.finished
	release()


## Hands the world back at once: put_away() without the slide, and what WorldMap calls after its own.
func release() -> void:
	MapManager.set_overworld_paused(false)
	if after_close.is_valid():
		after_close.call()
	elif player != null and is_instance_valid(player) and player.has_method("unlock_movement"):
		player.unlock_movement()
	queue_free()


# ============================================================
# APPS
# ============================================================

func open_app(id: String) -> void:
	if not _ready_for_input or app != null:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_last_app = id
	match id:
		"map":
			show_handset(false)
			WorldMap.open(host, player, self)
		"guide":
			_open_guide()
		_:
			app = (load(APP_SCRIPTS[id]) as GDScript).new()
			app.phone = self
			app.position.y = STATUS_H
			app.size = screen_size - Vector2(0.0, STATUS_H)
			_screen.add_child(app)
			_screen.move_child(app, _home.get_index() + 1)
			_home.visible = false
			app.open()
			refresh_hints()
			app.focus_first()


## Back to the home screen from whatever is open.
func close_app() -> void:
	if app != null:
		app.closing()
		app.queue_free()
		app = null
	_home.visible = true
	if _icons.has("messages"):
		(_icons["messages"] as PhoneIcon).badge = PhoneLog.unread()
		(_icons["messages"] as PhoneIcon).queue_redraw()
	refresh_hints()
	_focus_home()


## Hides or shows the handset while something else (map, Field Guide, camera) has the screen.
func show_handset(on: bool) -> void:
	_rig.visible = on
	_hints.visible = on
	_close_x.visible = on
	_ready_for_input = on
	if on:
		_focus_home()


func fade_dim() -> void:
	create_tween().tween_property(_dim, "modulate:a", 0.0, WorldMap.SLIDE_OUT_TIME)


func hide_dim(hidden: bool) -> void:
	_dim.visible = not hidden


func _open_guide() -> void:
	if not host.has_method("open_submenu_overlay"):
		return
	visible = false
	_ready_for_input = false
	GameState.menu_overlay_host = host
	SoundManagerScript.hold_world_bgm = true
	host.open_submenu_overlay(GUIDE_SCENE)
	while is_inside_tree() and host.get("_submenu_canvas_layer") != null:
		await get_tree().process_frame
	SoundManagerScript.hold_world_bgm = false
	if not is_inside_tree():
		return
	if GameState.menu_overlay_host == host:
		GameState.menu_overlay_host = null
	await get_tree().process_frame   # the press that closed the guide must not reach the phone
	visible = true
	_ready_for_input = true
	_focus_home()


func _focus_home() -> void:
	if app != null or not UIKit.nav_active():
		return
	var icon: Control = _icons.get(_last_app, _icons.values()[0])
	icon.grab_focus()


# ============================================================
# INPUT
# ============================================================

func _input(event: InputEvent) -> void:
	if WorldMap.is_open() or not visible:
		return
	if not _ready_for_input:
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	if UIInput.is_world_map(event):
		get_viewport().set_input_as_handled()
		put_away()
		return
	if app != null and app.app_input(event):
		get_viewport().set_input_as_handled()
		return
	if UIInput.is_cancel(event) or UIInput.is_pause(event):
		get_viewport().set_input_as_handled()
		if app == null:
			put_away()
		elif not app.back():
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
			close_app()
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and not is_ancestor_of(focus):
		focus.release_focus()
		focus = null
	# Pressed here rather than by the button itself: the map's own Enter / Start handling runs first otherwise.
	if UIInput.is_accept(event):
		get_viewport().set_input_as_handled()
		if focus is BaseButton and not (focus as BaseButton).disabled:
			(focus as BaseButton).pressed.emit()
		return
	if UIInput.nav_direction(event) != Vector2i.ZERO:
		if focus == null:
			get_viewport().set_input_as_handled()
			if app != null:
				app.focus_first()
			else:
				_focus_home()
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()

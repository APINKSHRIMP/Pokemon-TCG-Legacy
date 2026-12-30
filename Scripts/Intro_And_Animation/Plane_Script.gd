extends Control
## THE FLIGHT to the EX League, the second player's first few minutes: the view from the window going by behind the wing,
## and whoever is in the next seat. Nobody waits to be answered: every line has its own time and nothing can be skipped.

const VIEW := preload("res://Image_Assets/Backgrounds_And_Borders/Plane_View.webp")
const CLOUDS := preload("res://Image_Assets/Backgrounds_And_Borders/Plane_Clouds.webp")
const WING := preload("res://Image_Assets/Backgrounds_And_Borders/Plane_Wing.webp")
const WILMA := "Pilot Wilma"
const LYSANDER := "Radio Commentator Lysander"
const LINES := [
	[WILMA, "Good morning, everybody. This is Wilma. I'm flying. If you look out of the window, that's the sea. It carries on like that."],
	[LYSANDER, "\"And they're OFF! And the plane's in the... sky!\" Sorry. I'm practising. I'm doing the commentary at the EX League. I've never done one before."],
	[LYSANDER, "Is it your first time as well? Do you know what the \"EX\" is for? I've asked everybody on the plane. It's only you left."],
	[LYSANDER, "\"Extra\"? \"Excellent\"? I thought it might be somebody's ex. I've been too scared to ask Scott."],
	[LYSANDER, "What's in the bag? Is that a KETTLE?"],
	["", "You packed in a hurry. It seemed important at the time."],
	[WILMA, "If you look out of the window again, that's the island. The big gold thing's the Elite Hall. The little man waving is Scott. He's been waving since we took off."],
	[LYSANDER, "\"And they're coming in to LAND! And the crowd goes...\" What does a crowd go?"],
]
## The world goes by from right to left, the clouds close by faster (px a second on a screen 1080 high).
const SPEED := 26.0
const CLOUD_SPEED := 78.0
const CLOUD_ZOOM := 1.5
const CLOUD_SINK := 0.3
const WING_SWAY := 4.0
const WING_TIME := 5.1
## How long a line stays: so much for each letter, and a moment to look out.
const LETTER_TIME := 0.062
const LINE_REST := 2.0
const BETWEEN := 0.7
const BOB := 7.0
const BOB_TIME := 3.4
const ZOOM := 1.08
const FADE := 1.2
const FRAME := Color("e9e6df")
const FRAME_DARK := Color("b9b4aa")
const FRAME_W := 86
const RIM_W := 10
const CORNER := 150

## Both are drawn so that their ends meet: two of each, one behind the other, go on for ever.
var _views: Array[TextureRect] = []
var _clouds: Array[TextureRect] = []
var _wing: TextureRect
var _cabin: Control
var _screen := Vector2.ZERO
var _box: DynamicMessageBox
var _black: ColorRect
var _hum: AudioStreamPlayer
var _time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in 2:
		_views.append(_layer(VIEW))
	for i in 2:
		_clouds.append(_layer(CLOUDS))
	_wing = _layer(WING)
	_cabin = _window()
	add_child(_cabin)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	add_child(_black)
	_fit()
	get_viewport().size_changed.connect(_fit)
	_hum = AudioStreamPlayer.new()
	_hum.stream = load(SoundManagerScript.BGM_OCEAN_CLOSE)
	_hum.bus = SoundManagerScript.SFX_BUS
	add_child(_hum)
	_hum.play()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_STARTING_MENU)
	_fly()


## Everything to the size of the screen, whatever that is.
func _fit() -> void:
	_screen = UIKit.screen_size()
	for one: Array in [[_views[0], ZOOM], [_views[1], ZOOM], [_wing, ZOOM], [_clouds[0], CLOUD_ZOOM], [_clouds[1], CLOUD_ZOOM]]:
		var rect: TextureRect = one[0]
		var by: float = _screen.y * float(one[1]) / VIEW.get_height()
		rect.size = rect.texture.get_size() * by
	_wing.position.x = _screen.x - _wing.size.x + WING_SWAY
	_cabin.size = _screen
	_cabin.queue_redraw()
	_black.size = _screen


func _layer(art: Texture2D) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## The wall of the cabin round a window with round corners. Its outer corners are round too, so they lie off the screen.
func _window() -> Control:
	var beyond := CORNER + FRAME_W
	var wall := StyleBoxFlat.new()
	wall.draw_center = false
	wall.border_color = FRAME
	wall.set_border_width_all(FRAME_W + beyond)
	wall.set_corner_radius_all(CORNER + FRAME_W + beyond)
	var rim := StyleBoxFlat.new()
	rim.draw_center = false
	rim.border_color = FRAME_DARK
	rim.set_border_width_all(RIM_W)
	rim.set_corner_radius_all(CORNER)
	var cabin := Control.new()
	cabin.mouse_filter = MOUSE_FILTER_IGNORE
	cabin.draw.connect(func() -> void:
		cabin.draw_style_box(wall, Rect2(Vector2.ZERO, cabin.size).grow(beyond))
		cabin.draw_style_box(rim, Rect2(Vector2.ZERO, cabin.size).grow(-FRAME_W)))
	return cabin


func _process(delta: float) -> void:
	_time += delta
	var by := _screen.y / 1080.0
	var bob := sin(_time / BOB_TIME * TAU) * BOB
	var top := -(_views[0].size.y - _screen.y) * 0.5
	_go_by(_views, SPEED * by, top + bob)
	_go_by(_clouds, CLOUD_SPEED * by, _screen.y - _clouds[0].size.y * (1.0 - CLOUD_SINK) + bob * 2.0)
	_wing.position.y = top + sin(_time / WING_TIME * TAU) * WING_SWAY


func _go_by(pair: Array[TextureRect], speed: float, y: float) -> void:
	var wide := pair[0].size.x
	for i in pair.size():
		pair[i].position = Vector2(i * wide - fposmod(_time * speed, wide), y)


func _fly() -> void:
	await _fade(0.0)
	for pair: Array in LINES:
		await _say(pair[0], pair[1])
	_box.visible = false
	await get_tree().create_timer(LINE_REST).timeout
	SoundManagerScript.fade_out_bgm(FADE)
	create_tween().tween_property(_hum, "volume_db", SoundManagerScript.BGM_SILENT_DB, FADE)
	await _fade(1.0)
	GameState.entering_from = ""
	GameState.arrive_at_marker = ExLeague.PLANE_MARKER
	SceneCache.change_scene(Travel.MAPS % ExLeague.AIRFIELD)


func _say(who: String, words: String) -> void:
	if _box != null:
		_box.queue_free()
	_box = MessageBoxHelper.build(138.0, -1, false)["root"]
	if who == "":
		_box.show_as_plain()
	else:
		var entry := CharacterSchedule.merge_constants({}, "npcs", who)
		_box.apply_theme(str(entry["message_colour"]))
		_box.set_name_pill(str(entry["friendly_name"]), str(entry["sprite"]))
		_box.set_voice(str(entry["sprite"]))
	_box.set_mode("ok")
	_box._set_caret_visible(false)
	add_child(_box)
	_box.set_body_text(words)
	_box.visible = true
	await get_tree().create_timer(words.length() * LETTER_TIME + LINE_REST).timeout
	_box.visible = false
	await get_tree().create_timer(BETWEEN).timeout


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "color:a", to, FADE)
	await tween.finished


func _input(event: InputEvent) -> void:
	if UIInput.is_advance(event) or UIInput.is_click(event) or event.is_action("ui_cancel"):
		get_viewport().set_input_as_handled()

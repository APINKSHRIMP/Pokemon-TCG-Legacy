extends Control
## THE FLIGHT to the EX League, the second player's first few minutes: the view from the window, and whoever is in the next seat.

const VIEW := preload("res://Image_Assets/Backgrounds_And_Borders/Plane_View.webp")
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
const DRIFT := 46.0
const DRIFT_TIME := 40.0
const BOB := 7.0
const BOB_TIME := 3.4
const ZOOM := 1.08
const FADE := 1.2
const FRAME := Color("e9e6df")
const FRAME_DARK := Color("b9b4aa")
const FRAME_W := 86
const RIM_W := 10
const CORNER := 150

var _view: TextureRect
var _box: DynamicMessageBox
var _black: ColorRect
var _hum: AudioStreamPlayer
var _time := 0.0
var _pressed := false
var _listening := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var screen := Vector2(UIKit.screen_w(), UIKit.screen_h())
	_view = TextureRect.new()
	_view.texture = VIEW
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_view.size = screen * ZOOM + Vector2(DRIFT, 0)
	add_child(_view)
	add_child(_window(screen))
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.size = screen
	add_child(_black)
	_hum = AudioStreamPlayer.new()
	_hum.stream = load(SoundManagerScript.BGM_OCEAN_CLOSE)
	_hum.bus = SoundManagerScript.SFX_BUS
	add_child(_hum)
	_hum.play()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_STARTING_MENU)
	_fly()


## The wall of the cabin round a window with round corners. Its outer corners are round too, so they lie off the screen.
func _window(screen: Vector2) -> Control:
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
	cabin.size = screen
	cabin.mouse_filter = MOUSE_FILTER_IGNORE
	cabin.draw.connect(func() -> void:
		cabin.draw_style_box(wall, Rect2(Vector2.ZERO, screen).grow(beyond))
		cabin.draw_style_box(rim, Rect2(Vector2.ZERO, screen).grow(-FRAME_W)))
	return cabin


func _process(delta: float) -> void:
	_time += delta
	_view.position = Vector2(-DRIFT * minf(_time / DRIFT_TIME, 1.0), -BOB - _view.size.y * (1.0 - 1.0 / ZOOM) * 0.5 + sin(_time / BOB_TIME * TAU) * BOB)


func _fly() -> void:
	await _fade(0.0)
	_listening = true
	for pair: Array in LINES:
		await _say(pair[0], pair[1])
	_listening = false
	_box.visible = false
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
	add_child(_box)
	_box.set_body_text(words)
	_box.visible = true
	_pressed = false
	while not _pressed:
		await get_tree().process_frame


func _fade(to: float) -> void:
	var tween := create_tween()
	tween.tween_property(_black, "color:a", to, FADE)
	await tween.finished


func _input(event: InputEvent) -> void:
	if not (UIInput.is_advance(event) or UIInput.is_click(event)):
		return
	get_viewport().set_input_as_handled()
	if _listening and _box != null and not _box.advance_consumed():
		_pressed = true

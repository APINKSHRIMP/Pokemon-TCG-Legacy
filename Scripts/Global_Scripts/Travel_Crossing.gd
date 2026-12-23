class_name TravelCrossing
extends CanvasLayer
## The few seconds between two places: the train running along the bridge across the sea (or the
## Sea Gallop on it), left to right for a trip out and right to left coming home. Sits on the root so
## the map can change behind it. Without its art it is a plain fade.

const TRAIN := "train"
const BOAT := "boat"
const ART := "res://Image_Assets/Map_Objects/Train/%s.webp"
const BACKDROP := "Sea_Backdrop"
const VEHICLES := {TRAIN: "Train", BOAT: "Sea_Gallop"}
const VEHICLE_Y := {TRAIN: 0.62, BOAT: 0.70}
const LATER := "*"
const LATER_TEXT := {TRAIN: "4 hours later...", BOAT: "1 hour later..."}
const LAYER := 120
const FADE_TIME := 0.5
const RIDE_TIME := 4.5
const PLAIN_TIME := 1.6
const SCROLL_SPEED := 420.0
const BOB_HEIGHT := {TRAIN: 1.5, BOAT: 7.0}
const BOB_TIME := {TRAIN: 0.12, BOAT: 0.9}
const FONT := "res://UI_Themes/Baloo2-ExtraBold.ttf"

var _kind := TRAIN
var _scene := ""
var _later := ""
var _homeward := false
var _sky: TextureRect = null
var _vehicle: Sprite2D = null
var _time := 0.0
var _vehicle_y := 0.0


## `later`: the words on the black screen (LATER = how long the trip took).
static func play(kind: String, scene_path: String, later: String = LATER) -> void:
	var crossing := TravelCrossing.new()
	crossing._kind = kind
	crossing._scene = scene_path
	crossing._later = LATER_TEXT[kind] if later == LATER else later
	crossing._homeward = scene_path.get_file().get_basename() in [Travel.HARBOUR_STATION, "Celeste_Harbour"]
	crossing.layer = LAYER
	(Engine.get_main_loop() as SceneTree).root.add_child(crossing)
	crossing._run()


func _run() -> void:
	MapManager.cutscene_active = true
	if MapManager._player != null and is_instance_valid(MapManager._player):
		MapManager._player.lock_movement()
	SoundManagerScript.fade_out_bgm(FADE_TIME)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	await _fade(black, 1.0)
	var picture := _build_picture()
	if picture != null:
		move_child(picture, 0)
		await _fade(black, 0.0)
		await get_tree().create_timer(RIDE_TIME).timeout
		await _fade(black, 1.0)
		picture.queue_free()
	elif _later != "":
		await _say_later(black)
	MapManager.cutscene_active = false
	SceneCache.change_scene(_scene)
	await get_tree().create_timer(FADE_TIME).timeout
	await _fade(black, 0.0)
	queue_free()


func _fade(sheet: ColorRect, to: float) -> void:
	var tween := create_tween()
	tween.tween_property(sheet, "color:a", to, FADE_TIME)
	await tween.finished


func _build_picture() -> Control:
	var back_path := ART % BACKDROP
	var vehicle_path: String = ART % VEHICLES[_kind]
	if not ResourceLoader.exists(back_path) or not ResourceLoader.exists(vehicle_path):
		return null
	var screen := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	add_child(root)
	_sky = TextureRect.new()
	_sky.texture = load(back_path)
	_sky.stretch_mode = TextureRect.STRETCH_TILE
	_sky.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var zoom := screen.y / _sky.texture.get_height()
	_sky.scale = Vector2(zoom, zoom)
	_sky.size = Vector2(ceilf(screen.x / zoom) + _sky.texture.get_width() * 2.0, _sky.texture.get_height())
	root.add_child(_sky)
	_vehicle = Sprite2D.new()
	_vehicle.texture = load(vehicle_path)
	_vehicle.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vehicle.scale = Vector2(zoom, zoom)
	_vehicle.flip_h = _homeward
	_vehicle_y = screen.y * VEHICLE_Y[_kind]
	var half := _vehicle.texture.get_width() * zoom * 0.5
	_vehicle.position = Vector2(screen.x + half if _homeward else -half, _vehicle_y)
	root.add_child(_vehicle)
	var tween := _vehicle.create_tween()
	tween.tween_property(_vehicle, "position:x", -half if _homeward else screen.x + half, RIDE_TIME + FADE_TIME * 2.0)
	return root


func _process(delta: float) -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		return
	_time += delta
	var width := _sky.texture.get_width() * _sky.scale.x
	var moved := fmod(_time * SCROLL_SPEED, width)
	_sky.position.x = moved - width if _homeward else -moved
	_vehicle.position.y = _vehicle_y + sin(_time / BOB_TIME[_kind] * TAU) * BOB_HEIGHT[_kind]


func _say_later(black: ColorRect) -> void:
	var label := Label.new()
	label.text = _later
	label.add_theme_font_override("font", load(FONT))
	label.add_theme_font_size_override("font_size", 24)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.modulate.a = 0.0
	black.add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, FADE_TIME)
	tween.tween_interval(PLAIN_TIME)
	tween.tween_property(label, "modulate:a", 0.0, FADE_TIME)
	await tween.finished
	label.queue_free()

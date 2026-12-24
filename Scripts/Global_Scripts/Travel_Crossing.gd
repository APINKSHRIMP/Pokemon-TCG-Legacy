class_name TravelCrossing
extends CanvasLayer
## The few seconds between two places: the train running along the bridge across the sea (or the
## Sea Gallop on it), left to right for a trip out and right to left coming home, while the light turns
## from the hour it leaves at to the hour it gets in. Sits on the root so the map can change behind it.

const TRAIN := "train"
const BOAT := "boat"
const ART := "res://Image_Assets/Map_Objects/Train/%s.webp"
const BACKDROP := "Sea_Backdrop"
## The backdrop's rows, from and to, and how fast they go by (its px a second): the clouds, the islands, then the sea
## in its own stripes, each nearer than the last.
const BANDS := [[0, 190, 10.0], [190, 256, 30.0], [256, 304, 55.0], [304, 352, 90.0], [352, 396, 140.0],
		[396, 448, 200.0], [448, 496, 280.0], [496, 540, 380.0]]
const BRIDGE := "Bridge"
const BRIDGE_ROW := 396.0
const BRIDGE_SPEED := 420.0
const VEHICLES := {TRAIN: "Train", BOAT: "Sea_Gallop"}
const VEHICLE_Y := {TRAIN: 0.62, BOAT: 0.70}
const SOUNDS := {TRAIN: "res://Audio/SFX/TrainWheels.ogg", BOAT: SoundManagerScript.BGM_OCEAN_CLOSE}
const LAYER := 120
const FADE_TIME := 0.5
const RIDE_TIME := 4.5
const BOB_HEIGHT := {TRAIN: 1.5, BOAT: 7.0}
const BOB_TIME := {TRAIN: 0.12, BOAT: 0.9}

var _kind := TRAIN
var _scene := ""
var _leaves := 12.0
var _arrives := 12.0
var _homeward := false
var _strips: Array[PassingScenery] = []
var _vehicle: PassingScenery = null
var _sound: AudioStreamPlayer = null
var _time := 0.0
var _vehicle_y := 0.0
var _width := 0.0


static func play(kind: String, scene_path: String, leaves: float, arrives: float) -> void:
	var crossing := TravelCrossing.new()
	crossing._kind = kind
	crossing._scene = scene_path
	crossing._leaves = leaves
	crossing._arrives = arrives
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
	move_child(picture, 0)
	_play_sound()
	await _fade(black, 0.0)
	await get_tree().create_timer(RIDE_TIME).timeout
	create_tween().tween_property(_sound, "volume_db", SoundManagerScript.BGM_SILENT_DB, FADE_TIME * 2.0)
	await _fade(black, 1.0)
	picture.queue_free()
	MapManager.cutscene_active = false
	SceneCache.change_scene(_scene)
	await get_tree().create_timer(FADE_TIME).timeout
	await _fade(black, 0.0)
	queue_free()


func _fade(sheet: ColorRect, to: float) -> void:
	var tween := create_tween()
	tween.tween_property(sheet, "color:a", to, FADE_TIME)
	await tween.finished


func _play_sound() -> void:
	_sound = AudioStreamPlayer.new()
	_sound.stream = load(SOUNDS[_kind])
	_sound.bus = SoundManagerScript.SFX_BUS
	add_child(_sound)
	_sound.play()


func _build_picture() -> Control:
	var screen := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	add_child(root)
	for band: Array in BANDS:
		var rows := _add_strip(root, BACKDROP, band[2])
		rows.region_rect.position.y = band[0]
		rows.region_rect.size.y = band[1] - band[0]
		rows.position.y = band[0]
	var zoom := screen.y / _strips[0].texture.get_height()
	_width = ceilf(screen.x / zoom)
	if _kind == TRAIN:
		_add_strip(root, BRIDGE, BRIDGE_SPEED).position.y = BRIDGE_ROW
	for strip in _strips:
		strip.position.y *= zoom
	_vehicle = PassingScenery.open(ART % VEHICLES[_kind])
	_vehicle.centered = true
	_vehicle.flip_h = _homeward
	_vehicle_y = screen.y * VEHICLE_Y[_kind]
	var half := _vehicle.texture.get_width() * zoom * 0.5
	_vehicle.position = Vector2(screen.x + half if _homeward else -half, _vehicle_y)
	root.add_child(_vehicle)
	for picture: Sprite2D in root.get_children():
		picture.scale = Vector2(zoom, zoom)
	var tween := _vehicle.create_tween()
	tween.tween_property(_vehicle, "position:x", -half if _homeward else screen.x + half, RIDE_TIME + FADE_TIME * 2.0)
	_process(0.0)
	return root


func _add_strip(root: Control, picture: String, speed: float) -> PassingScenery:
	var strip := PassingScenery.open(ART % picture, speed)
	root.add_child(strip)
	_strips.append(strip)
	return strip


func _process(delta: float) -> void:
	if _vehicle == null or not is_instance_valid(_vehicle):
		return
	_time += delta
	var hours := lerpf(_leaves, _arrives, clampf(_time / (RIDE_TIME + FADE_TIME * 2.0), 0.0, 1.0))
	for strip in _strips:
		strip.show_from((-_time if _homeward else _time) * strip.speed, _width)
		strip.show_hour(hours)
	_vehicle.show_hour(hours)
	_vehicle.position.y = _vehicle_y + sin(_time / BOB_TIME[_kind] * TAU) * BOB_HEIGHT[_kind]

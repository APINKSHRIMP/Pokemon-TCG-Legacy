class_name TravelCrossing
extends CanvasLayer
## The few seconds between two places, while the light turns from the hour it leaves at to the hour it gets in.
## The train on its bridge runs to the left towards Port Silver, whose station the line enters from the right, and
## to the right away from it. The Sea Gallop goes left to right for a trip out and right to left coming home. The cable car goes up or down Goldridge's mountain instead.
## Sits on the root so the map can change behind it.

const TRAIN := "train"
const BOAT := "boat"
const CABLE := "cable"
const PLANE := "plane"
const ART := "res://Image_Assets/Map_Objects/Train/%s.webp"
const BACKDROP := "Sea_Backdrop"
## The backdrop's rows, from and to, and how fast they go by (its px a second): the clouds, the islands, then the sea
## in its own stripes, each nearer than the last.
const BANDS := [[0, 190, 10.0], [190, 256, 30.0], [256, 304, 55.0], [304, 352, 90.0], [352, 396, 140.0],
		[396, 448, 200.0], [448, 496, 280.0], [496, 540, 380.0]]
const BRIDGE := "Bridge"
const BRIDGE_ROW := 396.0
const BRIDGE_SPEED := 420.0
const VEHICLES := {TRAIN: "Train", BOAT: "Sea_Gallop", CABLE: "Cable_Car", PLANE: "Plane"}
const VEHICLE_Y := {TRAIN: 0.62, BOAT: 0.70, CABLE: 0.52, PLANE: 0.30}
const SOUNDS := {TRAIN: "res://Audio/SFX/TrainWheels.ogg", BOAT: SoundManagerScript.BGM_OCEAN_CLOSE, CABLE: "res://Audio/SFX/TrainWheels.ogg", PLANE: SoundManagerScript.BGM_OCEAN_CLOSE}
const LAYER := 120
const FADE_TIME := 0.5
const RIDE_TIME := 4.5
## A ride taken every day.
const QUICK_FADE_TIME := 0.18
const QUICK_RIDE_TIME := 1.25
const BOB_HEIGHT := {TRAIN: 1.5, BOAT: 7.0, CABLE: 2.5, PLANE: 5.0}
const BOB_TIME := {TRAIN: 0.12, BOAT: 0.9, CABLE: 1.7, PLANE: 1.6}
const MOUNTAIN := "Mountain"
## Each station's row on the mountain, and how many rows of it fill the screen.
const STATIONS := {Goldridge.RIDGE: 580.0, Goldridge.HARBOUR: 3850.0}
const ROWS_SHOWN := 560.0
const ROPE_COLOUR := Color("20242c")
const CABIN_SIZE := 0.6

var _kind := TRAIN
var _scene := ""
var _leaves := 12.0
var _arrives := 12.0
var _leftward := false
var _fade_time := FADE_TIME
var _ride_time := RIDE_TIME
var _strips: Array[PassingScenery] = []
var _vehicle: PassingScenery = null
var _sound: AudioStreamPlayer = null
var _time := 0.0
var _vehicle_y := 0.0
var _width := 0.0
var _climb := [0.0, 0.0]
var _mountain: PassingScenery = null

static var _next_climb := [0.0, 0.0]


## The levels the next cable car goes between.
static func climb(from_map: String, to_map: String) -> void:
	_next_climb = [STATIONS[from_map], STATIONS[to_map]]


static func play(kind: String, scene_path: String, leaves: float, arrives: float, quick: bool = false) -> void:
	var crossing := TravelCrossing.new()
	crossing._kind = kind
	crossing._scene = scene_path
	crossing._leaves = leaves
	crossing._arrives = arrives
	crossing._leftward = _goes_left(kind, scene_path.get_file().get_basename())
	crossing._climb = _next_climb
	if quick:
		crossing._fade_time = QUICK_FADE_TIME
		crossing._ride_time = QUICK_RIDE_TIME
	crossing.layer = LAYER
	(Engine.get_main_loop() as SceneTree).root.add_child(crossing)
	crossing._run()


static func _goes_left(kind: String, to_map: String) -> bool:
	if kind == TRAIN:
		return to_map == Travel.SILVER_STATION
	return int(Travel.DISTANCE.get(to_map, 0)) < int(Travel.DISTANCE.get(MapManager.get_map_data(), 0))


func _run() -> void:
	MapManager.cutscene_active = true
	if MapManager._player != null and is_instance_valid(MapManager._player):
		MapManager._player.lock_movement()
	SoundManagerScript.fade_out_bgm(_fade_time)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	await _fade(black, 1.0)
	var picture := _build_mountain() if _kind == CABLE else _build_picture()
	move_child(picture, 0)
	_play_sound()
	await _fade(black, 0.0)
	await get_tree().create_timer(_ride_time).timeout
	create_tween().tween_property(_sound, "volume_db", SoundManagerScript.BGM_SILENT_DB, _fade_time * 2.0)
	await _fade(black, 1.0)
	picture.queue_free()
	MapManager.cutscene_active = false
	SceneCache.change_scene(_scene)
	await get_tree().create_timer(_fade_time).timeout
	await _fade(black, 0.0)
	queue_free()


func _fade(sheet: ColorRect, to: float) -> void:
	var tween := create_tween()
	tween.tween_property(sheet, "color:a", to, _fade_time)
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
	_vehicle.flip_h = _leftward
	_vehicle_y = screen.y * VEHICLE_Y[_kind]
	var half := _vehicle.texture.get_width() * zoom * 0.5
	_vehicle.position = Vector2(screen.x + half if _leftward else -half, _vehicle_y)
	root.add_child(_vehicle)
	for picture: Sprite2D in root.get_children():
		picture.scale = Vector2(zoom, zoom)
	var tween := _vehicle.create_tween()
	tween.tween_property(_vehicle, "position:x", -half if _leftward else screen.x + half, _ride_time + _fade_time * 2.0)
	_process(0.0)
	return root


## The mountain slides past behind the cabin, which hangs still on its rope.
func _build_mountain() -> Control:
	var screen := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	add_child(root)
	_mountain = PassingScenery.open(ART % MOUNTAIN)
	var zoom := maxf(screen.y / ROWS_SHOWN, screen.x / _mountain.texture.get_width())
	_mountain.scale = Vector2(zoom, zoom)
	root.add_child(_mountain)
	_width = screen.y / zoom
	_vehicle_y = screen.y * VEHICLE_Y[CABLE]
	var rope := ColorRect.new()
	rope.color = ROPE_COLOUR
	rope.size = Vector2(zoom * 2.0, screen.y)
	rope.position = Vector2((screen.x - rope.size.x) * 0.5, 0)
	root.add_child(rope)
	_vehicle = PassingScenery.open(ART % VEHICLES[CABLE])
	_vehicle.centered = true
	_vehicle.scale = Vector2(zoom, zoom) * CABIN_SIZE
	_vehicle.position = Vector2(screen.x * 0.5, _vehicle_y)
	root.add_child(_vehicle)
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
	var part := clampf(_time / (_ride_time + _fade_time * 2.0), 0.0, 1.0)
	var hours := lerpf(_leaves, _arrives, part)
	if _mountain != null and is_instance_valid(_mountain):
		var tall := float(_mountain.texture.get_height())
		var row := lerpf(_climb[0], _climb[1], smoothstep(0.0, 1.0, part)) - _width * 0.5
		_mountain.region_rect = Rect2(0, clampf(row, 0.0, tall - _width), _mountain.texture.get_width(), _width)
		_mountain.show_hour(hours)
	for strip in _strips:
		strip.show_from((-_time if _leftward else _time) * strip.speed, _width)
		strip.show_hour(hours)
	_vehicle.show_hour(hours)
	_vehicle.position.y = _vehicle_y + sin(_time / BOB_TIME[_kind] * TAU) * BOB_HEIGHT[_kind]

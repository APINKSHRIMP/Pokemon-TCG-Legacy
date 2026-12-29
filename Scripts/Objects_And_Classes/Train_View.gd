class_name TrainView
extends Node2D
## THE VIEW FROM A MOVING TRAIN. Strips of scenery (STRIPS, as tall as the wall with the windows in it) run
## behind the see-through glass of the map's Ground layer, the near ones fast and the far ones slowly, at an
## hour of their own. The train runs to the left, as it does out of Celeste Harbour. A journey goes: the open sea, land_ahead(), town_ahead(), slow_to(), stop_at_station(),
## open_door(). A strip with a "_Open_Lights.png" beside it lights up after dark.

signal stopped

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const WHEELS := preload("res://Audio/SFX/TrainWheels.ogg")
const BRAKES := preload("res://Audio/SFX/TrainBrakes.ogg")
const STRIPS := "res://Image_Assets/Map_Objects/Train_View/%s.png"
## Far to near, map px a second at full speed.
const SPEEDS := {"Sky": 4.0, "Sea": 14.0, "Shore": 60.0, "City": 60.0, "Near": 420.0, "Station": 420.0}
const SMEARED := ["Near", "Station"]
## The sea from this row down runs faster the closer it is; everything sailing on it is above.
const CLOSE_WATER_ROW := 42.0
const CLOSE_WATER_SPEED := 420.0
const LAND_RISES := 26.0
const LAND_TIME := 14.0
## The px of the platform that ends up in the middle of the carriage: between the two words of its sign.
const STATION_MIDDLE := 509.5
const HOUR_EASE := 2.5
const HOUR_STEP := 0.01
const SWAY := 0.35
const SWAY_SPEED := 5.0
const WHEEL_PITCH := Vector2(0.55, 1.0)
const WHEEL_DB := Vector2(-16.0, 0.0)
const BRAKE_TIME := 5.3   ## how long into its sound the train stands still
const DOOR := Vector2(18.0, 50.0)
const DOOR_TIME := 0.7

## 1 = full speed.
var pace := 1.0

var _map: Node2D = null
var _strips := {}
var _width := 0.0
## Seconds travelled, counted at full speed.
var _run := 0.0
var _seen_run := 0.0
var _speed := 1.0
var _land_run := INF
var _land_up := 0.0
var _city_run := INF
var _station_run := INF
var _braking := false
var _hours := 12.0
var _goal := 12.0
var _shown_hours := -1.0
var _wheels: AudioStreamPlayer = null


static func open(map: Node2D, hours: float) -> TrainView:
	var view := TrainView.new()
	view._map = map
	view._hours = hours
	view._goal = hours
	map.add_child(view)
	return view


func _ready() -> void:
	var ground := _map.find_child("Ground", true, false) as TileMapLayer
	z_index = ground.z_index - 1
	_width = ground.get_used_rect().size.x * ground.tile_set.tile_size.x
	for strip: String in SPEEDS:
		var picture := PassingScenery.open(STRIPS % strip, SPEEDS[strip])
		picture.look("starts", strip == "Station")
		picture.look("ends", strip in ["City", "Station"])
		add_child(picture)
		_strips[strip] = picture
	_strips["Sea"].look("near_from", CLOSE_WATER_ROW)
	_wheels = AudioStreamPlayer.new()
	_wheels.stream = WHEELS
	_wheels.bus = SoundManagerScript.SFX_BUS
	add_child(_wheels)
	_wheels.play()
	_show_strips(0.0)
	_show_hour()


## The clock runs on to `hours`, softly.
func clock_to(hours: float) -> void:
	_goal = maxf(_goal, hours)


func land_ahead() -> void:
	if _land_run == INF:
		_land_run = _run


func town_ahead() -> void:
	if _city_run == INF:
		_city_run = _run


func moving() -> bool:
	return pace > 0.0


func slow_to(share: float, seconds: float) -> void:
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "pace", share, seconds)
	await tween.finished


## Brakes evenly until the platform stands outside, in `seconds` or as long as it needs to come into sight.
func stop_at_station(seconds: float) -> void:
	var way: float = (_width * 0.5 + _strips["Station"].texture.get_width() - STATION_MIDDLE) / float(SPEEDS["Station"])
	seconds = maxf(seconds, way * 2.0 / pace)
	var from := _run
	var length := pace * seconds * 0.5
	_station_run = from + length
	_braking = true
	var tween := create_tween()
	tween.tween_property(self, "_run", _station_run, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var squeal := create_tween()
	squeal.tween_interval(maxf(seconds - BRAKE_TIME, 0.0))
	squeal.tween_callback(SoundManagerScript.play_sfx.bind(BRAKES))
	await tween.finished
	pace = 0.0
	_braking = false
	stopped.emit()


## The door with its middle at this point of the map slides open, and the platform shows behind it.
func open_door(middle: Vector2) -> void:
	var gap := Control.new()
	gap.clip_contents = true
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.z_index = 2
	gap.position = middle - DOOR * 0.5
	gap.size = Vector2(0.0, DOOR.y)
	add_child(gap)
	for picture: PassingScenery in _strips.values():
		if picture.visible:
			var seen := picture.duplicate() as PassingScenery
			seen.position -= gap.position
			gap.add_child(seen)
	gap.create_tween().set_trans(Tween.TRANS_SINE).tween_property(gap, "size:x", DOOR.x, DOOR_TIME)


func _process(delta: float) -> void:
	if not _braking:
		_run += pace * delta
	_speed = (_run - _seen_run) / maxf(delta, 0.0001)
	_seen_run = _run
	if _land_run != INF:
		_land_up = minf(_land_up + delta * _speed / LAND_TIME, 1.0)
	_show_strips(delta)
	_wheels.pitch_scale = lerpf(WHEEL_PITCH.x, WHEEL_PITCH.y, _speed)
	_wheels.volume_db = lerpf(WHEEL_DB.x, WHEEL_DB.y, sqrt(_speed)) if _speed > 0.02 else SoundManagerScript.BGM_SILENT_DB
	_hours = lerpf(_hours, _goal, 1.0 - exp(-delta / HOUR_EASE))
	if absf(_hours - _shown_hours) > HOUR_STEP:
		_show_hour()


func _show_strips(delta: float) -> void:
	position.y = sin(_run * SWAY_SPEED) * SWAY * _speed
	for strip: String in _strips:
		var picture: PassingScenery = _strips[strip]
		var from := -_run * picture.speed
		var width := _width
		match strip:
			"Shore":
				picture.visible = _land_run != INF
				picture.position.y = LAND_RISES * (1.0 - smoothstep(0.0, 1.0, _land_up))
			"City":
				picture.visible = _city_run != INF
				from = picture.texture.get_width() - (_run - _city_run) * picture.speed if picture.visible else 0.0
			"Near":
				var edge := maxf(_platform_edge(), 0.0)
				picture.position.x = edge
				from += edge
				width = _width - edge
				picture.visible = width > 0.0
			"Station":
				picture.visible = _station_run != INF
				from = picture.texture.get_width() - _platform_edge()
			"Sea":
				picture.look("near_run", -_run * CLOSE_WATER_SPEED)
		picture.show_from(from, width)
		if strip in SMEARED:
			picture.look("smear", picture.speed * _speed * delta)


## Where the platform ends, from the left of the map: it comes in from there once the train brakes.
func _platform_edge() -> float:
	if _station_run == INF:
		return 0.0
	var picture: PassingScenery = _strips["Station"]
	return _width * 0.5 + picture.texture.get_width() - STATION_MIDDLE - (_station_run - _run) * picture.speed


func _show_hour() -> void:
	_shown_hours = _hours
	for strip: String in _strips:
		_strips[strip].show_hour(_hours, strip == "Station")
	TimeOfDayGrade.apply_clock(_hours, GameState.clock_slot_at(_hours), true)
	TimeOfDayGrade.style_lights(_map, _hours)

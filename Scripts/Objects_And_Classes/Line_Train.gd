extends Control

## A railway line with a train on it now and then: it rolls in, brakes softly, stands for a while and pulls away.
## Nothing shows beyond the two ends of the rails. The timetable carries on while the player is indoors, no train
## sets off at Bedtime or into a cutscene, and it is only heard close by.
##
## Used via preload (no class_name):
##   LineTrain.run(rails, body, box, stop, Vector2(left, right), [LineTrain.LEFTWARD, LineTrain.RIGHTWARD], map_name)
##   rails   a node the line goes under, as its topmost child        body   the train itself, stood on the rails there
##   box     the room it takes up, seen from `rails`                 stop   how far from there it halts
##   ends    where the rails begin and end, in x
## A terminus has the one way [1, 1] (in from the right, out to the right) or [-1, -1].
##   LineTrain.just_in(map_name, way)   somebody has just got off there: the train still stands at the platform

## The side it comes in from and the side it leaves by: -1 left, 1 right.
const LEFTWARD := [1, -1]
const RIGHTWARD := [-1, 1]

const SPEED := 420.0
const BRAKING := 1100.0         ## px from full speed to a halt, and back up to it
const SOFTNESS := 2.5           ## above 1: the last of the braking is the gentlest
const STANDS := Vector2(12.0, 17.0)
const GAP := Vector2(130.0, 290.0)
const FIRST_GAP := Vector2(25.0, 160.0)
const HOLD_BACK := Vector2(6.0, 20.0)   ## after something a train had to wait for
const ALREADY_STOOD := 7.0
const NIGHT := "Bedtime"

const GROUP := "map_ambience"
const HEARD := 620.0
const WHEELS := "res://Audio/SFX/TrainWheels.ogg"
const BRAKES := "res://Audio/SFX/TrainBrakes.ogg"
const DOORS := "res://Audio/SFX/TrainDoors.ogg"
const WHEELS_DB := -13.0
const BRAKES_DB := -20.0
const DOORS_DB := -16.0
const SLOW_PITCH := 0.72
const HUSH := 1.6               ## how fast it goes quiet for a cutscene, and comes back

## map -> {"due", "stands", "way"}: the train that is on the line or comes next, by _clock.
static var _trips := {}
static var _clock := 0.0
static var _left_at := -1

var _line := ""
var _body: Node2D = null
var _box := Rect2()             ## the train at its stop, seen from the line
var _home := 0.0
var _ends := Vector2.ZERO
var _ways := []
var _wheels: AudioStreamPlayer2D = null
var _voice: AudioStreamPlayer2D = null
var _level := 1.0
var _silence_rate := 0.0
var _last := 0.0


static func run(rails: Node2D, body: Node2D, box: Rect2, stop: float, ends: Vector2, ways: Array, line: String) -> Control:
	var train: Control = load("res://Scripts/Objects_And_Classes/Line_Train.gd").new()
	train._line = line
	train._body = body
	train._ends = ends
	train._ways = ways
	train.clip_contents = true
	train.mouse_filter = Control.MOUSE_FILTER_IGNORE
	train.z_index = body.z_index
	train.position = Vector2(ends.x, box.position.y)
	train.size = Vector2(ends.y - ends.x, box.size.y)
	train._box = Rect2(Vector2(box.position.x + stop - ends.x, 0.0), box.size)
	body.get_parent().remove_child(body)
	body.position -= train.position
	body.z_index = 0
	train._home = body.position.x + stop
	train.add_child(body)
	rails.add_child(train)
	return train


static func just_in(line: String, way: Array) -> void:
	_trips[line] = {"in": true, "way": way}


func _ready() -> void:
	add_to_group(GROUP)
	if _left_at >= 0:
		_clock += (Time.get_ticks_msec() - _left_at) / 1000.0
	_wheels = _speaker(WHEELS_DB)
	var turning: AudioStream = load(WHEELS).duplicate()
	turning.loop = true
	_wheels.stream = turning
	_voice = _speaker(DOORS_DB)
	var trip: Dictionary = _trips.get(_line, {})
	if trip.has("in"):
		_trips[_line] = _trip(_clock - _coming_in(trip["way"]) - ALREADY_STOOD, trip["way"])
	elif trip.is_empty() or _clock > _gone(trip):
		_trips[_line] = _trip(_clock + randf_range(FIRST_GAP.x, FIRST_GAP.y))
	_last = _clock
	_show_train()


func _exit_tree() -> void:
	_left_at = Time.get_ticks_msec()


func _speaker(db: float) -> AudioStreamPlayer2D:
	var speaker := AudioStreamPlayer2D.new()
	speaker.bus = SoundManagerScript.SFX_BUS
	speaker.volume_db = db
	speaker.max_distance = HEARD
	speaker.position.y = _box.get_center().y
	add_child(speaker)
	return speaker


func _trip(due: float, way: Array = _ways.pick_random()) -> Dictionary:
	return {"due": due, "stands": randf_range(STANDS.x, STANDS.y), "way": way}


# ============================================================
# THE TIMETABLE
# ============================================================

## From out of sight beyond the rails on `side` to the stop, and the seconds that takes.
func _run_in(side: int) -> float:
	return _box.end.x if side < 0 else size.x - _box.position.x


func _run_time(side: int) -> float:
	return (_run_in(side) - BRAKING) / SPEED + BRAKING * SOFTNESS / SPEED


func _coming_in(way: Array) -> float:
	return _run_time(way[0])


func _gone(trip: Dictionary) -> float:
	return trip["due"] + _coming_in(trip["way"]) + trip["stands"] + _run_time(trip["way"][1])


## How far from the stop a train is `left` seconds before it halts there.
func _distance(left: float) -> float:
	var brakes := BRAKING * SOFTNESS / SPEED
	return BRAKING * pow(left / brakes, SOFTNESS) if left < brakes else BRAKING + (left - brakes) * SPEED


func _process(delta: float) -> void:
	_wheels.stream_paused = MapManager.overworld_paused
	_voice.stream_paused = MapManager.overworld_paused
	if MapManager.overworld_paused:
		return
	_last = _clock
	_clock += delta
	var trip: Dictionary = _trips[_line]
	if _clock >= trip["due"] and _last < trip["due"] and not _may_set_off():
		trip["due"] = _clock + randf_range(HOLD_BACK.x, HOLD_BACK.y)
	elif _clock > _gone(trip):
		_trips[_line] = _trip(_clock + randf_range(GAP.x, GAP.y))
	_show_train()


func _may_set_off() -> bool:
	return GameState.get_time() != NIGHT and not _hushed()


## Somebody is talking, on the phone or in a menu.
func _hushed() -> bool:
	return MapManager.cutscene_active or not is_instance_valid(MapManager._player) or not MapManager._player.can_move


func _show_train() -> void:
	var trip: Dictionary = _trips[_line]
	var halts: float = trip["due"] + _coming_in(trip["way"])
	var leaves: float = halts + trip["stands"]
	var off := 0.0
	if _clock < halts:
		off = _distance(halts - _clock) * trip["way"][0]
	elif _clock > leaves:
		off = _distance(_clock - leaves) * trip["way"][1]
	_body.visible = _clock >= trip["due"] and _clock <= _gone(trip)
	var before := _body.position.x
	_body.position.x = _home + off
	_sound(absf(_body.position.x - before) / maxf(_clock - _last, 0.001) if _clock > _last else 0.0, off)
	for moment: Array in [[halts - 3.2, BRAKES, BRAKES_DB], [halts + 1.0, DOORS, DOORS_DB], [leaves - 1.6, DOORS, DOORS_DB]]:
		if _last < moment[0] and _clock >= moment[0]:
			_voice.stream = load(moment[1])
			_voice.volume_db = moment[2] + linear_to_db(maxf(_level, 0.001))
			_voice.play()


# ============================================================
# THE SOUND
# ============================================================

## It comes from whichever end of the train is nearest to the player.
func _sound(speed: float, off: float) -> void:
	var step := _clock - _last
	_level = move_toward(_level, 0.0 if _silence_rate > 0.0 or _hushed() else 1.0, maxf(HUSH, _silence_rate) * step)
	var ear: float = get_viewport().get_camera_2d().get_screen_center_position().x - global_position.x \
			if get_viewport().get_camera_2d() != null else 0.0
	_wheels.position.x = clampf(ear, _box.position.x + off, _box.end.x + off)
	_voice.position.x = _wheels.position.x
	var share := clampf(speed / SPEED, 0.0, 1.0)
	var rolling := _body.visible and share > 0.01
	if rolling and not _wheels.playing:
		_wheels.play()
	elif not rolling and _wheels.playing:
		_wheels.stop()
	_wheels.pitch_scale = lerpf(SLOW_PITCH, 1.0, share)
	_wheels.volume_db = WHEELS_DB + linear_to_db(maxf(_level * sqrt(share), 0.001))


## Off the map: down over `seconds`.
func silence(seconds: float) -> void:
	_silence_rate = 1.0 / maxf(0.01, seconds)

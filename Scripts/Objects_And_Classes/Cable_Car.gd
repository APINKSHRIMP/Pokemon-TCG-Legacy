extends Node2D

## Goldridge's cable car at one of its two stations: the open cabin on the platform (marker Cable_Cabin). Walking into it
## is the ride; getting out at the other end is a few steps clear of it (marker Cable_Arrival). Now and then another
## cabin goes along the rope (markers Cable_Rope_1, 2, 3, from the station outwards).
##
## Used via preload (no class_name): CableCar.add_to(map) in _scene_setup(). The first ride is GoldDaysCutscene.run_cable().

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const SHEET := preload("res://Image_Assets/Map_Objects/Train/Cable_Cabin.png")
const LIGHTS := preload("res://Image_Assets/Map_Objects/Train/Cable_Cabin_Open_Lights.png")
const DOORS := "res://Audio/SFX/TrainDoors.ogg"
const NODE_NAME := "Cable_Car"

const FRAMES := 3                 ## shut, half open, open
const PORCH := Rect2(-25.0, -68.0, 50.0, 62.0)   ## what can be seen of the cabin under the gable
const DEPTH := -2                 ## over the platform, under people
const ROPE_DEPTH := 11
## Where the rope's cabin can be seen: up from behind the station's roof, or down from behind its side.
const OVER_THE_ROOF := Rect2(-3000.0, -4000.0, 6000.0, 3873.0)
const PAST_THE_WALL := Rect2(-3068.0, -2000.0, 3000.0, 6000.0)

const DOORSTEP := -12.0
const IN_THE_DOORWAY := 15.0
const CLEAR := 70.0
const STEP_BACK := 26.0
const STEP_BACK_TIME := 0.16
const HIDE_TIME := 0.12
const DOOR_TIME := 0.16
const LIFT_TIME := 0.5
const STEP_OUT_TIME := 0.38

const ROPE_SPEED := 46.0
const ROPE_GAP := 7.0             ## up on the one rope, down on the other
const BEYOND := 90.0
const ROPE_PAUSE := Vector2(14.0, 45.0)

var _map: BaseMapScene = null
var _player: CharacterBody2D = null
var _cabin: Sprite2D = null
var _far: Sprite2D = null
var _rest := 0.0
var _arriving := false
var _armed := false
var _rope: Tween = null


static func add_to(map: BaseMapScene) -> Node2D:
	var car: Node2D = load("res://Scripts/Objects_And_Classes/Cable_Car.gd").new()
	car.name = NODE_NAME
	car._map = map
	car._player = map.get_node("Player")
	car._arriving = GameState.arrive_at_marker == Goldridge.CABLE_MARKER
	car.position = (map.get_node(Goldridge.CABIN_MARKER) as Node2D).position
	map.add_child(car)
	return car


func _ready() -> void:
	z_index = DEPTH
	var porch := Control.new()
	porch.position = PORCH.position
	porch.size = PORCH.size
	porch.clip_contents = true
	porch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(porch)
	_cabin = _picture()
	_rest = PORCH.size.y - _cabin.get_rect().size.y
	_cabin.position = Vector2((PORCH.size.x - _cabin.get_rect().size.x) * 0.5, _rest)
	_cabin.frame = 0 if _arriving else FRAMES - 1
	porch.add_child(_cabin)
	_far = _picture()
	_far.offset.x = -_far.get_rect().size.x * 0.5
	_far.hide()
	var points := _route()
	var sky := Control.new()
	var seen := OVER_THE_ROOF if points[0].y > points[-1].y else PAST_THE_WALL
	sky.position = seen.position
	sky.size = seen.size
	sky.clip_contents = true
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.z_as_relative = false
	sky.z_index = ROPE_DEPTH
	add_child(sky)
	sky.add_child(_far)
	_run_the_rope()


func _picture() -> Sprite2D:
	var picture := Sprite2D.new()
	picture.texture = SHEET
	picture.hframes = FRAMES
	picture.centered = false
	var look := ShaderMaterial.new()
	look.shader = TimeOfDayGrade.WORLD_SHADER
	look.set_shader_parameter("has_lights", true)
	look.set_shader_parameter("lights_texture", LIGHTS)
	look.set_shader_parameter("atlas_padded", false)
	picture.material = look
	return picture


func _process(_delta: float) -> void:
	if _arriving:
		_arriving = false
		if MapManager.cutscene_active:
			open_doors()
		else:
			_step_out()
		return
	if MapManager.cutscene_active or MapManager.overworld_paused or not _player.can_move:
		return
	var off := _player.global_position - global_position
	_armed = _armed or not _player.is_moving or off.length() > CLEAR
	if _armed and absf(off.x) < IN_THE_DOORWAY and off.y < DOORSTEP:
		_armed = false
		_get_in()


# ============================================================
# GETTING IN AND OUT
# ============================================================

func _get_in() -> void:
	var refusal := Goldridge.cable_refusal()
	if refusal != "":
		_player.lock_movement()
		var back := create_tween()
		back.tween_property(_player, "global_position:y", global_position.y + STEP_BACK, STEP_BACK_TIME)
		await back.finished
		_player.unlock_movement()
		Goldridge.operator_says(refusal)
		return
	MapManager.cutscene_active = true
	_player.lock_movement()
	for passenger: CanvasItem in [_player] + get_tree().get_nodes_in_group(PokemonFollower.GROUP):
		create_tween().tween_property(passenger, "modulate:a", 0.0, HIDE_TIME)
	await shut_doors()
	depart()
	Goldridge.ride(Goldridge.other_level(), true)


func _step_out() -> void:
	MapManager.cutscene_active = true
	_player.lock_movement()
	var clear := _player.global_position
	_player.global_position = global_position + Vector2(0.0, DOORSTEP)
	await open_doors()
	_player.set_direction("down")
	_player.animated_sprite.play("walk_down")
	var walk := create_tween()
	walk.tween_property(_player, "global_position", clear, STEP_OUT_TIME)
	await walk.finished
	_player.animated_sprite.play("idle_down")
	MapManager.cutscene_active = false
	_player.unlock_movement()


## Where somebody getting in or out stands.
func doorstep() -> Vector2:
	return global_position + Vector2(0.0, DOORSTEP)


func open_doors() -> void:
	await _doors([0, 1, 2])


func shut_doors() -> void:
	SoundManagerScript.play_sfx_from_path(DOORS)
	await _doors([2, 1, 0])


func _doors(frames: Array) -> void:
	var sliding := create_tween()
	for frame: int in frames:
		sliding.tween_property(_cabin, "frame", frame, 0.0)
		sliding.tween_interval(DOOR_TIME / FRAMES)
	await sliding.finished


## Up and away, behind the gable.
func depart() -> void:
	create_tween().tween_property(_cabin, "position:y", _rest - PORCH.size.y, LIFT_TIME) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


# ============================================================
# THE ROPE
# ============================================================

## The points a cabin going out passes, and on past the edge of the map.
func _route() -> Array:
	var points := []
	for i in range(1, 4):
		points.append((_map.get_node("Cable_Rope_%d" % i) as Node2D).position - position)
	points.append(points[-1] + (points[-1] - points[-2]).normalized() * BEYOND)
	return points


## A cabin leaves the station along the rope, whatever was on it before. Its picture is there to be followed.
func send_out() -> Sprite2D:
	_rope.kill()
	_travel(_route())
	return _far


func _travel(points: Array) -> Tween:
	var side := Vector2(ROPE_GAP if points[0].y > points[-1].y else -ROPE_GAP, 0.0)
	side -= (_far.get_parent() as Control).position
	_far.position = points[0] + side
	_far.show()
	_rope = create_tween()
	for i in range(1, points.size()):
		_rope.tween_property(_far, "position", points[i] + side, (points[i] as Vector2).distance_to(points[i - 1]) / ROPE_SPEED)
	_rope.tween_callback(_far.hide)
	return _rope


func _run_the_rope() -> void:
	var outwards := randf() < 0.5
	_rope = create_tween()
	_rope.tween_interval(randf_range(2.0, ROPE_PAUSE.y))
	_rope.tween_callback(_next_cabin.bind(outwards))


func _next_cabin(outwards: bool) -> void:
	var points := _route()
	if not outwards:
		points.reverse()
	var trip := _travel(points)
	trip.tween_interval(randf_range(ROPE_PAUSE.x, ROPE_PAUSE.y))
	trip.tween_callback(_next_cabin.bind(not outwards))

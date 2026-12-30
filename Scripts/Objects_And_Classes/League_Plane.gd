class_name LeaguePlane
extends Node2D
## One of the EX League's planes, seen from the side with its nose to the left: parked with the steps down, or in the air over its
## own shadow. Where it stands is its left top corner, so its place on the ground stays the same however high it is.

const RED := "Red"
const BLUE := "Blue"
const PICTURE := "res://Image_Assets/Map_Objects/Plane/%s.png"
const SIZE := Vector2(332.0, 198.0)
## Whoever stands below the hull is in front of the plane, everybody else behind it.
const HULL_FOOT := 138.0
const OVER_PEOPLE := 9
const UNDER_PEOPLE := -1
const IN_THE_AIR := 45
const SHADOW := Color(0.0, 0.0, 0.08, 0.3)
const NOSE_UP := 0.13
const TAKE_OFF_TIME := 4.2
const LANDING_TIME := 4.6
const HEIGHT := 330.0
const ENGINE := "res://Audio/SFX/Plane_Engine.ogg"
const ENGINE_DB := -9.0
const QUIET_DB := -50.0

var altitude := 0.0: set = _rise

var _colour := RED
var _body := Node2D.new()
var _shadow := Sprite2D.new()
var _engine: AudioStreamPlayer = null


static func add_to(map: Node2D, colour: String, at: Vector2, steps_down: bool = true) -> LeaguePlane:
	var plane := LeaguePlane.new()
	plane._colour = colour
	plane.position = at
	map.add_child(plane)
	plane._draw_it(steps_down)
	return plane


func _draw_it(steps_down: bool) -> void:
	var picture: Texture2D = load(PICTURE % (_colour + ("_Open" if steps_down else "")))
	if steps_down:
		_add_part(picture, Rect2(0.0, 0.0, SIZE.x, HULL_FOOT), OVER_PEOPLE)
		_add_part(picture, Rect2(0.0, HULL_FOOT, SIZE.x, SIZE.y - HULL_FOOT), UNDER_PEOPLE)
	else:
		_shadow.texture = picture
		_shadow.modulate = SHADOW
		_shadow.position = SIZE * 0.5
		_shadow.z_index = UNDER_PEOPLE
		add_child(_shadow)
		_add_part(picture, Rect2(Vector2.ZERO, SIZE), IN_THE_AIR)
	_body.position = SIZE * 0.5
	add_child(_body)


func _add_part(picture: Texture2D, part: Rect2, z: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = picture
	sprite.region_enabled = true
	sprite.region_rect = part
	sprite.centered = false
	sprite.position = part.position - SIZE * 0.5
	sprite.z_index = z
	_body.add_child(sprite)


func _rise(to: float) -> void:
	altitude = to
	_body.position.y = SIZE.y * 0.5 - to
	var high := clampf(to / HEIGHT, 0.0, 1.0)
	_shadow.position.y = SIZE.y * 0.5 + 6.0
	_shadow.scale = Vector2(1.0, 0.55) * (1.0 - 0.3 * high)
	_shadow.modulate.a = SHADOW.a * (1.0 - 0.6 * high)


## Down the runway and away to the left.
func take_off(to_x: float) -> void:
	_start_engine(ENGINE_DB, 0.5)
	var roll := create_tween().set_parallel()
	roll.tween_property(self, "position:x", to_x, TAKE_OFF_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	roll.tween_property(self, "altitude", HEIGHT, TAKE_OFF_TIME * 0.45).set_delay(TAKE_OFF_TIME * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	roll.tween_property(_body, "rotation", NOSE_UP, TAKE_OFF_TIME * 0.15).set_delay(TAKE_OFF_TIME * 0.5).set_trans(Tween.TRANS_SINE)
	roll.tween_property(_engine, "volume_db", QUIET_DB, TAKE_OFF_TIME * 0.3).set_delay(TAKE_OFF_TIME * 0.75)
	await roll.finished


## In from the right, down on the runway, and to a halt at to_x.
func land(to_x: float) -> void:
	altitude = HEIGHT
	_body.rotation = NOSE_UP * 0.6
	_start_engine(QUIET_DB, LANDING_TIME * 0.3)
	var down := create_tween().set_parallel()
	down.tween_property(self, "position:x", to_x, LANDING_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	down.tween_property(self, "altitude", 0.0, LANDING_TIME * 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	down.tween_property(_body, "rotation", 0.0, LANDING_TIME * 0.14).set_delay(LANDING_TIME * 0.4).set_trans(Tween.TRANS_SINE)
	down.tween_property(_engine, "volume_db", QUIET_DB, LANDING_TIME * 0.35).set_delay(LANDING_TIME * 0.65)
	await down.finished


## Straight over everybody's heads, a long way up.
func pass_over(to_x: float, seconds: float) -> void:
	altitude = HEIGHT
	_start_engine(QUIET_DB, seconds * 0.35)
	var over := create_tween()
	over.tween_property(self, "position:x", to_x, seconds)
	create_tween().tween_property(_engine, "volume_db", QUIET_DB, seconds * 0.4).set_delay(seconds * 0.6)
	await over.finished


func _start_engine(from_db: float, swell: float) -> void:
	_engine = AudioStreamPlayer.new()
	_engine.stream = load(ENGINE)
	_engine.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_engine.volume_db = from_db if from_db > QUIET_DB else QUIET_DB
	add_child(_engine)
	_engine.play()
	if from_db <= QUIET_DB:
		create_tween().tween_property(_engine, "volume_db", ENGINE_DB, swell)

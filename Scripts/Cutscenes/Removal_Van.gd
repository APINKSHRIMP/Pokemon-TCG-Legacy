extends Node2D
## The last picture of chapter 2.5: Port Silver in the evening, and somebody loading a van outside the flats.
## It is the city's own scenery, set up far away from the map that is open, with a camera of its own.

const CITY := "res://Scenes/Map_Scenes/Port_Silver.tscn"
const ART := "res://Image_Assets/Map_Objects/Removal_Van/%s.png"
const DOOR_SOUND := "res://Audio/SFX/VanDoor.ogg"
const LETTERS := "CARDS.\nFRAGILE.\nDO NOT WEIGH."
const MOVER := "NPC311"
const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const HOUR := 19.4
const FAR_AWAY := Vector2(0, 20000)

const FLATS_DOOR := Vector2(578, 884)
const BEHIND_VAN := Vector2(571, 1022)
const PUT_DOWN := Vector2(548, 1026)
const PAVEMENT := Vector2(571, 986)
const CAB := Vector2(655, 986)
const VAN_PARKED := Vector2(590, 1032)
const DRIVING_LANE := 1080.0
const CHEST := Vector2(0, -3)
## Over the parked buses, whose roofs are drawn above people.
const IN_FRONT := 12

const VIEW_HEIGHT := 360.0
const CLOSE_HEIGHT := 135.0
const VIEW_FROM := Vector2(640, 932)
const VIEW_TO := Vector2(1080, 932)
const WALK := 78.0
const HEAVY_WALK := 46.0
const TOP_SPEED := 150.0
const PULL_AWAY := 62.0
const LANE_CHANGE := 150.0
const FOLLOW_TIME := 6.0
const LEFT_BEHIND := 2.0

var _camera: Camera2D
var _mover: CutsceneActor
var _van: Node2D
var _door: Sprite2D
var _ramp: Sprite2D
var _lamps: Node2D
var _speed := 0.0
var _driving := false


## Call it while the screen is black; it is still black for the player when this returns.
func set_up(map: Node2D) -> void:
	name = "Removal_Van"
	position = FAR_AWAY
	var city: Node = (load(CITY) as PackedScene).instantiate()
	city.set_script(null)
	for child in city.get_children():
		if not child.name in ["TILE_MAPS", "LIGHTS"]:
			child.free()
	add_child(city)
	_mover = Cutscene.ACTOR_SCENE.instantiate() as CutsceneActor
	_mover.sprite = MOVER
	add_child(_mover)
	_build_van()
	_camera = Camera2D.new()
	add_child(_camera)
	map.add_child(self)
	_mover.position = FLATS_DOOR
	_camera.position = VIEW_FROM
	_camera.zoom = _zoom(VIEW_HEIGHT)
	_camera.make_current()
	TimeOfDayGrade.apply_clock(HOUR, "Evening")
	TimeOfDayGrade.grade_tree(self, self)
	TimeOfDayGrade.style_lights(self, HOUR)


## The whole shot, from the first box to the empty road.
func play() -> void:
	await _carry(_box("Box"), WALK)
	await _back_inside()
	await _carry(_box("Box"), WALK)
	await _back_inside()
	await _last_box()
	await _shut_the_doors()
	await _drive_off()


func _zoom(height: float) -> Vector2:
	return Vector2.ONE * get_viewport_rect().size.y / height


func _pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _sprite(art: String, at: Vector2, parent: Node) -> Sprite2D:
	var out := Sprite2D.new()
	out.texture = load(ART % art)
	out.centered = false
	out.position = at
	parent.add_child(out)
	return out


## The van's own (0, 0) is where its back wheels meet the road.
func _build_van() -> void:
	_van = Node2D.new()
	_van.position = VAN_PARKED
	_van.z_index = IN_FRONT
	add_child(_van)
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array([Vector2(6, -6), Vector2(94, -6), Vector2(94, 1), Vector2(6, 1)])
	shadow.color = Color(0, 0, 0, 0.34)
	_van.add_child(shadow)
	_ramp = _sprite("Ramp", Vector2(-16, -17), _van)
	_sprite("Van", Vector2(0, -68), _van)
	_door = _sprite("Door", Vector2(1, -57), _van)
	_door.offset.x = -13
	_lamps = Node2D.new()
	_lamps.visible = false
	_van.add_child(_lamps)
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var beam := Polygon2D.new()
	beam.polygon = PackedVector2Array([Vector2(88, -17), Vector2(190, -26), Vector2(206, 0), Vector2(190, 12), Vector2(88, -10)])
	beam.vertex_colors = PackedColorArray([Color(1, 0.9, 0.6, 0.6), Color(1, 0.85, 0.5, 0), Color(1, 0.85, 0.5, 0),
			Color(1, 0.85, 0.5, 0), Color(1, 0.9, 0.6, 0.6)])
	beam.material = glow
	_lamps.add_child(beam)
	for lamp: Array in [[Rect2(86, -17, 4, 6), Color(1, 0.95, 0.75)], [Rect2(0, -16, 2, 5), Color(1, 0.2, 0.15)]]:
		var bulb := Polygon2D.new()
		var r: Rect2 = lamp[0]
		bulb.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		bulb.color = lamp[1]
		bulb.material = glow
		_lamps.add_child(bulb)


## A box in the mover's arms.
func _box(art: String) -> Sprite2D:
	var box := _sprite(art, Vector2.ZERO, _mover)
	box.centered = true
	box.position = CHEST
	return box


func _carry(box: Sprite2D, speed: float) -> void:
	_mover.visible = true
	await _mover.glide_path([to_global(BEHIND_VAN)], speed)
	_mover.face("right")
	await _pause(0.35)
	var into := box.create_tween().set_parallel()
	into.tween_property(box, "position", CHEST + Vector2(17, -8), 0.35)
	into.tween_property(box, "modulate:a", 0.0, 0.2).set_delay(0.2)
	await into.finished
	box.queue_free()
	await _pause(0.25)


func _back_inside() -> void:
	await _mover.glide_path([to_global(FLATS_DOOR)], WALK)
	_mover.visible = false
	await _pause(0.7)


## The heavy one is put down on the road first, long enough to read what's on it.
func _last_box() -> void:
	var box := _box("Box_Of_Cards")
	_write_on(box)
	_mover.visible = true
	await _mover.glide_path([to_global(BEHIND_VAN)], HEAVY_WALK)
	_mover.face("left")
	var down := box.create_tween()
	down.tween_property(box, "position", PUT_DOWN - BEHIND_VAN, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await down.finished
	SoundManagerScript.play_sfx_from_path(DOOR_SOUND, 1.5)
	await _look(PUT_DOWN + Vector2(8, -8), CLOSE_HEIGHT, 1.3)
	await _pause(2.6)
	await _look(VIEW_FROM, VIEW_HEIGHT, 1.3)
	var up := box.create_tween()
	up.tween_property(box, "position", CHEST, 0.35)
	await up.finished
	await _carry(box, HEAVY_WALK)


func _write_on(box: Sprite2D) -> void:
	const SHARP := 10.0
	var words := Label.new()
	words.text = LETTERS
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_override("font", UITheme.font("name"))
	words.add_theme_font_size_override("font_size", 46)
	words.add_theme_constant_override("line_spacing", -22)
	words.add_theme_color_override("font_color", Color("4a2d1c"))
	words.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	words.size = Vector2(34, 20) * SHARP
	words.scale = Vector2.ONE / SHARP
	words.position = Vector2(-17, -6)
	box.add_child(words)


func _look(at: Vector2, height: float, seconds: float) -> void:
	var tween := _camera.create_tween().set_parallel().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tween.tween_property(_camera, "position", at, seconds)
	tween.tween_property(_camera, "zoom", _zoom(height), seconds)
	await tween.finished


func _shut_the_doors() -> void:
	await _pause(0.3)
	_ramp.visible = false
	var shut := _door.create_tween()
	shut.tween_property(_door, "scale:x", 0.0, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await shut.finished
	SoundManagerScript.play_sfx_from_path(DOOR_SOUND)
	await _pause(0.5)
	await _mover.glide_path([to_global(PAVEMENT), to_global(CAB)], WALK)
	_mover.visible = false
	SoundManagerScript.play_sfx_from_path(DOOR_SOUND, 1.2)
	await _pause(0.9)


func _drive_off() -> void:
	_lamps.visible = true
	await _pause(0.9)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_taxi_out)
	_driving = true
	var follow := _camera.create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	follow.tween_interval(0.6)
	follow.tween_property(_camera, "position", VIEW_TO, FOLLOW_TIME)
	var out_of_sight := VIEW_TO.x + get_viewport_rect().size.x / _zoom(VIEW_HEIGHT).x * 0.5 + 20.0
	while _van.position.x < out_of_sight:
		await get_tree().process_frame
	_driving = false
	await _pause(LEFT_BEHIND)


func _process(delta: float) -> void:
	if not _driving:
		return
	_speed = move_toward(_speed, TOP_SPEED, PULL_AWAY * delta)
	_van.position.x += _speed * delta
	_van.position.y = lerpf(VAN_PARKED.y, DRIVING_LANE, smoothstep(0.0, LANE_CHANGE, _van.position.x - VAN_PARKED.x))

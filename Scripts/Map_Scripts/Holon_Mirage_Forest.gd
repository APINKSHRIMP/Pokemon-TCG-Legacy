extends BaseMapScene
## Holon's forest: mist that never quite goes, shafts of light by day, mushrooms, carved stones and fireflies after dark, and
## the blue plane at the end of its landing strip.

const GLOWS := "res://Map_Data/Holon_Mirage_Forest_Glows.json"
const FOG_SHADER := preload("res://Scripts/Shaders/Forest_Fog.gdshader")
const GLOW_SHADER := preload("res://Scripts/Shaders/Forest_Glow.gdshader")
const FIREFLY_SHADER := preload("res://Scripts/Shaders/Forest_Fireflies.gdshader")
const AREA := Vector2(1920.0, 1888.0)
const GLOW_COLOURS := {"gold": Color(0.80, 0.52, 0.10, 0.26), "green": Color(0.26, 0.66, 0.20, 0.24), "violet": Color(0.44, 0.22, 0.80, 0.34), "cyan": Color(0.10, 0.62, 0.66, 0.34)}
const GLOW_Z := 11
const MIST_Z := 13
const LIGHT_Z := 14
const FIREFLY_SIDE := 72.0
const FIREFLIES := 90
## How far from a glow a firefly lives.
const FIREFLY_ROAM := 130.0
const MIST := 0.3
const MIST_BY_DAY := Color(0.86, 0.90, 0.66)
const MIST_AT_NIGHT := Color(0.36, 0.52, 0.58)
const DUSK := 16.0
const DARK := 20.0
const DAWN := 6.0
## Where a shaft of light meets the ground, and how wide it is there.
const SHAFTS := [Vector3(500, 1500, 80), Vector3(880, 1700, 110), Vector3(1330, 1700, 90), Vector3(860, 960, 80), Vector3(1090, 930, 110), Vector3(1010, 1440, 70), Vector3(360, 980, 100), Vector3(250, 930, 50),
		Vector3(1480, 880, 90), Vector3(1390, 860, 50), Vector3(1560, 1410, 100), Vector3(1480, 400, 80), Vector3(330, 540, 70), Vector3(880, 420, 60), Vector3(640, 760, 60), Vector3(570, 1240, 60), Vector3(1250, 700, 70)]
const SHAFT_LEAN := Vector2(150.0, -330.0)
const SHAFT_LIGHT := Color(1.0, 0.88, 0.46)
const SHAFT_STRENGTH := 0.20
const SHAFT_SWELL := 0.45
const SHAFT_TIME := 5.0
## The blue plane comes in over the eastern end of the strip.
const COMES_FROM := 1960.0

var _glow: ShaderMaterial
var _swarm: ShaderMaterial
var _mist: ShaderMaterial
var _shafts := Node2D.new()
var _plane: LeaguePlane


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Mirage_Forest.tscn"
func get_map_data_name() -> String: return "Holon_Mirage_Forest"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_FOREST
func get_default_spawn() -> Vector2: return Vector2(540, 1708)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	var still := GameState.is_motion_reduced()
	_plane = LeaguePlane.add_to(self, LeaguePlane.BLUE, _plane_stand())
	_add_mist(still)
	var glows: Array = JSON.parse_string(FileAccess.get_file_as_string(GLOWS))
	_add_glows(glows, still)
	_add_fireflies(glows, still)
	_add_shafts(still)
	_show_hour(GameState.clock_hours())


func refresh_time_visuals() -> void:
	super.refresh_time_visuals()
	_show_hour(GameState.clock_hours())


func _plane_stand() -> Vector2:
	return (get_node("Plane_Blue") as Node2D).position


## Down on the strip. Its place at the end is empty until it has stopped.
func land() -> void:
	_plane.visible = false
	var plane := LeaguePlane.add_to(self, LeaguePlane.BLUE, Vector2(COMES_FROM, _plane_stand().y), false)
	await plane.land(_plane_stand().x)
	plane.queue_free()
	_plane.visible = true


## `night`: 0 by day, 1 in the dark.
func _show_hour(hours: float) -> void:
	var night := 1.0 if hours < DAWN else clampf(inverse_lerp(DUSK, DARK, hours), 0.0, 1.0)
	_glow.set_shader_parameter("strength", night)
	_swarm.set_shader_parameter("strength", night)
	_mist.set_shader_parameter("colour", MIST_BY_DAY.lerp(MIST_AT_NIGHT, night))
	_shafts.modulate.a = 1.0 - night
	_shafts.visible = night < 1.0


func _add_mist(still: bool) -> void:
	_mist = _material(FOG_SHADER, {"size": AREA, "speed": 0.0 if still else 1.0, "density": MIST, "amount": 1.0, "edge": 1.0})
	var sheet := ColorRect.new()
	sheet.size = AREA
	sheet.material = _mist
	sheet.z_index = MIST_Z
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)


func _add_glows(glows: Array, still: bool) -> void:
	_glow = _material(GLOW_SHADER, {"breath": 0.0 if still else 0.14})
	var pool := _pool_of_light()
	for spot: Array in glows:
		var light := Sprite2D.new()
		light.texture = pool
		light.material = _glow
		light.self_modulate = GLOW_COLOURS[spot[3]]
		light.position = Vector2(spot[0], spot[1])
		light.scale = Vector2(1.0, 0.8) * float(spot[2]) / pool.width
		light.z_index = GLOW_Z
		add_child(light)


func _pool_of_light() -> GradientTexture2D:
	var fall := Gradient.new()
	fall.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
	fall.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	var pool := GradientTexture2D.new()
	pool.gradient = fall
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1.0, 0.5)
	pool.width = 128
	pool.height = 128
	return pool


func _add_fireflies(glows: Array, still: bool) -> void:
	var square := QuadMesh.new()
	square.size = Vector2.ONE * FIREFLY_SIDE
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_2D
	swarm.use_custom_data = true
	swarm.mesh = square
	swarm.instance_count = FIREFLIES
	for i in FIREFLIES:
		var home: Array = glows.pick_random()
		var at := Vector2(home[0], home[1]) + Vector2.from_angle(randf() * TAU) * randf() * FIREFLY_ROAM
		swarm.set_instance_transform_2d(i, Transform2D(0.0, at))
		swarm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf_range(0.1, 0.8)))
	var flies := MultiMeshInstance2D.new()
	flies.multimesh = swarm
	_swarm = _material(FIREFLY_SHADER, {"side": FIREFLY_SIDE, "speed": 0.0 if still else 1.0})
	flies.material = _swarm
	flies.z_index = LIGHT_Z
	add_child(flies)


func _add_shafts(still: bool) -> void:
	var adds := CanvasItemMaterial.new()
	adds.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_shafts.z_index = LIGHT_Z
	var bright := Color(SHAFT_LIGHT, SHAFT_STRENGTH)
	var faint := Color(SHAFT_LIGHT, 0.0)
	add_child(_shafts)
	for foot: Vector3 in SHAFTS:
		var beam := Polygon2D.new()
		var half := Vector2(foot.z * 0.5, 0.0)
		beam.polygon = PackedVector2Array([-half, half, SHAFT_LEAN * 0.5 + half * 0.8, SHAFT_LEAN + half * 0.6, SHAFT_LEAN - half * 0.6, SHAFT_LEAN * 0.5 - half * 0.8])
		beam.polygons = [PackedInt32Array([0, 1, 2, 5]), PackedInt32Array([5, 2, 3, 4])]
		beam.vertex_colors = PackedColorArray([faint, faint, bright, faint, faint, bright])
		beam.position = Vector2(foot.x, foot.y)
		beam.material = adds
		_shafts.add_child(beam)
		if not still:
			var swell := beam.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			var seconds := randf_range(0.8, 1.5) * SHAFT_TIME
			swell.tween_property(beam, "modulate:a", SHAFT_SWELL, seconds)
			swell.tween_property(beam, "modulate:a", 1.0, seconds)


func _material(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	for key: String in values:
		look.set_shader_parameter(key, values[key])
	return look

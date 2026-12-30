extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Lake.tscn"
func get_map_data_name() -> String: return "Holon_Lake"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_LAKE
func get_default_spawn() -> Vector2: return Vector2(304, 70)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


## The fog on the water: thickest in the morning, thin at night, gone by day.
const FOG_BY_TIME := {"Morning": 1.0, "Evening": 0.2, "Night": 0.22, "Bedtime": 0.22}
const FOG_COLOUR := Color(0.95, 0.97, 1.0, 0.5)
const FOG_AREA := Rect2(280, 230, 1180, 720)
const FOG_BANKS := 16
const FOG_SIZE := Vector2(460, 126)
const FOG_DRIFT := 66.0
const FOG_TIME := 14.0
const FOG_CHECK := 2.0
const FOG_Z := 22

var _fog: Node2D

func _scene_setup() -> void:
	super()
	_fog = Node2D.new()
	_fog.z_index = FOG_Z
	_fog.modulate.a = FOG_BY_TIME.get(GameState.get_time(), 0.0)
	add_child(_fog)
	var dice := RandomNumberGenerator.new()
	dice.seed = 40
	var soft := _fog_texture()
	for i in FOG_BANKS:
		var bank := Sprite2D.new()
		bank.texture = soft
		bank.add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)
		bank.modulate = FOG_COLOUR
		bank.scale = FOG_SIZE * dice.randf_range(0.7, 1.3) / soft.get_size()
		bank.position = FOG_AREA.position + FOG_AREA.size * Vector2(dice.randf(), (i + dice.randf()) / FOG_BANKS)
		_fog.add_child(bank)
		if GameState.is_motion_reduced():
			continue
		var drift := bank.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		var home := bank.position.x
		var time := FOG_TIME * dice.randf_range(0.8, 1.4)
		drift.tween_property(bank, "position:x", home + FOG_DRIFT, time)
		drift.tween_property(bank, "position:x", home - FOG_DRIFT, time * 2.0)
		drift.tween_property(bank, "position:x", home, time)
	_fog.create_tween().set_loops().tween_callback(_lift_fog).set_delay(FOG_CHECK)


func _lift_fog() -> void:
	_fog.create_tween().tween_property(_fog, "modulate:a", FOG_BY_TIME.get(GameState.get_time(), 0.0), FOG_CHECK)


static func _fog_texture() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.fill = GradientTexture2D.FILL_RADIAL
	picture.fill_from = Vector2(0.5, 0.5)
	picture.fill_to = Vector2(1.0, 0.5)
	picture.width = 256
	picture.height = 128
	return picture

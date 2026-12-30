extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Village.tscn"
func get_map_data_name() -> String: return "Holon_Village"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_VILLAGE
func get_default_spawn() -> Vector2: return Vector2(300, 70)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


## The tower's hum: rings that go out from its top and fade.
const HUM_AT := Vector2(900, 572)
const HUM_COLOUR := Color(1.0, 0.92, 0.5)
const HUM_RINGS := 3
const HUM_TIME := 4.8
const HUM_SIZE := Vector2(30, 14)
const HUM_GROWTH := 5.0
const HUM_ALPHA := 0.6
const HUM_WIDTH := 2.0
const HUM_CORNERS := 40
const HUM_Z := 21

func _scene_setup() -> void:
	super()
	if GameState.is_motion_reduced():
		return
	var loop := PackedVector2Array()
	for i in HUM_CORNERS + 1:
		loop.append((Vector2.from_angle(TAU * i / HUM_CORNERS) * HUM_SIZE).round())
	for i in HUM_RINGS:
		var ring := Line2D.new()
		ring.add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)
		ring.points = loop
		ring.width = HUM_WIDTH
		ring.default_color = HUM_COLOUR
		ring.position = HUM_AT
		ring.z_index = HUM_Z
		ring.modulate.a = 0.0
		add_child(ring)
		var beat := ring.create_tween()
		beat.tween_interval(HUM_TIME * i / HUM_RINGS)
		beat.tween_callback(_hum.bind(ring))


func _hum(ring: Line2D) -> void:
	var beat := ring.create_tween().set_loops().set_parallel()
	beat.tween_property(ring, "scale", Vector2.ONE * HUM_GROWTH, HUM_TIME).from(Vector2.ONE)
	beat.tween_property(ring, "modulate:a", 0.0, HUM_TIME).from(HUM_ALPHA)
	beat.tween_property(ring, "width", HUM_WIDTH / HUM_GROWTH, HUM_TIME).from(HUM_WIDTH)

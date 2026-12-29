extends BaseMapScene

const WaterJets := preload("res://Scripts/Objects_And_Classes/Water_Jets.gd")

## The fountain in the middle of the lake: on from breakfast until bedtime, as its sign says.
const FOUNTAIN := Vector2(1280, 838)

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Lake.tscn"
func get_map_data_name() -> String: return "Port_Silver_Lake"
func get_time_bgm() -> Dictionary: return SoundManagerScript.TIME_BGM_NEO_FOREST
func get_default_spawn() -> Vector2: return Vector2(1280, 1700)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

func _scene_setup() -> void:
	if GameState.get_time() != "Bedtime":
		WaterJets.add_to(self, FOUNTAIN, 96.0, 44.0)

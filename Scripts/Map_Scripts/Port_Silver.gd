extends BaseMapScene

const ViaductTrain := preload("res://Scripts/Objects_And_Classes/Viaduct_Train.gd")

## Where the railway stops at the buffers above the station.
const BUFFERS := Vector2(1284, 1167)

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver.tscn"
func get_map_data_name() -> String: return "Port_Silver"
func get_time_bgm() -> Dictionary: return SoundManagerScript.TIME_BGM_NEO_TOWN
func get_default_spawn() -> Vector2: return Vector2(1184, 1422)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

func _scene_setup() -> void:
	if GameState.get_time() != "Bedtime":
		ViaductTrain.add_to(self, BUFFERS)

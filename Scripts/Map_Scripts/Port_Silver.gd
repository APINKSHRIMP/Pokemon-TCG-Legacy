extends BaseMapScene

const StationTrain := preload("res://Scripts/Objects_And_Classes/Station_Train.gd")

## Where the railway stops at the buffers behind the station.
const BUFFERS := Vector2(2522, 684)
const RIGHT_EDGE := 3520.0

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver.tscn"
func get_map_data_name() -> String: return "Port_Silver"
func get_time_bgm() -> Dictionary: return SoundManagerScript.TIME_BGM_NEO_TOWN
func get_default_spawn() -> Vector2: return Vector2(2640, 914)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

func _scene_setup() -> void:
	if GameState.get_time() != "Bedtime":
		StationTrain.add_to(self, BUFFERS, RIGHT_EDGE)

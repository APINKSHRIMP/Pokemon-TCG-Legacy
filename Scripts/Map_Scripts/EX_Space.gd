extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Space.tscn"
func get_map_data_name() -> String: return "EX_Space"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_SPACE
func get_default_spawn() -> Vector2: return Vector2(1056, 1396)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

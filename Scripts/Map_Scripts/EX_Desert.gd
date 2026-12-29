extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Desert.tscn"
func get_map_data_name() -> String: return "EX_Desert"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_DESERT
func get_default_spawn() -> Vector2: return Vector2(1120, 1700)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

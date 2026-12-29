extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Crystal_Island.tscn"
func get_map_data_name() -> String: return "Holon_Crystal_Island"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_ISLAND
func get_default_spawn() -> Vector2: return Vector2(1120, 1700)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

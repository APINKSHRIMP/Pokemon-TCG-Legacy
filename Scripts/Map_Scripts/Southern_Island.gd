extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Southern_Island.tscn"
func get_map_data_name() -> String: return "Southern_Island"
func get_bgm_path() -> String: return SoundManagerScript.BGM_SEA_SOUNDS
func get_default_spawn() -> Vector2: return Vector2(682, 1190)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

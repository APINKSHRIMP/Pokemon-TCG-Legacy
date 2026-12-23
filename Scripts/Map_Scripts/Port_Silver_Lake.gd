extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Lake.tscn"
func get_map_data_name() -> String: return "Port_Silver_Lake"
func get_time_bgm() -> Dictionary: return SoundManagerScript.TIME_BGM_NEO_FOREST
func get_default_spawn() -> Vector2: return Vector2(1600, 2048)
func uses_time_of_day() -> bool: return true

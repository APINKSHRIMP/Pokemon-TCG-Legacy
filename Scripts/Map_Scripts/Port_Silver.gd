extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver.tscn"
func get_map_data_name() -> String: return "Port_Silver"
func get_time_bgm() -> Dictionary: return SoundManagerScript.TIME_BGM_NEO_TOWN
func get_default_spawn() -> Vector2: return Vector2(1184, 1422)
func uses_time_of_day() -> bool: return true

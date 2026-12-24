extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Ridge.tscn"
func get_map_data_name() -> String: return "Goldridge_Ridge"
func get_default_spawn() -> Vector2: return Vector2(100, 100)
func uses_time_of_day() -> bool: return true

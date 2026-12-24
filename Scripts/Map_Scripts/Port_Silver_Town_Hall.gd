extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Town_Hall.tscn"
func get_map_data_name() -> String: return "Port_Silver_Town_Hall"
func get_bgm_path() -> String: return SoundManagerScript.BGM_TOWN_HALL
func get_default_spawn() -> Vector2: return Vector2(208, 218)

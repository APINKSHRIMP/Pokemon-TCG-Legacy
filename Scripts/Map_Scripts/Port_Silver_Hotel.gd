extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Hotel.tscn"
func get_map_data_name() -> String: return "Port_Silver_Hotel"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOTEL
func get_default_spawn() -> Vector2: return Vector2(384, 446)

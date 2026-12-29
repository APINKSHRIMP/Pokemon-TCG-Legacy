extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_City_Theatre.tscn"
func get_map_data_name() -> String: return "EX_City_Theatre"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_CITY
func get_default_spawn() -> Vector2: return Vector2(240, 270)

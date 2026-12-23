extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Southern_Island_Lodge.tscn"
func get_map_data_name() -> String: return "Southern_Island_Lodge"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOTEL
func get_default_spawn() -> Vector2: return Vector2(192, 254)

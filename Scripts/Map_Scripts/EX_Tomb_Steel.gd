extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Tomb_Steel.tscn"
func get_map_data_name() -> String: return "EX_Tomb_Steel"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_TOMBS
func get_default_spawn() -> Vector2: return Vector2(240, 270)

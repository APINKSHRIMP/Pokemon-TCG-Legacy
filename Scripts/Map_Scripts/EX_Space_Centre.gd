extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Space_Centre.tscn"
func get_map_data_name() -> String: return "EX_Space_Centre"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_SPACE
func get_default_spawn() -> Vector2: return Vector2(240, 270)

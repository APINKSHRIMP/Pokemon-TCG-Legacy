extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Mine.tscn"
func get_map_data_name() -> String: return "Goldridge_Mine"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_MINE
func get_default_spawn() -> Vector2: return Vector2(220, 716)

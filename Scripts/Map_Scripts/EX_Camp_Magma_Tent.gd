extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Camp_Magma_Tent.tscn"
func get_map_data_name() -> String: return "EX_Camp_Magma_Tent"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_CAMP
func get_default_spawn() -> Vector2: return Vector2(240, 270)

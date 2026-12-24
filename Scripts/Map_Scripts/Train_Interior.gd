extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Train_Interior.tscn"
func get_map_data_name() -> String: return "Train_Interior"
func get_bgm_path() -> String: return SoundManagerScript.BGM_SHOP_1
func get_default_spawn() -> Vector2: return Vector2(180, 112)

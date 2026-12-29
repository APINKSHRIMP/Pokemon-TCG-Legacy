extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Card_Shop.tscn"
func get_map_data_name() -> String: return "EX_Card_Shop"
func get_bgm_path() -> String: return SoundManagerScript.BGM_CARD_MART
func get_default_spawn() -> Vector2: return Vector2(208, 238)

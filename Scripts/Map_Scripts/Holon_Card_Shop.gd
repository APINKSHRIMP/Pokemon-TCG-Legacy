extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Card_Shop.tscn"
func get_map_data_name() -> String: return "Holon_Card_Shop"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_VILLAGE
func get_default_spawn() -> Vector2: return Vector2(240, 270)

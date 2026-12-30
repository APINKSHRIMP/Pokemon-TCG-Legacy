extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Guest_House.tscn"
func get_map_data_name() -> String: return "Holon_Guest_House"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_VILLAGE
func get_default_spawn() -> Vector2: return Vector2(208, 254)

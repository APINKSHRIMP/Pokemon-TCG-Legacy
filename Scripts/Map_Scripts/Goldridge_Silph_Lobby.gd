extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Silph_Lobby.tscn"
func get_map_data_name() -> String: return "Goldridge_Silph_Lobby"
func get_bgm_path() -> String: return SoundManagerScript.BGM_TOWN_HALL
func get_default_spawn() -> Vector2: return Vector2(240, 282)

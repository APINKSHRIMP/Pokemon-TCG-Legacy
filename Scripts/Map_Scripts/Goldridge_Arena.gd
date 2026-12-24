extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Arena.tscn"
func get_map_data_name() -> String: return "Goldridge_Arena"
func get_bgm_path() -> String: return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL
func get_default_spawn() -> Vector2: return Vector2(100, 100)

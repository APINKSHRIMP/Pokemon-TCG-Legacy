extends BaseMapScene

const SCENE_PATH := "res://Scenes/Map_Scenes/ColdWaterFishing.tscn"

func get_scene_path() -> String: return SCENE_PATH
func get_map_data_name() -> String: return "ColdWaterFishing"
func get_bgm_path() -> String: return SoundManagerScript.BGM_SEA_SOUNDS
func uses_time_of_day() -> bool: return true
func get_default_spawn() -> Vector2: return _player.position

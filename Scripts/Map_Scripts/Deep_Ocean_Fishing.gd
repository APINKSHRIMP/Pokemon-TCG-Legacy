extends BaseMapScene

## Deep Ocean Fishing -- the open-sea fishing area off Celeste Harbour.

const SCENE_PATH = "res://Scenes/Map_Scenes/DeepOceanFishing.tscn"

func get_scene_path() -> String:      return SCENE_PATH
func get_bgm_path() -> String:        return SoundManagerScript.BGM_SEA_SOUNDS
func get_map_data_name() -> String:   return "DeepOceanFishing"
func uses_time_of_day() -> bool:      return true

func get_default_spawn() -> Vector2:
	return _player.position


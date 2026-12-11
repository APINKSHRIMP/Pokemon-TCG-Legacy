extends BaseMapScene

## Upstairs in the Celeste Harbour Town Hall.

const SCENE_PATH = "res://Scenes/Map_Scenes/TownHall_Upstairs.tscn"

func get_scene_path() -> String:      return SCENE_PATH
func get_bgm_path() -> String:        return SoundManagerScript.BGM_TOWN_HALL
func get_map_data_name() -> String:   return "TownHall_Upstairs"

extends BaseMapScene

## The Celeste Harbour Train Station interior. Platform 1 is Port Silver (Travel.gd); Platform 2 has no
## map behind it, so Travel.gd says so and turns the player back.

const SCENE_PATH = "res://Scenes/Map_Scenes/TrainStation.tscn"

func get_scene_path() -> String:      return SCENE_PATH
func get_bgm_path() -> String:        return SoundManagerScript.BGM_SHOP_1
func get_map_data_name() -> String:   return "TrainStation"

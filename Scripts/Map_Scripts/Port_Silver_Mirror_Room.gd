extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Mirror_Room.tscn"
func get_map_data_name() -> String: return "Port_Silver_Mirror_Room"
func get_bgm_path() -> String: return SoundManagerScript.BGM_MIRROR_ROOM
func get_default_spawn() -> Vector2: return Vector2(112, 154)

extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Harbour.tscn"
func get_map_data_name() -> String: return "Goldridge_Harbour"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_HARBOUR
func get_default_spawn() -> Vector2: return Vector2(1568, 1952)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true

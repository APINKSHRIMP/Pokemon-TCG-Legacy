extends BaseMapScene

const GLOW := 0.42

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Crystal_Cave.tscn"
func get_map_data_name() -> String: return "Holon_Crystal_Cave"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_CAVE
func get_default_spawn() -> Vector2: return Vector2(904, 1500)
func uses_time_of_day() -> bool: return false
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	CrystalGlow.add_to(self, GLOW)

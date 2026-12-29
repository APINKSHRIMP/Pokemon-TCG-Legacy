extends BaseMapScene

const CableCar := preload("res://Scripts/Objects_And_Classes/Cable_Car.gd")

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Harbour.tscn"
func get_map_data_name() -> String: return "Goldridge_Harbour"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_HARBOUR
func get_default_spawn() -> Vector2: return Vector2(1120, 1930)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	CableCar.add_to(self)

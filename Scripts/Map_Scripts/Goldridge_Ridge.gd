extends BaseMapScene
## THE RIDGE -- inside a cloud until the day it lifts (GoldDays "clouds").

const AREA := Rect2(-400, -400, 3200, 2400)


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Ridge.tscn"
func get_map_data_name() -> String: return "Goldridge_Ridge"
func get_bgm_path() -> String: return SoundManagerScript.BGM_GOLDRIDGE_RIDGE
func get_default_spawn() -> Vector2: return Vector2(1184, 1024)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _ready() -> void:
	super._ready()
	if not GameState.has_flag(GoldDaysCutscene.CLOUDS_FLAG):
		CloudCover.lay_over(self, AREA)

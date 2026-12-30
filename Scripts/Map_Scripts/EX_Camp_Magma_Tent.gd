extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Camp_Magma_Tent.tscn"
func get_map_data_name() -> String: return "EX_Camp_Magma_Tent"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_CAMP
func get_default_spawn() -> Vector2: return Vector2(224, 238)


func adjust_cast(cast: Dictionary) -> Dictionary:
	return ExCampSides.apply(cast)


var _worn := NpcConditions.worn_sprite()

## Back from the wardrobe in something else: the camp sees it at once.
func close_submenu_overlay(restore_menu: bool = true) -> void:
	super(restore_menu)
	if _worn != NpcConditions.worn_sprite():
		_worn = NpcConditions.worn_sprite()
		MapManager.respawn_cast()

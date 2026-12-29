extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Hotel_Corridor.tscn"
func get_map_data_name() -> String: return "Port_Silver_Hotel_Corridor"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOTEL
func get_default_spawn() -> Vector2: return Vector2(48, 82)

const FOURTH_DOOR := preload("res://Image_Assets/Map_Objects/Mirror/Fourth_Door.png")
## The picture's middle, on the bare wall at the end.
const FOURTH_DOOR_SPOT := Vector2(354.5, 30.0)


func _scene_setup() -> void:
	if not MirrorMatch.door_is_there():
		return
	$"Door Areas/DoorArea_Port_Silver_Mirror_Room".disabled = false
	var door := Sprite2D.new()
	door.texture = FOURTH_DOOR
	door.position = FOURTH_DOOR_SPOT
	$TILE_MAPS.add_child(door)

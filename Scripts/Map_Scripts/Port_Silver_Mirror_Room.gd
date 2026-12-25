extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Mirror_Room.tscn"
func get_map_data_name() -> String: return "Port_Silver_Mirror_Room"
func get_bgm_path() -> String: return SoundManagerScript.BGM_MIRROR_ROOM
func get_default_spawn() -> Vector2: return Vector2(112, 154)

const InteractablesScript = preload("res://Scripts/Map_Scripts/Interactables_Script.gd")
## Where the player lines up with the reflection, around the marker Centre.
const TALK_SPOT := Vector2(22, 60)
const ORDINARY := "It's an ordinary mirror. You've got something on your chin."

var _glass: MirrorGlass = null


func _scene_setup() -> void:
	_glass = MirrorGlass.new()
	_glass.setup(_player, $Mirror.position)
	add_child(_glass)
	move_child(_glass, 0)
	var spot := CollisionShape2D.new()
	spot.name = "Reflection"
	spot.shape = RectangleShape2D.new()
	spot.shape.size = TALK_SPOT
	spot.position = Vector2($Centre.position.x, $Centre.position.y)
	var area := Area2D.new()
	area.name = "Interactables"
	area.set_script(InteractablesScript)
	area.add_child(spot)
	add_child(area)
	if GameState.progress.has(MirrorMatch.RESULT_KEY):
		_talk().after_match()


func on_interactable(_shape_name: String) -> bool:
	if MirrorMatch.is_mended():
		MapManager.show_interactable_message(ORDINARY)
	else:
		_talk().run()
	return true


func _talk() -> MirrorCutscene:
	var cs := MirrorCutscene.new()
	cs.install(self)
	cs.glass = _glass
	return cs

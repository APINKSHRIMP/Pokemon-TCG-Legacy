extends BaseMapScene

const SCENE_PATH = "res://Scenes/Map_Scenes/Verdant_Forest.tscn"

const DEFAULT_SPAWN_POSITION    = Vector2(1770, 1850)

func get_scene_path() -> String:     return SCENE_PATH
func get_time_bgm() -> Dictionary:   return SoundManagerScript.TIME_BGM_FOREST
func get_default_spawn() -> Vector2: return DEFAULT_SPAWN_POSITION
func get_map_data_name() -> String: return "Verdant_Forest"
func uses_time_of_day() -> bool: return true

const ForestMagic := preload("res://Scripts/Map_Scripts/Forest_Magic.gd")
const WindmillKeyCutscene := preload("res://Scripts/Cutscenes/Windmill_Key_Cutscene.gd")

const WINDMILL_SCENE := "res://Scenes/Map_Scenes/Windmill.tscn"
const WINDMILL_DOOR := "Windmill_Door"   # the Interactables shape
const WINDMILL_LOCKED_TEXT := "An old locked door. Doesn't even look sturdy, you could probably push the door open if you tried hard enough but that would be vandalism!"
const WINDMILL_KEY_SNAPPED_TEXT := "The old rusted key snapped in the lock!"
const WINDMILL_SEALED_TEXT := "Huh? No sign of a keyhole at all and the door is jammed tight?!"

var _magic: ForestMagic

## Morning 5: the forest has just reopened (ForestReopening) and Ellie and Alexander are
## waiting at the crossroad (ForestTrioCutscene).
func _ready() -> void:
	ForestReopening.note_forest_entered()
	var resume: bool = ForestTrioCutscene.should_resume()
	if resume:
		_player.lock_movement()
	await super._ready()
	ForestTrioCutscene.setup(self)
	MapManager.npc_interact_overrides[WindmillKeyCutscene.NPC_NAME] = func(npc: Node) -> void:
		var cs := WindmillKeyCutscene.new()
		cs.install(self)
		cs.run(npc)

## Interactables_Script asks here first.
func on_interactable(shape_name: String) -> bool:
	if shape_name != WINDMILL_DOOR:
		return false
	if GameState.has_flag(GameState.MEWTWO_VANISHED_FLAG):
		MapManager.show_interactable_message(WINDMILL_SEALED_TEXT)
	elif GameState.get_time() == "Bedtime" and GameState.has_item(GameState.WINDMILL_KEY_ITEM):
		# The key itself goes once the player is inside (Windmill.gd), so a quit here keeps it.
		MapManager.show_message_then(WINDMILL_KEY_SNAPPED_TEXT, func() -> void:
			MapManager.end_cutscene_message()
			enter_scene(WINDMILL_SCENE))
	else:
		MapManager.show_interactable_message(WINDMILL_LOCKED_TEXT)
	return true

func _scene_setup():
	var time_of_day: String = GameState.get_time()
	set_time_of_day(time_of_day)
	_magic = ForestMagic.new()
	add_child(_magic)
	move_child(_magic, _player.get_index())
	_magic.setup(_player)

func refresh_time_visuals() -> void:
	super.refresh_time_visuals()
	_magic.show_hour(GameState.clock_hours())

# Colours come from the time-of-day grade (BaseMapScene); this only handles what the time
# switches on or off.
func set_time_of_day(time: String) -> void:
	var is_night := GameState.is_night_time(time)

	var north1 = $TREE_WALL_NORTH/TREE_WALL_NORTH_GROUP
	north1.get_node("Shadow").visible  = not is_night
	north1.get_node("Shadow2").visible = not is_night

	var north2 = $TREE_WALL_NORTH/TREE_WALL_NORTH_GROUP2
	north2.get_node("Shadow").visible  = not is_night
	north2.get_node("Shadow2").visible = not is_night

	var south = $TREE_WALL_SOUTH_GROUP
	south.get_node("Shadow").visible  = not is_night
	south.get_node("Shadow2").visible = not is_night

	var west = $TREE_WALL_WEST_GROUP
	west.get_node("SHADOW_VERTICAL2").visible = not is_night

	var east = $TREE_WALL_EAST_GROUP
	east.get_node("SHADOW_VERTICAL").visible = not is_night

	# Lamps come on at dusk; Time_Of_Day_Grade.lights_strength() fades them up through Evening.
	if not (is_night or time == "Evening"):
		for lamp in find_children("ForestLamp*"):
			lamp.get_node("PointLight2D2").visible = false


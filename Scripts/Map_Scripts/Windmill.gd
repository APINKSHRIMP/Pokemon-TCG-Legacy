extends BaseMapScene

# ============================================================
# WINDMILL — secret interior
# ============================================================
# Entered once, at Bedtime, with the Mysterious Key (Verdant_Forest.gd): the key snaps and
# there is no door back out. Something twinkles in the middle of the room; walking up to it
# brings Mewtwo and the match, and win or lose the player wakes up in bed the next morning
# (Windmill_Mewtwo_Cutscene.gd). A save loaded in here picks up at whichever part is left.
# ============================================================

const SCENE_PATH = "res://Scenes/Map_Scenes/Windmill.tscn"
const MewtwoCutscene := preload("res://Scripts/Cutscenes/Windmill_Mewtwo_Cutscene.gd")
const WindmillDust := preload("res://Scripts/Objects_And_Classes/Windmill_Dust.gd")
const WindmillTwinkle := preload("res://Scripts/Objects_And_Classes/Windmill_Twinkle.gd")

const ENTRY_POSITION := Vector2(345, 368)
## Where Mewtwo appears, and how close the player gets before he does.
const MEWTWO_SPOT := Vector2(350, 69)
const TRIGGER_DISTANCE := 75.0

var _twinkle: Node2D = null

func get_scene_path() -> String:      return SCENE_PATH
func get_bgm_path() -> String:        return SoundManagerScript.BGM_WINDMILL
func get_map_data_name() -> String: return "Windmill"
func get_default_spawn() -> Vector2: return ENTRY_POSITION
func _holds_evolution() -> bool: return true


func _ready() -> void:
	var fought: bool = GameState.progress.has(GameState.MEWTWO_RESULT_KEY) \
			or GameState.has_flag(GameState.MEWTWO_VANISHED_FLAG)
	add_child(WindmillDust.new())
	if fought:
		_player.lock_movement()
	else:
		_twinkle = WindmillTwinkle.new()
		_twinkle.position = MEWTWO_SPOT
		add_child(_twinkle)
	await super._ready()
	GameState.remove_item_from_collection(GameState.WINDMILL_KEY_ITEM)
	if fought:
		_start_cutscene().run_after_match()


func _process(_delta: float) -> void:
	if _twinkle == null or not _player.can_move or MapManager.cutscene_active:
		return
	if _player.position.distance_to(MEWTWO_SPOT) <= TRIGGER_DISTANCE:
		var twinkle := _twinkle
		_twinkle = null
		_start_cutscene().run_arrival(twinkle)


func _start_cutscene() -> MewtwoCutscene:
	var cs := MewtwoCutscene.new()
	cs.install(self)
	cs.spot = to_global(MEWTWO_SPOT)
	return cs

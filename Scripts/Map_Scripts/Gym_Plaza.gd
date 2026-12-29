extends BaseMapScene

# ============================================================
# GYM PLAZA — outdoor map Structurally similar to Verdant
# Forest: reuses its tilesets and tree-wall art.
# ============================================================

const SCENE_PATH = "res://Scenes/Map_Scenes/Gym_Plaza.tscn"

const DEFAULT_SPAWN_POSITION             = Vector2(1763, 1810)
const LAMPS := 0.62       # how bright the forest's lamps are here

func get_scene_path() -> String:     return SCENE_PATH
## The same tracks as the Gym Challenge Reception, so the music runs on through the door, plus
## the forest's wind at Bedtime.
func get_time_bgm() -> Dictionary:   return SoundManagerScript.TIME_BGM_GYM_PLAZA
func get_default_spawn() -> Vector2: return DEFAULT_SPAWN_POSITION
func get_map_data_name() -> String: return "Gym_Plaza"
func uses_time_of_day() -> bool: return true

func _ready() -> void:
	var ellie_due := GymChampionCutscene.ellie_due()
	if ellie_due:
		($Player as CharacterBody2D).lock_movement()
	await super._ready()
	if ellie_due:
		GymChampionCutscene.start_ellie(self)


func _scene_setup():
	var time_of_day: String = GameState.get_time()
	set_time_of_day(time_of_day)
	if Chapter.two_started():
		for stall in [$TILE_MAPS/Objects/Stands_bottom, $TILE_MAPS/Objects/Stands_Top, $Collision/Objects/ShopStand,
				$Collision/Objects/ShopStand2, $Collision/Objects/ShopStand3, $Collision/Objects/ShopStand4]:
			stall.queue_free()

# Colours come from the time-of-day grade (BaseMapScene); this only handles what the time
# switches on or off.
func set_time_of_day(time: String) -> void:
	var is_night := GameState.is_night_time(time)

	var north = $TREE_WALL_NORTH_GROUP
	north.get_node("Shadow").visible  = not is_night
	north.get_node("Shadow2").visible = not is_night

	# Gym Plaza has two south tree-wall groups
	for south_path in ["TREE_WALL_SOUTH_GROUP", "TREE_WALL_SOUTH_GROUP2"]:
		var south = get_node(south_path)
		south.get_node("Shadow").visible  = not is_night
		south.get_node("Shadow2").visible = not is_night

	var west = $TREE_WALL_WEST_GROUP
	west.get_node("SHADOW_VERTICAL2").visible = not is_night

	var east = $TREE_WALL_EAST_GROUP
	east.get_node("SHADOW_VERTICAL").visible = not is_night

	# Lamps come on at dusk; Time_Of_Day_Grade.lights_strength() fades them up through Evening.
	for lamp in find_children("ForestLamp*"):
		var light := lamp.get_node("PointLight2D2") as PointLight2D
		light.visible = is_night or time == "Evening"
		light.energy *= LAMPS

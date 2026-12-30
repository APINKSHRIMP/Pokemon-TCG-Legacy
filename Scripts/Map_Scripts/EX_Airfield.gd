extends BaseMapScene
## The two planes on the apron, whoever is flying in or out of the League, and now and then one going over.

const RUNWAY_FROM := 1880.0
const RUNWAY_TO := -420.0
const LANDS_AT := 620.0
const ROLLS_FROM := 1330.0
## The plane's corner that puts its wheels on the middle of the runway.
const RUNWAY_Y := 926.0
const OVERHEAD_GAP := Vector2(50.0, 130.0)
const OVERHEAD_TIME := 7.0
const OVERHEAD_Y := Vector2(420.0, 1150.0)

var planes := {}


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Airfield.tscn"
func get_map_data_name() -> String: return "EX_Airfield"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_AIRFIELD
func get_default_spawn() -> Vector2: return Vector2(1500, 120)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	for colour: String in [LeaguePlane.RED, LeaguePlane.BLUE]:
		planes[colour] = LeaguePlane.add_to(self, colour, (get_node("Plane_" + colour) as Node2D).position)
	_somebody_goes_over()


func _somebody_goes_over() -> void:
	while true:
		await get_tree().create_timer(randf_range(OVERHEAD_GAP.x, OVERHEAD_GAP.y)).timeout
		if MapManager.cutscene_active or GameState.get_time() == "Bedtime":
			continue
		var plane := LeaguePlane.add_to(self, [LeaguePlane.RED, LeaguePlane.BLUE].pick_random(), Vector2(RUNWAY_FROM, randf_range(OVERHEAD_Y.x, OVERHEAD_Y.y)), false)
		await plane.pass_over(RUNWAY_TO, OVERHEAD_TIME)
		plane.queue_free()


## One of the planes comes down on the runway. Its stand is empty until it has stopped.
func land(colour: String) -> void:
	planes[colour].visible = false
	var plane := LeaguePlane.add_to(self, colour, Vector2(RUNWAY_FROM, RUNWAY_Y), false)
	await plane.land(LANDS_AT)
	await get_tree().create_timer(0.5).timeout
	plane.queue_free()
	planes[colour].visible = true


func take_off(colour: String) -> void:
	planes[colour].visible = false
	var plane := LeaguePlane.add_to(self, colour, Vector2(ROLLS_FROM, RUNWAY_Y), false)
	plane.altitude = 0.0
	await plane.take_off(RUNWAY_TO)
	plane.queue_free()

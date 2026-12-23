extends TournamentHall
## NEO TOURNAMENT HALL -- Port Silver, reached from its reception. The scene needs a Marker2D per leader
## (Falkner, Bugsy, Whitney, Morty, Chuck, Jasmine, Pryce, Clair) and one called Announcer, and a Node2D
## called Seats full of Marker2Ds named Left_1.., Top_1.., Right_1.. for the crowd.

const SCENE_PATH = "res://Scenes/Map_Scenes/Neo_Tournament_Hall.tscn"
## How full the seats are, by time of day.
const CROWD := {"Morning": 0.6, "Afternoon": 0.8, "Evening": 0.95, "Night": 0.85}
const FACING := {"Left": "idle_right", "Top": "idle_down", "Right": "idle_left"}


func get_scene_path() -> String:      return SCENE_PATH
func get_map_data_name() -> String: return "Neo_Tournament_Hall"
func get_bgm_path() -> String:
	if Tournament.only_boss_left("neo"):
		return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL_FINAL
	return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL


func _ready():
	super._ready()
	_fill_seats()
	NeoChampionCutscene.setup_hall(self)


## The same people keep the same seats until the time of day moves on.
func _fill_seats() -> void:
	var seats := get_node_or_null("Seats")
	if seats == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.get_date(), GameState.get_time()])
	var sprites: Array = GymChallengeAudienceManager.NPC_SPRITE_POOL
	for seat: Node2D in seats.get_children():
		if rng.randf() > float(CROWD.get(GameState.get_time(), 0.0)):
			continue
		var at := _get_opponents_container().to_local(seat.global_position)
		var pattern: String = FACING.get(str(seat.name).get_slice("_", 0), "idle_down")
		MapManager.spawn_npc_entry({
			"name": Cutscene.AUDIENCE_PREFIX + str(seat.name), "sprite": sprites[rng.randi() % sprites.size()],
			"position": {"x": at.x, "y": at.y}, "pattern": pattern + ("_random" if rng.randf() < 0.3 else ""),
			"sitting": true, "meet_text": "", "repeat_text": "",
		})

extends TournamentHall

# ============================================================
# GYM CHALLENGE HALL — interior Reached from the Gym
# Challenge Reception.
# ============================================================

const SCENE_PATH = "res://Scenes/Map_Scenes/Gym_Challenge_Hall.tscn"


func get_scene_path() -> String:      return SCENE_PATH
## One track until the 7th Gym Leader falls, another once only Giovanni is left.
func get_bgm_path() -> String:
	if Tournament.only_boss_left("gym"):
		return SoundManagerScript.BGM_GYM_CHALLENGE_HALL_FINAL
	return SoundManagerScript.BGM_GYM_CHALLENGE_HALL
func get_map_data_name() -> String: return "Gym_Challenge_Hall"

func _ready():
	super._ready()
	for entry in GymChallengeAudienceManager.get_audience_npc_entries():
		MapManager.spawn_npc_entry(entry)
	GymChampionCutscene.setup_hall(self)


func _scene_setup():
	super()
	var time_of_day: String = GameState.get_time()
	var date: int = GameState.get_date()
	var from_plaza: bool = GameState.progress.get("gym_challenge_audience_from_plaza", false)
	GameState.progress["gym_challenge_audience_from_plaza"] = false
	GymChallengeAudienceManager.update_audience_state(
		date, time_of_day, from_plaza, GameState.returning_from_battle
	)

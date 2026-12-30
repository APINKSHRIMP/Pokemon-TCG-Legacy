class_name TournamentHall
extends BaseMapScene
## The hall of a tournament (Tournament.INFO): the leaders at their tables, some of them busy, with a
## new set of busy ones every time the player walks in or finishes a match.

var _reroll := false


func _ready() -> void:
	var fought := GameState.current_opponent_name if GameState.returning_from_battle else ""
	await super()
	HallCommentary.begin(self, tournament_id(), fought)


func tournament_id() -> String:
	return Tournament.of_map(get_map_data_name())


## MapManager hands the cast over before spawning it.
func adjust_cast(cast: Dictionary) -> Dictionary:
	for section in ["opponents", "npcs"]:
		for entry: Dictionary in cast.get(section, []):
			MapManager._place_at_marker(entry)
	return Tournament.apply(tournament_id(), cast, _get_opponents_container().to_local(_player.global_position), _reroll)


func _scene_setup():
	_reroll = GameState.entering_from != "" or GameState.returning_from_battle

class_name FriendScore
extends RefCounted
## Ellie, Olly and Alexander keep a running score against the player across all their matches
## (lines in Friend_Scores.json).

const DATA_PATH := "res://NPC_and_Opponent_Data/Friend_Scores.json"
const MIN_MATCHES := 2

static var _lines: Dictionary = {}


static func is_friend(who: String) -> bool:
	return _data().has(who)


## [player's wins, their wins] over every "Ellie", "Ellie 3", "Ellie 11"...
static func tally(who: String) -> Array:
	var total := [0, 0]
	for opponent: String in GameState.progress.get(GameState.OPPONENT_RECORD_KEY, {}):
		if GameState.battle_display_name(opponent) == who:
			var record: Array = GameState.get_opponent_record(opponent)
			total[0] += record[0]
			total[1] += record[1]
	return total


## A line for `kind` ("match" / "phone"), "" when there is no score worth mentioning yet.
static func line(who: String, kind: String) -> String:
	if not is_friend(who):
		return ""
	var score := tally(who)
	if score[0] + score[1] < MIN_MATCHES:
		return ""
	var side := "ahead" if score[0] > score[1] else ("behind" if score[0] < score[1] else "level")
	var lines: Array = _data()[who][kind][side]
	return String(lines.pick_random()).format({"you": score[0], "me": score[1]})


static func _data() -> Dictionary:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		_lines.erase("_readme")
	return _lines

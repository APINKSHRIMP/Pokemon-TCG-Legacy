class_name ForestReopening
extends RefCounted

# ============================================================
# VERDANT FOREST REOPENS - the morning of day 5
# ============================================================
# Until the player first walks into Verdant Forest that morning the day is HELD, like the
# café morning: no time points (GameState.add_time_points / time_slot_change_due) and no
# opponents out anywhere but the forest (MapManager._load_and_spawn_opponents).
#
# CALLS (rung by MapManager._try_story_reminder the moment the player is free):
#   forest_call_ellie         ELLIE_CALL_STEPS walked around Celeste Harbour: "meet us at the
#                             forest entrance".
#   forest_reminder_alexander after her call the player dawdles (LATE below, whichever comes
#                             first): "are you coming or not?" - and he mentions it when they
#                             meet (LATE_FLAG).
#   forest_call_home          the forest scene is over and it's the afternoon: they've gone home.
# ============================================================

const DAY := 5
const MORNING := "Morning"
const FOREST_MAP := "Verdant_Forest"
const HARBOUR_MAP := "Celeste_Harbour"

## Raised the first time Verdant Forest loads on morning 5: the hold is over.
const ENTERED_FLAG := "forest_reopened_entered"
const ELLIE_CALL_FLAG := "forest_call_ellie_done"
## Alexander's "are you coming or not?" was rung (ForestTrioCutscene opens with a dig).
const LATE_FLAG := "forest_alexander_called"
const HOME_CALL_FLAG := "forest_call_home_done"

const ELLIE_CALL := "forest_call_ellie"
const ALEX_CALL := "forest_reminder_alexander"
const HOME_CALL := "forest_call_home"

## About two dozen steps.
const ELLIE_CALL_STEPS : float = 400.0
## Dawdling after Ellie's call. The walk from home to the forest is about 2,100.
const LATE := {"steps": 4200.0, "exits": 3, "talks": 12, "fish": 3}
const EXITS_KEY := "forest_reminder_exits"
const TALKS_KEY := "forest_reminder_talks"
const FISH_KEY  := "forest_reminder_fish"
## One reminder check's walk longer than this is a jump (a door, a reload), not steps.
const MAX_STEP_SAMPLE : float = 200.0

## Walked around the harbour this session (not saved: a quit starts the count again).
static var walked: float = 0.0
static var _last_map: String = ""
static var _last_pos: Vector2 = Vector2.ZERO


## Morning 5, the forest not entered yet.
static func holding() -> bool:
	return GameState.get_date() == DAY and GameState.get_time() == MORNING \
		and GameState.has_flag(GameState.INTRO_DONE_FLAG) and not GameState.has_flag(ENTERED_FLAG)


## Verdant_Forest.gd, before its cast spawns.
static func note_forest_entered() -> void:
	if holding():
		GameState.set_flag(ENTERED_FLAG)


static func _counting_late() -> bool:
	return holding() and GameState.has_flag(ELLIE_CALL_FLAG) and not GameState.has_flag(LATE_FLAG)


static func _bump(key: String) -> void:
	if _counting_late():
		GameState.progress[key] = int(GameState.progress.get(key, 0)) + 1
		GameState.save_progress()


static func note_npc_talk() -> void:
	_bump(TALKS_KEY)


static func note_exterior_return() -> void:
	_bump(EXITS_KEY)


static func note_fish_caught() -> void:
	_bump(FISH_KEY)


## MapManager's reminder check, twice a second while the player is free: the steps walked
## around the harbour.
static func note_player_at(map_name: String, pos: Vector2) -> void:
	if map_name != _last_map:
		_last_map = map_name
		_last_pos = pos
		return
	var step := pos.distance_to(_last_pos)
	_last_pos = pos
	if map_name == HARBOUR_MAP and holding() and step <= MAX_STEP_SAMPLE:
		walked += step


## The Phone_Calls.json id of the call owed right now, or "".
static func reminder_due() -> String:
	if holding():
		if not GameState.has_flag(ELLIE_CALL_FLAG):
			return ELLIE_CALL if walked >= ELLIE_CALL_STEPS else ""
		if GameState.has_flag(LATE_FLAG):
			return ""
		if walked >= float(LATE["steps"]) + ELLIE_CALL_STEPS \
				or int(GameState.progress.get(EXITS_KEY, 0)) >= int(LATE["exits"]) \
				or int(GameState.progress.get(TALKS_KEY, 0)) >= int(LATE["talks"]) \
				or int(GameState.progress.get(FISH_KEY, 0)) >= int(LATE["fish"]):
			return ALEX_CALL
		return ""
	if GameState.get_date() == DAY and GameState.get_time() == "Afternoon" \
			and GameState.has_flag(ForestTrioCutscene.FOREST_TRIO_DONE_FLAG) and not GameState.has_flag(HOME_CALL_FLAG):
		return HOME_CALL
	return ""


static func is_reminder(call_id: String) -> bool:
	return call_id in [ELLIE_CALL, ALEX_CALL, HOME_CALL]


## Called once `call_id` has hung up (a quit mid-call rings it again).
static func reminder_played(call_id: String) -> void:
	match call_id:
		ELLIE_CALL:
			GameState.set_flag(ELLIE_CALL_FLAG)
		ALEX_CALL:
			GameState.set_flag(LATE_FLAG)
		HOME_CALL:
			GameState.set_flag(HOME_CALL_FLAG)

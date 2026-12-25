class_name SilverStory
extends RefCounted
## ARRIVING IN PORT SILVER -- one stage at a time, from the first train to getting everything back
## on day 5. BaseMapScene asks begin_on() on every map load and blocked_text() at every door.
##
##   train      Train_Interior: the ride, and the theft
##   station    Port_Silver_Station: the police officer
##   city       Port_Silver: the walk to the hotel
##   hotel      Port_Silver_Hotel: Mum and Dad
##   upstairs   the player can walk about the hotel; the way out is shut until they see their room
##   bed        in their room: nothing left to do but sleep
##   morning    day 1. Outside the hotel everyone goes their own way
##   mart       Port_Silver_Card_Mart: Ellie has a new deck
##   deck       the deck seller is waiting to hand one over; Ellie won't let the player leave
##   ellie      the first match with it
##   settled    days 1-4: the city is open
##   burglar    day 5: Ellie rings from the lake. No matches, no time
##   returned   everything is back
##
## Characters files use it as `"requires": "story: upstairs..bed"` (from..to, both counted; one name
## alone = that stage or later). The story's own people are in Characters/Story_Cast.json.

const KEY := "silver_stage"
const STAGES := ["", "train", "station", "city", "hotel", "upstairs", "bed", "morning", "mart", "deck", "ellie",
	"settled", "burglar", "returned"]
const BURGLAR_DAY := 5
const CALL_ID := "silver_lake_call"
const CALLED_FLAG := "silver_lake_called"

const STATION := "Port_Silver_Station"
const CITY := "Port_Silver"
const HOTEL := "Port_Silver_Hotel"
const CORRIDOR := "Port_Silver_Hotel_Corridor"
const ROOM := "Port_Silver_Hotel_Room"
const MART := "Port_Silver_Card_Mart"
const LAKE := "Port_Silver_Lake"
const TOURNAMENT_DESK := "Neo_Tournament_Reception"
const TOURNAMENT_HALL := "Neo_Tournament_Hall"
## The first train waits until all of these exist.
const NEEDED_MAPS := [Travel.TRAIN_INTERIOR, STATION, CITY, HOTEL, CORRIDOR, ROOM, MART]

const STARTER_DECK := "res://Player_Data/Starter_Decks/%s.json"
const DROP_BAG_TEXT := "I should at least drop my bag off in my room first."
const LONG_DAY_TEXT := "Wow, it really has been a long day. I hope the bed is comfy!"
const LAKE_CLOSED_TEXT := "A sign on the gate says \"LAKE CLOSED. The path is flooded. Opening soon, probably. Sorry!\""
const TOURNAMENT_NOT_READY := "It's all paint pots and ladders in there. The poster says \"NEO GYM TOURNAMENT. COMING SOON!\""
const HALL_ENTRANTS_ONLY := "It's players only through there. I'll have to register at the desk first."
const HALL_NOT_STARTED := "They're still setting the tables out. The leaders arrive on day %d."
const HALL_FINISHED := "The tournament's over. They're stacking the chairs and arguing about who owns the trolley."
const ROOM_NOTICE := "While in Port Silver, you can now sleep in your hotel room bed at night."
const COLOURS_NOTICE := "New city, new colours! The menus are now Silver and Gold. You can change them back to Red and Blue in Options."
const COLOURS_TOLD_FLAG := "silver_gold_told"
const ELLIE_STOPS := {
	"deck": "Where are you going? Come on, get a deck while you're here!",
	"ellie": "Oi! Where do you think you're going? You've just got a brand new deck and you're not even going to try it out?!",
}
const FRIEND_ROOMS := {
	"Port_Silver_Hotel_Room_Olly_Ellie": "The door's locked. Ellie and Olly must both be out.",
	"Port_Silver_Hotel_Room_Alexander": "The door's locked. It doesn't look like Alexander's in.",
}


static func stage() -> String:
	return str(GameState.progress.get(KEY, ""))


static func set_stage(to: String) -> void:
	GameState.progress[KEY] = to
	GameState.save_progress()


static func reached(from: String) -> bool:
	return STAGES.find(stage()) >= STAGES.find(from)


## "upstairs..bed" or "settled".
static func in_range(spec: String) -> bool:
	var ends := spec.split("..")
	var now := STAGES.find(stage())
	return now >= STAGES.find(ends[0]) and (ends.size() < 2 or now <= STAGES.find(ends[1]))


static func ready_to_leave() -> bool:
	return reached("train") or NEEDED_MAPS.all(func(map_name: String) -> bool: return Travel.is_built(map_name)) \
			and _anybody_to_play()


## The starter decks are in, and so is somebody to play besides the bikers (the story's own people stand at a named marker).
static func _anybody_to_play() -> bool:
	if not SilverMorningCutscene.DECKS.keys().all(func(deck: String) -> bool: return FileAccess.file_exists(STARTER_DECK % deck)):
		return false
	var opponents: Dictionary = CharacterSchedule.load_map(CITY).get("opponents", {})
	return opponents.values().any(func(who: Dictionary) -> bool: return who.get("at") is Array and not who["at"][0] is String)


## Nobody battles until the player has a deck, nor on day 5 until the burglar is found.
static func no_opponents() -> bool:
	return Travel.in_silver() and (not reached("settled") or holding())


## Day 5's clock stands still until the player has met Ellie at the lake.
static func holding() -> bool:
	return stage() == "burglar" and Travel.in_silver()


# ============================================================
# WHAT THE MAPS ASK
# ============================================================

## Before a map's people are picked: day 5 begins.
static func note_day() -> void:
	if Travel.in_silver() and stage() == "settled" and GameState.get_date() >= BURGLAR_DAY:
		set_stage("burglar")


## Plays whatever this map has waiting. True when a scene started.
static func begin_on(map: BaseMapScene) -> bool:
	if SecondPlayer.is_active():
		return false
	if not Travel.in_silver():
		return false
	var here := map.get_map_data_name()
	match [stage(), here]:
		["train", Travel.TRAIN_INTERIOR]:
			TrainRideCutscene.start(map)
		["station", STATION], ["city", CITY], ["hotel", HOTEL]:
			SilverArrivalCutscene.start(map)
		["upstairs", ROOM]:
			_first_look_at_the_room()
		["morning", ROOM]:
			if GameState.has_flag(COLOURS_TOLD_FLAG):
				return false
			GameState.set_flag(COLOURS_TOLD_FLAG)
			MapManager.show_big_notice(COLOURS_NOTICE, func(): MapManager.end_cutscene_message())
		["morning", CITY], ["mart", MART]:
			SilverMorningCutscene.start(map)
		["deck", MART]:
			SilverMorningCutscene.hook_owner()
			return false
		["ellie", MART]:
			var played := GameState.get_opponent_record(SilverMorningCutscene.ELLIE)
			if played[0] + played[1] == 0:
				return false
			SilverMorningCutscene.start(map)
		["burglar", CITY]:
			BurglarCutscene.wait_at_the_lake(map)
			return false
		_:
			return false
	return true


static func _hall_text() -> String:
	if GameState.has_flag(NeoChampionCutscene.CHAMPION_SEEN_FLAG):
		return HALL_FINISHED
	if not Tournament.is_registered("neo"):
		return HALL_ENTRANTS_ONLY
	return "" if Tournament.has_started("neo") else HALL_NOT_STARTED % int(Tournament.INFO["neo"]["starts"])


static func _first_look_at_the_room() -> void:
	set_stage("bed")
	MapManager.show_big_notice(ROOM_NOTICE, func(): MapManager.end_cutscene_message())


## Why a door here won't open just now ("" = it does).
static func blocked_text(from_map: String, to_map: String) -> String:
	if not Travel.in_silver():
		return ""
	if to_map == LAKE and not reached("returned"):
		return LAKE_CLOSED_TEXT
	if to_map == TOURNAMENT_DESK and not (reached("returned") and Tournament.is_ready("neo")):
		return TOURNAMENT_NOT_READY
	if to_map == TOURNAMENT_HALL:
		return _hall_text()
	if FRIEND_ROOMS.has(to_map) and _is_empty(to_map):
		return FRIEND_ROOMS[to_map]
	match stage():
		"upstairs":
			if from_map == HOTEL and to_map == CITY:
				return DROP_BAG_TEXT
		"bed":
			if from_map in [ROOM, HOTEL]:
				return LONG_DAY_TEXT
		"deck", "ellie":
			if from_map == MART:
				return ELLIE_STOPS[stage()]
	return ""


## A door that won't open: Ellie stops the player herself, the hotel's are the player's own thoughts, and
## anything else is a plain notice.
static func say_at_door(text: String) -> void:
	if text in ELLIE_STOPS.values():
		var ellie := CharacterSchedule.merge_constants({}, "npcs", SilverMorningCutscene.ELLIE_NPC)
		MapManager.show_cutscene_message(text, {"name": ellie["friendly_name"], "sprite": ellie["sprite"],
				"colour": ellie["message_colour"]}, func(): MapManager.end_cutscene_message())
	elif text in [DROP_BAG_TEXT, LONG_DAY_TEXT]:
		MapManager.show_player_thought(text)
	else:
		MapManager._show_message_with_ok(text)


static func _is_empty(map_name: String) -> bool:
	var cast := CharacterSchedule.cast_for(map_name, GameState.get_date(), GameState.get_time(),
			Callable(MapManager, "evaluate_condition"))
	return cast["npcs"].is_empty()


## The first night in the hotel room is over (GuestBed): Port Silver has its own colours.
static func slept() -> void:
	if stage() == "bed":
		set_stage("morning")
		GameState.set_flag(UITheme.SILVER_GOLD_FLAG)
		GameState.set_ui_theme(UITheme.SILVER_GOLD)


## MapManager._try_story_reminder: Ellie rings on day 5.
static func reminder_due() -> String:
	if MapManager.get_map_data() != CITY:
		return ""
	if stage() == "burglar" and not GameState.has_flag(CALLED_FLAG):
		return CALL_ID
	if stage() == "returned" and not GameState.has_flag(PokemonSitter.NUMBER_FLAG):
		return PokemonSitter.OLLY_CALL_ID
	return ""

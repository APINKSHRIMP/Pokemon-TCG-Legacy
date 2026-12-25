class_name SilverDays
extends RefCounted
## THE DAYS IN PORT SILVER, once the city is open (SilverStory "settled" and "returned"). Every scene
## waits in its place from its day on until the player walks in, at most one per time of day, so
## nothing is missed by being somewhere else.
##
##   map      where it plays. With `mark` it waits at that Marker2D; without, it starts on the way in
##   day      the first day it can happen          times    the times of day it can
##   after    a scene that must have been seen     stages   SilverStory stages (default: any)
##   flag     a story flag that must be up         until    a story flag that ends its chance
##   lobby    Mum and Dad at the desk: one a day, and never in the same time of day as another scene
##
## `"requires": "scene: pools"` in a Characters file puts somebody there while a scene is waiting.

const SEEN := "silver_day_%s"
const SLOT_KEY := "silver_scene_slot"
const LOBBY_KEY := "silver_lobby_day"
const RESTAURANT := "Port_Silver_Restaurant"
const FRIENDS_ROOM := "Port_Silver_Hotel_Room_Olly_Ellie"
const DAYTIME := ["Morning", "Afternoon", "Evening"]
const LATE := ["Evening", "Night"]
const NEAR := 110.0

const SCENES := {
	"dinner_one": {"map": RESTAURANT, "day": 1, "times": LATE, "stages": "settled..settled"},
	"docks": {"map": SilverStory.CITY, "mark": "Docks_Alexander", "day": 2, "times": DAYTIME},
	"pools": {"map": SilverStory.CITY, "mark": "Rock_Pool_Player", "day": 3, "times": DAYTIME},
	"telly": {"map": FRIENDS_ROOM, "day": 3, "times": ["Night", "Bedtime"], "after": "pools"},
	"silver": {"map": SilverStory.CITY, "mark": "Silver_Meet", "day": 4, "times": DAYTIME},
	"party": {"map": SilverStory.HOTEL, "day": 5, "times": LATE, "stages": "returned"},
	"breakfast": {"map": SilverStory.HOTEL, "day": 6, "times": ["Morning"], "stages": "returned", "after": "docks"},
	"bill_leaves": {"map": SilverStory.STATION, "day": 7, "times": DAYTIME, "after": "docks"},
	"tower": {"map": SilverStory.CITY, "mark": "Silver_Meet", "day": 8, "times": DAYTIME, "after": "silver"},
	"thief": {"map": SilverStory.HOTEL, "day": 9, "times": DAYTIME, "stages": "returned"},
	"dinner_last": {"map": RESTAURANT, "day": 9, "times": LATE, "after": "thief", "until": NeoChampionCutscene.WON_FLAG},
	"dinner_silph": {"map": RESTAURANT, "day": 10, "times": LATE, "after": "breakfast", "flag": NeoChampionCutscene.CHAMPION_SEEN_FLAG},
	"lobby_1": {"map": SilverStory.HOTEL, "day": 1, "lobby": true, "stages": "settled..settled"},
	"lobby_2": {"map": SilverStory.HOTEL, "day": 2, "lobby": true, "stages": "settled..settled", "after": "lobby_1"},
	"lobby_3": {"map": SilverStory.HOTEL, "day": 3, "lobby": true, "stages": "settled..settled", "after": "lobby_2"},
	"lobby_4": {"map": SilverStory.HOTEL, "day": 4, "lobby": true, "stages": "settled..settled", "after": "lobby_3"},
	"lobby_6": {"map": SilverStory.HOTEL, "day": 6, "lobby": true, "stages": "returned"},
	"lobby_7": {"map": SilverStory.HOTEL, "day": 7, "lobby": true, "after": "docks", "until": SEEN % "bill_leaves"},
	"lobby_8": {"map": SilverStory.HOTEL, "day": 8, "lobby": true, "after": "silver", "until": SEEN % "tower"},
}


static func seen(id: String) -> bool:
	return GameState.has_flag(SEEN % id)


## Written down as a scene ends.
static func done(id: String) -> void:
	if SCENES[id].has("lobby"):
		GameState.progress[LOBBY_KEY] = GameState.get_date()
	else:
		GameState.progress[SLOT_KEY] = _slot()
	GameState.set_flag(SEEN % id)


static func is_due(id: String) -> bool:
	var scene: Dictionary = SCENES[id]
	if not Travel.in_silver() or seen(id) or SilverStory.holding() or not SilverStory.in_range(scene.get("stages", "settled")):
		return false
	if GameState.get_date() < int(scene["day"]) or not GameState.get_time() in scene.get("times", [GameState.get_time()]):
		return false
	if scene.has("after") and not seen(scene["after"]):
		return false
	if scene.has("flag") and not GameState.has_flag(scene["flag"]) or scene.has("until") and GameState.has_flag(scene["until"]):
		return false
	if scene.has("lobby") and int(GameState.progress.get(LOBBY_KEY, 0)) == GameState.get_date():
		return false
	return GameState.progress.get(SLOT_KEY, "") != _slot()


static func _slot() -> String:
	return "%d %s" % [GameState.get_date(), GameState.get_time()]


## Plays, or sets waiting, whatever this map has. True when a scene started.
static func begin_on(map: BaseMapScene) -> bool:
	if SecondPlayer.is_active():
		return false
	if not Travel.in_silver():
		return false
	var here := map.get_map_data_name()
	if here == SilverStory.CITY and SilverRivalCutscene.back_from_match():
		SilverRivalCutscene.start(map, "silver_after")
		return true
	for id: String in SCENES:
		var scene: Dictionary = SCENES[id]
		if scene["map"] != here or seen(id):
			continue
		if scene.has("mark"):
			SceneTrigger.wait_at(map, scene["mark"], NEAR, play.bind(map, id), is_due.bind(id))
		elif is_due(id):
			play(map, id)
			return true
	return false


static func play(map: Node2D, id: String) -> void:
	if id in ["silver", "tower"]:
		SilverRivalCutscene.start(map, id)
	elif SCENES[id].has("lobby") or id in ["party", "thief"]:
		LobbyCutscene.start(map, id)
	else:
		SilverDaysCutscene.start(map, id)

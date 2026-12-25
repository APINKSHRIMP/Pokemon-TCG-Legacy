class_name GoldDays
extends RefCounted
## THE DAYS IN GOLDRIDGE. Every scene waits in its place from its day on until the player walks in, at most one per time
## of day (the first day's four follow straight on from each other).
##
##   map      where it plays. With `mark` it waits at that Marker2D; without, it starts on the way in
##   day      the first day it can happen          times    the times of day it can
##   after    a scene that must have been seen     chain    may come in the same time of day as the one before it
##   flag     a story flag that must be up
##   silver   it plays in Port Silver, not here
##
## `"requires": "scene: arrive"` in a Characters file puts somebody there while a scene is waiting, and
## `"requires": "flag: gold_day_lab"` once it has been seen.

const SEEN := "gold_day_%s"
const SLOT_KEY := "gold_scene_slot"
const DAYTIME := ["Morning", "Afternoon", "Evening"]
const LATE := ["Evening", "Night"]
const NEAR := 90.0

const SCENES := {
	"arrive": {"map": Goldridge.HARBOUR, "day": 1, "chain": true},
	"ridge": {"map": Goldridge.RIDGE, "day": 1, "after": "arrive", "chain": true},
	"lab": {"map": Goldridge.LAB, "day": 1, "after": "ridge", "chain": true},
	"inn": {"map": Goldridge.INN, "day": 1, "after": "lab", "chain": true},
	"breakfast": {"map": Goldridge.INN, "day": 2, "times": DAYTIME, "after": "inn"},
	"practice": {"map": Goldridge.LAB, "day": 2, "times": DAYTIME, "after": "breakfast"},
	"launch": {"map": Goldridge.ARENA, "day": 2, "times": LATE, "after": "practice", "chain": true},
	"fever": {"map": Goldridge.HARBOUR, "mark": "Rocket_Stall", "day": 3, "times": DAYTIME, "after": "launch"},
	"aquarium": {"map": Goldridge.AQUARIUM, "day": 3, "times": DAYTIME, "after": "launch"},
	"bill": {"map": Goldridge.LAB, "day": 4, "times": DAYTIME, "after": "launch"},
	"clouds": {"map": Goldridge.RIDGE, "mark": "Lookout_Player", "day": 5, "times": DAYTIME, "after": "launch"},
	"giovanni": {"map": Goldridge.RIDGE, "mark": "Card_Table", "day": 5, "times": DAYTIME, "after": "clouds"},
	"mine": {"map": Goldridge.MINE, "mark": "Pan_Player", "day": 6, "times": DAYTIME, "after": "aquarium"},
	"tunnel": {"map": Goldridge.TUNNEL, "day": 7, "times": LATE, "after": "aquarium"},
	"announce": {"map": Goldridge.HARBOUR, "mark": "Rocket_Stall", "day": 8, "times": DAYTIME, "after": "fever"},
	"sunset": {"map": Goldridge.RIDGE, "mark": "Lookout_Player", "day": 9, "times": ["Afternoon", "Evening"], "after": "clouds",
		"flag": GoldCup.WON_FLAG},
	"party": {"map": SilverStory.HOTEL, "day": 1, "times": ["Afternoon", "Evening", "Night"], "after": "sunset", "silver": true},
}


static func seen(id: String) -> bool:
	return GameState.has_flag(SEEN % id)


static func done(id: String) -> void:
	GameState.progress[SLOT_KEY] = _slot()
	GameState.set_flag(SEEN % id)


static func is_due(id: String) -> bool:
	var scene: Dictionary = SCENES[id]
	if Travel.region() != (Travel.SILVER if scene.has("silver") else Travel.GOLD) or seen(id):
		return false
	if GameState.get_date() < int(scene["day"]) or not GameState.get_time() in scene.get("times", [GameState.get_time()]):
		return false
	if scene.has("after") and not seen(scene["after"]) or scene.has("flag") and not GameState.has_flag(scene["flag"]):
		return false
	return scene.has("chain") or GameState.progress.get(SLOT_KEY, "") != _slot()


static func _slot() -> String:
	return "%s %d %s" % [Travel.region(), GameState.get_date(), GameState.get_time()]


## Plays, or sets waiting, whatever this map has. True when a scene started.
static func begin_on(map: BaseMapScene) -> bool:
	if SecondPlayer.is_active():
		return false
	if Travel.in_harbour():
		return false
	var here := map.get_map_data_name()
	if here == Goldridge.ARENA and GoldDaysCutscene.back_from_match():
		GoldDaysCutscene.start(map, "launch_after")
		return true
	for id: String in SCENES:
		var scene: Dictionary = SCENES[id]
		if scene["map"] != here or seen(id):
			continue
		if scene.has("mark"):
			SceneTrigger.wait_at(map, scene["mark"], NEAR, GoldDaysCutscene.start.bind(map, id), is_due.bind(id))
		elif is_due(id):
			GoldDaysCutscene.start(map, id)
			return true
	return here == Goldridge.ARENA and GoldCup.begin_on(map)

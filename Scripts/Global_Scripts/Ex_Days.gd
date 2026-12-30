class_name ExDays
extends RefCounted
## THE SECOND PLAYER'S DAYS, in the EX League and in Holon. The scenes live with the words, in one cutscene class for each
## area (_casts), each with its own SCENES table and a run_<id>() for every entry. Every scene waits in its place
## until the player walks in, at most one per time of day.
##
##   map      where it plays. With `mark` it waits at that Marker2D; without, it starts on the way in
##   talk_to  not a scene that waits: it is what this person says when they are next talked to, where they stand
##   times    the times of day it can              after    a scene that must have been seen
##   chain    may come in the same time of day as the one before it
##   flag     a story flag (or a list of them) that must be up
##   wins     how many more people must have been beaten since the scene in `after`
##   area_wins  how many people of its area must have been beaten
##   region   where, if not in the EX League
##
## `"requires": "scene: arrive"` in a Characters file puts somebody there while a scene is waiting, and
## `"requires": "flag: ex_day_arrive"` once it has been seen.

static var _casts: Array = [ExHubCutscene, ExCampCutscene, ExDesertCutscene, ExSpaceCutscene, ExCityCutscene, ExEliteCutscene,
		HolonForestCutscene, HolonVillageCutscene, HolonIslandCutscene]
const SEEN := "ex_day_%s"
const SLOT_KEY := "ex_scene_slot"
## scene -> how many people had been beaten when it was seen.
const WHEN_KEY := "ex_scene_wins"
const NEAR := 90.0
const WAVE_EVERY := 4.0

static var _scenes: Dictionary = {}


## id -> its entry, with the class it is in as "cast".
static func scenes() -> Dictionary:
	if _scenes.is_empty():
		for cast in _casts:
			for id: String in cast.SCENES:
				_scenes[id] = (cast.SCENES[id] as Dictionary).merged({"cast": cast})
	return _scenes


static func seen(id: String) -> bool:
	return GameState.has_flag(SEEN % id)


static func done(id: String) -> void:
	GameState.progress[SLOT_KEY] = _slot()
	var wins: Dictionary = GameState.progress.get(WHEN_KEY, {})
	wins[id] = ExLeague.all_wins()
	GameState.progress[WHEN_KEY] = wins
	GameState.set_flag(SEEN % id)


static func is_due(id: String) -> bool:
	var scene: Dictionary = scenes()[id]
	if not SecondPlayer.is_active() or Travel.region() != scene.get("region", Travel.EX) or seen(id):
		return false
	if not GameState.get_time() in scene.get("times", [GameState.get_time()]):
		return false
	var flags: Variant = scene.get("flag", [])
	if not (flags if flags is Array else [flags]).all(GameState.has_flag):
		return false
	if scene.has("area_wins") and ExLeague.area_wins(ExLeague.area_of(scene["map"])) < int(scene["area_wins"]):
		return false
	if scene.has("after"):
		var before: int = (GameState.progress.get(WHEN_KEY, {}) as Dictionary).get(scene["after"], 0)
		if not seen(scene["after"]) or ExLeague.all_wins() < before + int(scene.get("wins", 0)):
			return false
	return scene.has("chain") or GameState.progress.get(SLOT_KEY, "") != _slot()


static func _slot() -> String:
	return "%s %d %s" % [Travel.region(), GameState.get_date(), GameState.get_time()]


## Plays, or sets waiting, whatever this map has. True when a scene started.
static func begin_on(map: BaseMapScene) -> bool:
	if not SecondPlayer.is_active() or not ExLeague.here():
		return false
	var here := map.get_map_data_name()
	for id: String in scenes():
		var scene: Dictionary = scenes()[id]
		if scene["map"] != here or seen(id):
			continue
		if scene.has("talk_to"):
			_wave_over(map, id)
			continue
		if scene.has("mark"):
			SceneTrigger.wait_at(map, scene["mark"], NEAR, play.bind(map, id), is_due.bind(id))
		elif is_due(id):
			play(map, id)
			return true
	ExLeague.show_notices(map)
	return false


## Somebody with something to tell shows it over their head every so often.
static func _wave_over(map: BaseMapScene, id: String) -> void:
	while is_instance_valid(map) and map.is_inside_tree() and not seen(id):
		await map.get_tree().create_timer(WAVE_EVERY).timeout
		if not is_instance_valid(map) or not map.is_inside_tree():
			return
		if not MapManager.cutscene_active and is_due(id):
			SpeechEmote.play(MapManager.person_called(scenes()[id]["talk_to"]), "!")


## What `who` has to say just now that is more than their usual words, "" for nothing.
static func talk_of(map_name: String, who: String) -> String:
	if not SecondPlayer.is_active() or not ExLeague.here():
		return ""
	for id: String in scenes():
		var scene: Dictionary = scenes()[id]
		if scene.get("talk_to", "") == who and scene["map"] == map_name and is_due(id):
			return id
	return ""


static func play(map: BaseMapScene, id: String) -> void:
	var scene: PartyCutscene = scenes()[id]["cast"].new()
	scene.install(map)
	await scene.call("run_" + id)
	ExLeague.show_notices(map)

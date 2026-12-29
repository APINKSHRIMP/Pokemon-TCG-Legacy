class_name PhoneContacts
extends RefCounted

## Who the player can ring, where they are right now, and what they say.
## The words are NPC_and_Opponent_Data/Phone_Chat.json; its "_readme" explains the pools.

const CHAT_PATH := "res://NPC_and_Opponent_Data/Phone_Chat.json"
const SAID_KEY := "phone_said"       ## who -> the last lines used, so nothing repeats for a while
const SAID_KEPT := 60
## How likely each kind of line is, when there is one that fits.
const WEIGHTS := {"news": 4, "them_at": 3, "you_at": 3, "day": 3, "slot": 2, "any": 2}
const HOME := "home"
## Everyone who came along on the train lives in Port Silver from then on.
## Where Alexander works from the end of chapter 2.5 on: nowhere the player can go.
const KANTO := "kanto"
const TRAVELLERS := ["Ellie", "Olly", "Alexander", "Mum", "Dad"]
## How the map names of each region away from the harbour start.
const REGION_MAPS := {Travel.SILVER: ["Port_Silver", "Neo_Tournament"], Travel.GOLD: ["Goldridge"],
	Travel.EX: ["EX_"], Travel.HOLON: ["Holon_"]}
const AWAY_POOLS := ["them_at", "slot", "day", "news", "any", "away", "story"]

static var _chat: Dictionary = {}


static func chat() -> Dictionary:
	if _chat.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(CHAT_PATH))
		_chat = parsed if parsed is Dictionary else {}
	return _chat


## Names in the order they are listed, only those whose number the player has.
static func numbers() -> Array:
	var out: Array = []
	if SecondPlayer.is_active():   # they have only just moved here
		return out
	for who: String in chat():
		if not who.begins_with("_") and _fits(chat()[who]):
			out.append(who)
	return out


static func info(who: String) -> Dictionary:
	var c: Dictionary = chat().get(who, {})
	var look: Dictionary = c.get("look", {}).duplicate()
	for alt: Dictionary in c.get("looks", []):
		if _fits(alt) and (not alt.has("at") or String(where_is(who)["map"]) in alt["at"]):
			look.merge(alt, true)
			break
	return look


## {"map": the map they are on or "home", "node": the live actor when it is this map}
static func where_is(who: String) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop()
	for group in ["opponents", "npcs"]:
		for node in tree.get_nodes_in_group(group):
			var tracking := String(node.get("opponent_name") if group == "opponents" else node.get("npc_name"))
			var friendly := String(node.get("friendly_name")) if "friendly_name" in node else ""
			if is_them(who, tracking, friendly) and (node as CanvasItem).is_visible_in_tree():
				return {"map": MapManager.get_map_data(), "node": node}
	if home_region(who) != Travel.region():
		return {"map": HOME, "node": null}
	for map_name: String in CharacterSchedule.map_names():
		if map_name == MapManager.get_map_data() or _region_of_map(map_name) != home_region(who):
			continue
		var cast := CharacterSchedule.cast_for(map_name, GameState.get_date(), GameState.get_time(), MapManager.evaluate_condition)
		if Tournament.of_map(map_name) != "":
			cast = Tournament.apply(Tournament.of_map(map_name), cast, null, false)
		for section in ["opponents", "npcs"]:
			for entry: Dictionary in cast.get(section, []):
				if is_them(who, String(entry.get("name", "")), String(entry.get("friendly_name", ""))) \
						and MapManager.evaluate_condition(entry.get("condition", {})):
					return {"map": map_name, "node": null}
	return {"map": HOME, "node": null}


## Where they are staying: the three follow the story from city to city, everybody else stays put.
static func home_region(who: String) -> String:
	if not who in TRAVELLERS or not Chapter.two_started():
		return Travel.HARBOUR
	if who == "Alexander" and GoldDays.seen("party"):
		return KANTO
	var gone := Goldridge.is_open() if who == "Alexander" else GoldDays.seen("arrive")
	return Travel.GOLD if gone and not GoldDays.seen("sunset") else Travel.SILVER


static func _region_of_map(map_name: String) -> String:
	for region: String in REGION_MAPS:
		if REGION_MAPS[region].any(func(start: String) -> bool: return map_name.begins_with(start)):
			return region
	return Travel.HARBOUR


## Everything `who` might say, from where they live now.
static func _words(who: String) -> Dictionary:
	var c: Dictionary = (chat()[who] as Dictionary).duplicate()
	var region := home_region(who)
	if region != Travel.HARBOUR and c.has(region):
		for pool: String in AWAY_POOLS:
			c[pool] = c[region].get(pool, {})
		for pool: String in ["hello", "bye"]:
			c[pool] = c[region].get(pool, c[pool])
		c["you_at"] = (c.get("you_at", {}) as Dictionary).merged(c[region].get("you_at", {}), true)
	return c


## "Ellie 5" and "Fish Shop Olly" are Ellie and Olly; "Holly" is nobody.
static func is_them(who: String, tracking: String, friendly: String) -> bool:
	var words := RegEx.new()
	words.compile("\\b%s\\b" % who)
	return words.search(friendly) != null or words.search(tracking) != null


## What they say to a call made now. Empty = nobody picks up.
static func reply(who: String, at: Dictionary) -> Array:
	if who == PokemonSitter.WHO:
		return PokemonSitter.call_lines() if GameState.get_time() != "Bedtime" else []
	if at["node"] != null or GameState.get_time() == "Bedtime":
		return []
	for rule in _words(who).get("away", []):
		if _fits(rule):
			return []
	if Tournament.of_map(at["map"]) != "":
		return []   # mid-match
	var story := _story_reply(who)
	if not story.is_empty():
		return story
	if MewtwoTale.due(who):
		return [_words(who)["hello"].pick_random()] + MewtwoTale.tell(who).map(_spoken) + [_words(who)["bye"].pick_random()]
	return _small_talk(who, String(at["map"]))


## A story call still waiting on the player: ringing back gets the same answer.
static func _story_reply(who: String) -> Array:
	var open: Dictionary = _words(who).get("story", {})
	if RegistrationReminders.first_call_due() or RegistrationReminders._counting():
		return open.get("registration", [])
	if CafeBreakfastCutscene.is_active() and CafeBreakfastCutscene.stage() == CafeBreakfastCutscene.STAGE_NONE:
		return open.get("cafe", [])
	if ForestReopening.holding():
		return open.get("forest", [])
	for rule: Dictionary in open.get("rules", []):
		if _fits(rule):
			return rule["says"]
	return []


static func _small_talk(who: String, their_map: String) -> Array:
	var c := _words(who)
	var time := GameState.get_time()
	var pools := {
		"them_at": c.get("them_at", {}).get(their_map, []),
		"you_at": c.get("you_at", {}).get(MapManager.get_map_data(), []),
		"slot": c.get("slot", {}).get(time, []),
		"any": c.get("any", []),
		"day": [], "news": [],
	}
	for spec: String in c.get("day", {}):
		var parts := spec.split(" ")
		if CharacterSchedule.days_match(parts[0], GameState.get_date()) \
				and (parts.size() < 2 or CharacterSchedule.times_match(parts[1], time)):
			pools["day"].append_array(c["day"][spec])
	for rule: Dictionary in c.get("news", []):
		if _fits(rule):
			pools["news"].append_array(rule["says"])

	var score_line := FriendScore.line(who, "phone")
	if score_line != "":
		pools["any"] = pools["any"] + [score_line]

	var said: Dictionary = GameState.progress.get(SAID_KEY, {})
	var used: Array = said.get(who, [])
	var choices: Array = []
	for fresh_only in [true, false]:
		for kind: String in WEIGHTS:
			var lines: Array = pools[kind].filter(func(l) -> bool: return not fresh_only or not _mark(l) in used)
			for i in (WEIGHTS[kind] if not lines.is_empty() else 0):
				choices.append(lines)
		if not choices.is_empty():
			break
	if choices.is_empty():
		return []
	var line = (choices.pick_random() as Array).pick_random()
	used.erase(_mark(line))
	used.append(_mark(line))
	said[who] = used.slice(-SAID_KEPT)
	GameState.progress[SAID_KEY] = said
	GameState.save_progress()
	var middle: Array = line if line is Array else [line]
	return [c["hello"].pick_random()] + middle + [c["bye"].pick_random()]


## A line written for a message box, without the emotes that play over a person's head.
static func _spoken(text: String) -> String:
	return text.replace(" [!]", "").replace(" [?]", "")


static func _mark(line) -> int:
	return str(line).hash()


static func _fits(rule: Dictionary) -> bool:
	if rule.has("days") and not CharacterSchedule.days_match(rule["days"], GameState.get_date()):
		return false
	if rule.has("times") and not CharacterSchedule.times_match(rule["times"], GameState.get_time()):
		return false
	return MapManager.evaluate_condition(CharacterSchedule.to_condition(rule.get("requires")))

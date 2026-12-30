class_name ExLeague
extends RefCounted
## THE POKEMON EX LEAGUE (chapter 3) AND HOLON (chapter 4) -- both are the second player's. What the two regions share: who the
## minibosses and bosses of each area are and what beating them opens, the packs on the shelves, the planes, the doors that
## are still shut, and which cards may be played. Their scenes are in ExDays.
##
## Beating somebody in AREAS raises flags: ex_mini_<area>, ex_boss_<area>, then ex_minis / ex_bosses once the four of the
## League are all done, ex_elite after the Elite Four and ex_champion after the last final. Characters files put people
## there with "requires": "flag: ex_minis".

const HUB := "EX_Hub"
const SHOP := "EX_Card_Shop"
const HOTEL := "EX_Hotel"
const HOTEL_ROOM := "EX_Hotel_Room"
const ELITE_HALL := "EX_Elite_Hall"
## Each opens once everybody before it has been beaten.
const CHAMBERS := ["EX_Elite_Sidney", "EX_Elite_Phoebe", "EX_Elite_Glacia", "EX_Elite_Drake", "EX_Elite_Final"]
const CAMP := "EX_Camp"
const DESERT := "EX_Desert"
const SPACE := "EX_Space"
const CITY := "EX_City"
const AIRFIELD := "EX_Airfield"
const FOREST := "Holon_Mirage_Forest"
const VILLAGE := "Holon_Village"
const LAKE := "Holon_Lake"
const ISLAND := "Holon_Crystal_Island"
const CAVE := "Holon_Crystal_Cave"

const MINI_FLAG := "ex_mini_%s"
const BOSS_FLAG := "ex_boss_%s"
const FIRST_MINI_FLAG := "ex_first_mini"
const MINIS_FLAG := "ex_minis"
const BOSSES_FLAG := "ex_bosses"
const ELITE_FLAG := "ex_elite"
const CHAMPION_FLAG := "ex_champion"
const HOLON_FLAG := "holon_invited"
const HOLON_DONE_FLAG := "holon_champion"

## area -> `mini` and `boss` {who: [names], need: how many of them}, and the sets each opens.
const AREAS := {
	"camp": {"map": CAMP, "mini": {"who": ["Team Aqua Leader Archie", "Team Magma Leader Maxie"], "need": 1}, "sets": ["ex4", "ex7"],
		"boss": {"who": ["Businessman Giovanni", "Rocket Partner Archie", "Rocket Partner Maxie"], "need": 3}},
	"desert": {"map": DESERT, "mini": {"who": ["Dig Leader Cassandra"], "need": 1}, "sets": ["ex3", "ex5"],
		"boss": {"who": ["Tomb Keeper Obadiah", "Tomb Keeper Isidora", "Tomb Keeper Ferdinand"], "need": 3}},
	"space": {"map": SPACE, "mini": {"who": ["Mission Controller Octavia"], "need": 1}, "sets": ["ex8", "ex9"],
		"boss": {"who": ["Psychic Twin Tate", "Psychic Twin Liza"], "need": 2}},
	"city": {"map": CITY, "mini": {"who": ["Kimono Sister Umeko", "Kimono Sister Sayo", "Kimono Sister Kikyo", "Kimono Sister Azami", "Kimono Sister Hagi"], "need": 3},
		"sets": ["ex6", "ex10"], "boss": {"who": ["City Leader Misty", "City Leader Sabrina"], "need": 2}},
	"forest": {"map": FOREST, "mini": {"who": ["Nearly There Algernon"], "need": 1}},
	"village": {"map": VILLAGE, "boss": {"who": ["Holon Head Researcher"], "need": 1}},
	"lake": {"map": LAKE, "boss": {"who": ["Lake Warden Ondine"], "need": 1}},
	"island": {"map": ISLAND, "boss": {"who": ["Dragon Keeper Thessaly"], "need": 1}},
	"cave": {"map": CAVE, "boss": {"who": ["Crystal Champion"], "need": 1}},
}
## Every map with players in it -> whose wins they count for.
const AREA_OF_MAP := {
	HUB: "hub", SHOP: "hub", HOTEL: "hub", AIRFIELD: "hub",
	CAMP: "camp", "EX_Camp_Aqua_Tent": "camp", "EX_Camp_Magma_Tent": "camp",
	DESERT: "desert", "EX_Tomb_Rock": "desert", "EX_Tomb_Ice": "desert", "EX_Tomb_Steel": "desert",
	SPACE: "space", "EX_Space_Centre": "space",
	CITY: "city", "EX_City_Theatre": "city", "EX_City_Restaurant": "city",
	FOREST: "forest",
	VILLAGE: "village", "Holon_Lab": "village", "Holon_Guest_House": "village", "Holon_Card_Shop": "village",
	LAKE: "lake", ISLAND: "island", CAVE: "cave",
}
const PEOPLE := "res://NPC_and_Opponent_Data/Characters/%s.json"
const LEAGUE_AREAS := ["camp", "desert", "space", "city"]
const HOLON_AREAS := ["forest", "village", "lake", "island", "cave"]
const HOLON_MAPS := [FOREST, VILLAGE, LAKE, ISLAND, CAVE]
## In walking order. Whoever is in charge of a place has to be beaten before the way on opens.
const HOLON_WAY := [
	{"flag": "ex_mini_forest", "to": VILLAGE, "opens": "ex11", "shut": "I still don't know where I am. Neither does anybody else in here. Somebody called Algernon says he's nearly there."},
	{"flag": "ex_boss_village", "to": LAKE, "opens": "ex13", "shut": "The gate to the lake's shut. \"INSTRUMENTS IN USE. ASK THE HEAD RESEARCHER.\""},
	{"flag": "ex_boss_lake", "to": ISLAND, "opens": "ex15", "shut": "The ferryman's not going anywhere until the Lake Warden says so."},
	{"flag": "ex_boss_island", "to": CAVE, "opens": "ex14", "shut": "There's a rope across the way into the cave, and a dragon keeper who's very proud of the knot."},
]
const ELITE := ["Elite Four Sidney", "Elite Four Phoebe", "Elite Four Glacia", "Elite Four Drake"]
const FINALISTS := ["Ellie In The Final", "Olly In The Final", "Alexander In The Final", "The First Player"]
const STARTING_SETS := ["ex1", "ex2"]
const LAST_SET := "ex16"

const MINI_NOTICE := {
	"camp": "You've settled the camp's argument! Well, half of it.\nTeam Magma vs Team Aqua and Team Rocket Returns packs are now on sale in the League's card shop.",
	"desert": "You've beaten the digging club!\nDragon and Hidden Legends packs are now on sale in the League's card shop.",
	"space": "You've beaten Mission Control!\nDeoxys and Emerald packs are now on sale in the League's card shop.",
	"city": "Three of the five sisters agree that you're good!\nFireRed & LeafGreen and Unseen Forces packs are now on sale in the League's card shop.",
	"forest": "You're out of the woods!\nThe way to Holon is open, and Delta Species packs are on sale there.",
}
const MINIS_NOTICE := "All four areas know your name now!\nThe harder half of every area has opened, and Power Keepers packs are on sale in the League's card shop."
const BOSS_NOTICE := {
	"camp": "The camp is yours! There's a new badge drawn on the scoreboard, with a tent on it.",
	"desert": "The three tombs have been beaten! There's a new badge drawn on the scoreboard, with a teacup on it.",
	"space": "You've beaten the stars! There's a new badge drawn on the scoreboard, with a rocket on it.",
	"city": "The city has bowed to you! There's a new badge drawn on the scoreboard, with a flower on it.",
	"village": "The report is finished!\nHolon Phantoms packs are now on sale, and the gate to Holon Lake is open.",
	"lake": "You've beaten the Lake Warden!\nDragon Frontiers packs are now on sale, and the ferry to the crystal island is running.",
	"island": "The dragon keeper has untied the rope!\nCrystal Guardians packs are now on sale, and the crystal cave is open.",
	"cave": "You've won the last tournament in Holon!\nThere's no prize money. Everybody's very jealous.",
}
const BOSSES_NOTICE := "All four badges!\nThe doors of the Elite Hall are open."

const FORMAT_EX := "ex"
const FORMAT_HOLON := "holon"
const FORMATS := [FORMAT_EX, FORMAT_HOLON]
const HOLON_SETS := ["ex11", "ex12", "ex13", "ex14", "ex15"]
const OTHER_EX_SETS := ["np", "pop1", "pop2", "pop3", "pop4", "pop5"]
const CHIP_TEXT := {FORMAT_EX: "EX", FORMAT_HOLON: "Holon"}
const RULE_TEXT := {
	FORMAT_EX: "Only cards from the EX sets are allowed (basic Energy from any set is fine).",
	FORMAT_HOLON: "Cards from outside go wrong in Holon. Only Legend Maker, Delta Species, Holon Phantoms, Crystal Guardians and Dragon Frontiers are allowed (basic Energy from any set is fine).",
}

const PILOT := "pilot"
const SCOTT := "ex_scott"
const SERVICES := [PILOT, SCOTT]
const PLANE_HOURS := 3.0
const PLANE_MARKER := "Plane_Arrival"
## pilot -> where to, and what they say.
const FLIGHTS := {
	"Pilot Wilma": {"to": Travel.SILVER_DOCKS, "ask": "I fly to Port Silver and back. Three hours, one biscuit. Shall we go?"},
	"Pilot Amelia": {"to": AIRFIELD, "ask": "The EX League's straight over there, about three hours. The seats go back, but only the one. Shall we go?"},
	"Pilot Orville": {"to": FOREST, "plane": LeaguePlane.BLUE, "ask": "Holon? Nobody can land at Holon, the compass goes round and round. I can put you down in the forest next to it. Shall we go?",
		"shut": "This one goes to Holon. You need an invitation, and I need a compass that works."},
	"Pilot Bessie": {"to": AIRFIELD, "ask": "Back to the EX League? I've left the engine running. I couldn't work out how to stop it. Shall we go?"},
}
## The ferryman stands on both jetties.
const FERRYMAN := "Ferryman Wystan"
const FERRY := {
	LAKE: {"to": ISLAND, "ask": "The crystal island? An hour, if nobody makes me laugh. Shall we go?"},
	ISLAND: {"to": LAKE, "ask": "Back to the lake? I've rowed it four thousand times and I've never once fallen in. Twice. Shall we go?"},
}
const FERRY_SHUT := "I'd take you across, but the Warden has the oars. She says I can have them back when somebody beats her. I've tried."
const FERRY_HOURS := 1.0
const FERRY_LATE := "Not at night. The lake's lovely at night, but it doesn't tell you where it stops. Come back in the morning."
const PLANE_FULL := "This one goes to the EX League. It's got six seats and they're all taken until the spring. One of them's taken by a cello."
const PLANE_LATE := "It's too dark to take off now. The runway's only lit by a man called Keith, and he's gone home. Come back in the morning."
const PLANE_FOLLOWER := "Pokémon have to be in a Poké Ball for take-off. The last one pressed something. You'll have to take %s home first."

const HALL_SHUT := "The Elite Hall's locked. There are four empty hooks on the door, for four badges."
const HALL_NIGHT := "It's dark in there, and somebody's snoring. I'll come back in the morning."
const CHAMBER_SHUT := "It won't open. There's a little sign. \"FINISH YOUR CARDS FIRST.\""
const ROOM_SHUT := "I should ask at the desk first."


static func here() -> bool:
	return Travel.region() in [Travel.EX, Travel.HOLON]


static func format() -> String:
	return FORMAT_HOLON if Travel.region() == Travel.HOLON else FORMAT_EX


static func breaks(which: String, card_id: String) -> bool:
	var set_id := card_id.get_slice("-", 0)
	if which == FORMAT_HOLON:
		return set_id not in HOLON_SETS
	return not (set_id in OTHER_EX_SETS or GameDataManager.set_era(set_id) == "ex")


# ============================================================
# WHO HAS BEEN BEATEN
# ============================================================

static func has_beaten(who: String) -> bool:
	return int(GameState.progress.get(GameState.OPPONENT_RECORD_KEY, {}).get(who, {}).get("w", 0)) > 0


static func beaten_of(side: Dictionary) -> int:
	return side.get("who", []).filter(has_beaten).size()


## GameState.record_opponent_result: raises whatever this win completes.
static func note_result(who: String, won: bool) -> void:
	if not won or not here():
		return
	for area: String in AREAS:
		for kind: String in ["mini", "boss"]:
			var side: Dictionary = AREAS[area].get(kind, {})
			if who in side.get("who", []) and beaten_of(side) >= int(side["need"]):
				var flag: String = (MINI_FLAG if kind == "mini" else BOSS_FLAG) % area
				if not GameState.has_flag(flag):
					GameState.set_flag(flag)
					if kind == "mini":
						GameState.set_flag(FIRST_MINI_FLAG)
					_tell((MINI_NOTICE if kind == "mini" else BOSS_NOTICE).get(area, ""))
	_all_of(MINI_FLAG, MINIS_FLAG, MINIS_NOTICE)
	_all_of(BOSS_FLAG, BOSSES_FLAG, BOSSES_NOTICE)
	for map_area: String in LEAGUE_AREAS + HOLON_AREAS + ["hub"]:
		if who in _players(map_area):
			_tell_of_newcomers(map_area)
	if ELITE.all(has_beaten):
		GameState.set_flag(ELITE_FLAG)
	if FINALISTS.all(has_beaten):
		GameState.set_flag(CHAMPION_FLAG)
	if GameState.has_flag(BOSS_FLAG % "cave"):
		GameState.set_flag(HOLON_DONE_FLAG)
	GameState.invalidate_set_unlocks()


static func _all_of(each: String, all: String, words: String) -> void:
	if not GameState.has_flag(all) and LEAGUE_AREAS.all(func(area: String) -> bool: return GameState.has_flag(each % area)):
		GameState.set_flag(all)
		_tell(words)


const NOTICES := "ex_notices"
## area -> how many players the player has been told about.
const PLAYERS_SEEN := "ex_players_out"
const NEW_PLAYERS := "Word gets round! %d new players have turned up."
const NEW_PLAYER := "Word gets round! A new player has turned up."

static var _players_of := {}

static func _tell(words: String) -> void:
	if words != "":
		var waiting: Array = GameState.progress.get(NOTICES, [])
		waiting.append(words)
		GameState.progress[NOTICES] = waiting


## What the last win opened, once the player is back on the map and nothing else is on screen.
static func show_notices(map: BaseMapScene) -> void:
	while is_instance_valid(map) and not (GameState.progress.get(NOTICES, []) as Array).is_empty():
		await map.get_tree().create_timer(0.4).timeout
		if not is_instance_valid(map) or MapManager.cutscene_active or MapManager.message_panel.visible or not map._player.can_move:
			continue
		var words: String = GameState.progress[NOTICES].pop_front()
		GameState.save_progress()
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
		MapManager.show_big_notice(words, func() -> void: MapManager.end_cutscene_message())


# ============================================================
# WHAT'S ON THE SHELVES
# ============================================================

static func packs_in_stock() -> Array:
	if Travel.region() == Travel.HOLON:
		return _holon_packs()
	var stock := STARTING_SETS.duplicate()
	for area: String in LEAGUE_AREAS:
		if GameState.has_flag(MINI_FLAG % area):
			stock.append_array(AREAS[area]["sets"])
	stock.sort_custom(func(a: String, b: String) -> bool: return a.trim_prefix("ex").to_int() < b.trim_prefix("ex").to_int())
	if GameState.has_flag(MINIS_FLAG):
		stock.append(LAST_SET)
	return stock


static func _holon_packs() -> Array:
	var open := HOLON_WAY.filter(func(step: Dictionary) -> bool: return GameState.has_flag(step["flag"]))
	return ["ex12"] + open.map(func(step: Dictionary) -> String: return step["opens"])


# ============================================================
# DOORS
# ============================================================

## Why a door here won't open just now ("" = it does).
static func blocked_text(from_map: String, to_map: String) -> String:
	if not here():
		return ""
	var chamber := CHAMBERS.find(to_map)
	if chamber > 0 and CHAMBERS.find(from_map) < chamber:
		return "" if ELITE.slice(0, chamber).all(has_beaten) else CHAMBER_SHUT
	for step in HOLON_WAY.size():
		if HOLON_WAY[step]["to"] == to_map and from_map == HOLON_MAPS[step]:
			return "" if GameState.has_flag(HOLON_WAY[step]["flag"]) else HOLON_WAY[step]["shut"]
	match to_map:
		ELITE_HALL:
			if from_map in CHAMBERS:
				return ""
			if not GameState.has_flag(BOSSES_FLAG):
				return HALL_SHUT
			return HALL_NIGHT if GameState.is_night_time() else ""
		HOTEL_ROOM:
			return "" if ExDays.seen("hotel") else ROOM_SHUT
	return ""


## Nobody battles until the player has a deck.
static func area_of(map_name: String) -> String:
	return AREA_OF_MAP.get(map_name, "")


## Everybody who plays in an area.
static func _players(area: String) -> Dictionary:
	if not _players_of.has(area):
		var players := {}
		for map_name: String in AREA_OF_MAP:
			if AREA_OF_MAP[map_name] == area and FileAccess.file_exists(PEOPLE % map_name):
				var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PEOPLE % map_name))
				players.merge(people["opponents"])
		_players_of[area] = players
	return _players_of[area]


## Different people beaten in an area.
static func area_wins(area: String) -> int:
	return _players(area).keys().filter(has_beaten).size()


static func all_wins() -> int:
	var wins := 0
	for area: String in ["hub"] + LEAGUE_AREAS + HOLON_AREAS:
		wins += area_wins(area)
	return wins


## How many players of an area have come out so far.
static func players_out(area: String) -> int:
	return _players(area).values().filter(func(who: Dictionary) -> bool:
		return MapManager.evaluate_condition(CharacterSchedule.to_condition(who.get("requires")))).size()


## After a win: says so if it has brought new players out.
static func _tell_of_newcomers(area: String) -> void:
	var known: Dictionary = GameState.progress.get(PLAYERS_SEEN, {})
	var before: int = known.get(area, _players(area).values().filter(func(who: Dictionary) -> bool: return not who.has("requires")).size())
	var fresh := players_out(area) - before
	if fresh > 0:
		_tell(NEW_PLAYERS % fresh if fresh > 1 else NEW_PLAYER)
	known[area] = before + maxi(fresh, 0)
	GameState.progress[PLAYERS_SEEN] = known


static func no_opponents() -> bool:
	return Travel.region() == Travel.EX and not ExDays.seen("arrive")


# ============================================================
# WHO TO TALK TO
# ============================================================

static func steps(npc: Node, seen: bool) -> Array:
	if npc.npc_type == PILOT:
		return _pilot_steps(npc)
	return [{"text": scott_says(seen)}]


static func _ferry_steps() -> Array:
	var from: String = MapManager.get_map_data()
	var shut := blocked_text(from, FERRY[from]["to"])
	if shut != "":
		return [{"text": FERRY_SHUT}]
	if Travel.too_late():
		return [{"text": FERRY_LATE}]
	if GameState.get_follower() != "":
		return [{"text": Travel.BOAT_FOLLOWER_TEXT % PokemonHome.name_of(GameState.get_follower())}]
	return [{"text": FERRY[from]["ask"], "ask": true}]


static func _pilot_steps(npc: Node) -> Array:
	if npc.npc_name == FERRYMAN:
		return _ferry_steps()
	var flight: Dictionary = FLIGHTS[npc.npc_name]
	if flight["to"] == FOREST and (not GameState.has_flag(HOLON_FLAG) or not Travel.is_built(FOREST)):
		return [{"text": flight["shut"]}]
	if not SecondPlayer.is_active():
		return [{"text": PLANE_FULL}]
	if Travel.too_late():
		return [{"text": PLANE_LATE}]
	if GameState.get_follower() != "":
		return [{"text": PLANE_FOLLOWER % PokemonHome.name_of(GameState.get_follower())}]
	return [{"text": flight["ask"], "ask": true}]


static func _row() -> void:
	var leaves := GameState.clock_hours()
	Travel.pass_hours(FERRY_HOURS, Travel.HOLON)
	Travel.leave_for(FERRY[MapManager.get_map_data()]["to"], Travel.BOAT_MARKER, TravelCrossing.BOAT, leaves, FERRY_HOURS, true)


static func fly(pilot: String) -> void:
	if pilot == FERRYMAN:
		_row()
		return
	var go := fly_to.bind(FLIGHTS[pilot]["to"])
	if MapManager.get_map_data() == AIRFIELD:
		PlaneLeavesCutscene.start(MapManager._player.get_parent(), FLIGHTS[pilot].get("plane", LeaguePlane.RED), go)
	else:
		go.call()


static func fly_to(to_map: String, quick: bool = true) -> void:
	var leaves := GameState.clock_hours()
	Travel.pass_hours(PLANE_HOURS, {AIRFIELD: Travel.EX, FOREST: Travel.HOLON}.get(to_map, Travel.SILVER))
	Travel.leave_for(to_map, PLANE_MARKER, TravelCrossing.PLANE, leaves, PLANE_HOURS, quick)


## What Scott makes of how far the player has got.
static func scott_says(seen: bool) -> String:
	if GameState.has_flag(CHAMPION_FLAG):
		return "Champion! I had a speech ready, and then I cried on it. Go anywhere, play anybody. It's your League now, mostly."
	if GameState.has_flag(ELITE_FLAG):
		return "You beat the Elite Four! There's just the final left. No, I'm not telling you who's in it. I've nearly told you twice."
	if GameState.has_flag(BOSSES_FLAG):
		return "Four badges! Straight up the steps, that's the Elite Hall. Sidney first, then Phoebe, then Glacia, then Drake. Wear something warm for Glacia."
	if GameState.has_flag(MINIS_FLAG):
		var bosses := LEAGUE_AREAS.filter(func(area: String) -> bool: return GameState.has_flag(BOSS_FLAG % area)).size()
		return "The four areas have got their proper players out now, and there's a final boss in every one. You've got %d of the four badges. Bring your best deck, and maybe your second best." % bosses
	var minis := LEAGUE_AREAS.filter(func(area: String) -> bool: return GameState.has_flag(MINI_FLAG % area)).size()
	if minis > 0:
		return "That's %d of the four areas! Win in the other %d and everybody stops going easy on you. They've promised me." % [minis, 4 - minis]
	return "Desert to the west, camp to the east, space up at the top, and the old city down past the camp. They're all joined up, so you can go round and round. Every one has somebody in charge. Start wherever you like! I'd bring a hat for the desert." if seen \
		else "I'm Scott! I arranged all of this. The arenas, the gates, the fountain, the queue. Everything except enough chairs."


# ============================================================
# WHO IS ON THE MAP
# ============================================================

const FIRST_PLAYER := "The First Player"
const IN_THE_FINAL := " In The Final"

## The player who came before stands in the final with their own name and face.
static func dress_first_player(who: Dictionary) -> void:
	if who.get("name", "") == FIRST_PLAYER:
		var first := SecondPlayer.other()
		who["friendly_name"] = str(first.get("name", "Champion"))
		who["sprite"] = str(first.get("sprite", who.get("sprite", "")))


static func recast(cast: Dictionary) -> Dictionary:
	for section in ["opponents", "npcs"]:
		for who: Dictionary in cast.get(section, []):
			dress_first_player(who)
	return cast

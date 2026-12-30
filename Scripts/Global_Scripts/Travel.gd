class_name Travel
extends RefCounted
## TRAVEL -- the trains from Port Silver to Celeste Harbour and to Goldridge, and the Sea Gallop from Celeste
## Harbour to Southern Island and from Port Silver to Goldridge (the planes are ExLeague.FLIGHTS). All need the Travel Pass and stop at LAST_DEPARTURE.
##
## REGIONS. Each region keeps its own day and clock; progress["date"] / ["time"] / ["time_points"]
## are always the ones of the region the player is in, and the other regions' days wait in
## REGION_CLOCKS until they come back. Southern Island shares the harbour's.
## progress[HOURS_AHEAD] keeps PokemonAffection.now_hours() running on across the change.
##
## The two station maps need nothing but a door to each other: BaseMapScene hands doors in TRAINS
## over to takes_over(). ARRIVAL markers (Marker2D at the scene root) say where the player lands.

const HARBOUR := "harbour"
const SILVER := "silver"
const GOLD := "gold"
const EX := "ex"
const HOLON := "holon"
const REGION_KEY := "region"
const REGION_CLOCKS := "region_clocks"
## region -> the deck in use when the player last left it.
const REGION_DECKS := "region_decks"
const HOURS_AHEAD := "region_hours_ahead"

const PASS_ITEM := "Travel_Pass"
const TRAIN_HOURS := 0.5
const ISLAND_BOAT_HOURS := 1.0
const GOLD_BOAT_HOURS := 4.0
const LAST_DEPARTURE := 20.0
## region -> the day and hour the first train always gets in (Port Silver: the night before its day 1).
const FIRST_ARRIVAL := {SILVER: [0, 20.0], GOLD: [1, 11.0], EX: [1, 10.0], HOLON: [1, 11.0]}

const MAPS := "res://Scenes/Map_Scenes/%s.tscn"
const HARBOUR_STATION := "TrainStation"
const SILVER_STATION := "Port_Silver_Station"
const TRAIN_INTERIOR := "Train_Interior"
const SPARE_PLATFORM := "Town_3"
const GOLD_STATION := "Goldridge_Harbour"
const SILVER_DOCKS := "Port_Silver"
## station -> the station its train goes to, and the region that is in.
const TRAINS := {HARBOUR_STATION: SILVER_STATION, SILVER_STATION: HARBOUR_STATION, GOLD_STATION: SILVER_STATION}
const REGION_OF_STATION := {HARBOUR_STATION: HARBOUR, SILVER_STATION: SILVER, GOLD_STATION: GOLD}
const PLACE_NAMES := {HARBOUR_STATION: "Celeste Harbour", SILVER_STATION: "Port Silver", GOLD_STATION: "Goldridge"}
## map -> where its Sea Gallop goes.
const BOATS := {"Celeste_Harbour": "Southern_Island", "Southern_Island": "Celeste_Harbour",
		SILVER_DOCKS: GOLD_STATION, GOLD_STATION: SILVER_DOCKS}
## Which way the picture of a boat trip runs: a trip to a lower number is a trip home.
const DISTANCE := {HARBOUR_STATION: 0, "Celeste_Harbour": 0, SILVER_STATION: 1, SILVER_DOCKS: 1, "Southern_Island": 1, GOLD_STATION: 2,
		ExLeague.AIRFIELD: 3, ExLeague.FOREST: 4}
const TRAIN_MARKER := "Train_Arrival"
const PLATFORM_2_MARKER := "Train_Arrival_2"
const BOAT_MARKER := "Boat_Arrival"

const NO_TICKET_TEXT := "These gates need a ticket, and train tickets cost a fortune."
const STOLEN_PASS_TEXT := "I can't get through without my travel pass, and I don't have the money for a ticket."
const LAST_TRAIN_TEXT := "The last train has already left. The board says the next one is in the morning."
const NOT_RUNNING_TEXT := "The board says there are no trains running from this platform today."
const SPARE_PLATFORM_TEXT := "There's a chain across the stairs. This platform isn't being used."
const PLATFORM_2_TEXT := "This is the platform for Goldenrod. Trains to Celeste Harbour go from Platform 1."
const FOLLOWER_TEXT := "The sign says no Pokémon on the train unless they're in a Poké Ball. I'll have to take %s home first."
const BOAT_FOLLOWER_TEXT := "No Pokémon on deck unless they're in a Poké Ball. The last one bit the anchor. You'll have to take %s home first."
const TRAIN_ASK := "Take the train to %s? The journey takes about 30 minutes."

const CAPTAIN_ASK := {
	"Celeste_Harbour": "Ahoy! The Sea Gallop's ready to sail to Southern Island. It takes about an hour, and your travel pass covers it. Shall we go?",
	"Southern_Island": "Had enough sun? I can have you back in Celeste Harbour in about an hour. Shall we go?",
	SILVER_DOCKS: "Aye aye! We're off to Goldridge. It's four hours up the coast, your pass covers it, and it only bounces a wee bit. Are you coming?",
	GOLD_STATION: "Back to Port Silver? It's four hours, and it's downhill all the way. That's a joke. It's the sea. Are you coming?",
}
const FERGAL_NO_PASS := "This is the Sea Gallop, and that's the sea. I can let you look at them both, but you'll need a travel pass to get on."
const FERGAL_NOT_YET := "The Sea Gallop goes to Goldridge, up the coast. It's invitation only just now. There's something big on, and nobody will tell me what."
const FERGAL_TOO_LATE := "It's too late now. We don't sail after 8pm, there's rocks out there and they don't have lights on. Come back in the morning."
const CAPTAIN_NO_PASS := "Ahoy! This is the Bakushin Sea Gallop, the fastest boat to Southern Island. You'll need a ticket or a travel pass to come aboard, I'm afraid."
const CAPTAIN_TOO_LATE := "Sorry, it's too dark to sail now. The Sea Gallop doesn't run after 8pm. Come back in the morning!"
const CAPTAIN_NOT_RUNNING := "Ahoy! We're not sailing today, the sea's far too rough around Southern Island. Come back another day!"


# ============================================================
# REGIONS
# ============================================================

static func region() -> String:
	return str(GameState.progress.get(REGION_KEY, HARBOUR))


static func in_harbour() -> bool:
	return region() == HARBOUR


static func in_silver() -> bool:
	return region() == SILVER


## Every region has its own rules about cards, so each keeps its own deck in use.
static func _swap_decks(from: String, to: String) -> void:
	var decks: Dictionary = GameState.progress.get(REGION_DECKS, {})
	decks[from] = str(GameState.current_data().get("deck", ""))
	GameState.progress[REGION_DECKS] = decks
	if FileAccess.file_exists(GameState.PLAYER_DECKS_FOLDER + str(decks.get(to, "")) + ".json"):
		GameState.update_current_data({"deck": decks[to]})


## The night of the first arrival: no clock and no day until the player has slept.
static func clock_hidden() -> bool:
	return region() == SILVER and GameState.get_date() < 1


## Moves the clock on by `hours`, into `to`'s own day when that is another region.
static func pass_hours(hours: float, to: String) -> void:
	PokemonAffection.credit_hours()
	PokemonCare.credit_hunger()
	var left := GameState.clock_hours()
	var running := PokemonAffection.now_hours()
	var arrive := left + hours
	var date := GameState.get_date()
	if to != region():
		var clocks: Dictionary = GameState.progress.get(REGION_CLOCKS, {})
		clocks[region()] = {"date": date, "hour": left}
		if clocks.has(to):
			date = int(clocks[to]["date"])
			if arrive <= float(clocks[to]["hour"]):
				date += 1
		else:
			date = FIRST_ARRIVAL[to][0]
			arrive = FIRST_ARRIVAL[to][1]
		GameState.progress[REGION_CLOCKS] = clocks
		_swap_decks(region(), to)
		GameState.progress[REGION_KEY] = to
	GameState.set_clock(date, arrive)
	GameState.last_seen_time = GameState.get_time()
	var ahead: float = GameState.progress.get(HOURS_AHEAD, 0.0)
	GameState.progress[HOURS_AHEAD] = ahead + running + hours - PokemonAffection.now_hours()
	GameState.save_progress()


# ============================================================
# WHAT RUNS
# ============================================================

static func has_pass() -> bool:
	return GameState.has_item(PASS_ITEM)


static func too_late() -> bool:
	return GameState.clock_hours() >= LAST_DEPARTURE


static func is_built(map_name: String) -> bool:
	return ResourceLoader.exists(MAPS % map_name)


# ============================================================
# THE TRAIN
# ============================================================

## BaseMapScene._locked_door_text: why the platform door from `from_map` won't open, "" when it does.
static func locked_text(from_map: String, target_map: String) -> String:
	target_map = _through(from_map, target_map)
	if target_map == SPARE_PLATFORM:
		return SPARE_PLATFORM_TEXT if from_map == HARBOUR_STATION else PLATFORM_2_TEXT
	if not _has_train(from_map, target_map):
		return ""
	if not has_pass():
		return NO_TICKET_TEXT if in_harbour() else STOLEN_PASS_TEXT
	if not is_built(target_map) or not SilverStory.ready_to_leave():
		return NOT_RUNNING_TEXT
	if too_late():
		return LAST_TRAIN_TEXT
	if Chapter.two_started() and GameState.get_follower() != "":
		return FOLLOWER_TEXT % PokemonHome.name_of(GameState.get_follower())
	return ""


## Platform 2 in Port Silver goes to Goldridge, once Alexander has sent the tickets.
static func _through(from_map: String, target_map: String) -> String:
	return GOLD_STATION if target_map == SPARE_PLATFORM and from_map == SILVER_STATION and Goldridge.is_open() else target_map


static func _has_train(from_map: String, target_map: String) -> bool:
	return str(TRAINS.get(from_map, "")) == target_map or (from_map == SILVER_STATION and target_map == GOLD_STATION)


## A platform door that opened: asks, then rides. True when the door was a train's.
static func takes_over(map: BaseMapScene, target_map: String) -> bool:
	var from_map := map.get_map_data_name()
	target_map = _through(from_map, target_map)
	if not _has_train(from_map, target_map):
		return false
	if not Chapter.two_started():
		TrainDepartureCutscene.start(map)
		return true
	map.step_back_from_door()
	MapManager.show_cutscene_choice(TRAIN_ASK % PLACE_NAMES[target_map], {},
			func() -> void:
				MapManager.end_cutscene_message()
				ride_train(target_map),
			func() -> void: MapManager.end_cutscene_message())
	return true


static func ride_train(target_map: String) -> void:
	var leaves := GameState.clock_hours()
	pass_hours(TRAIN_HOURS, REGION_OF_STATION[target_map])
	leave_for(target_map, TRAIN_MARKER, TravelCrossing.TRAIN, leaves, TRAIN_HOURS)


# ============================================================
# THE SEA GALLOP
# ============================================================

## What the captain says here and now: {"text", "ask"}.
static func captain_step(map_name: String) -> Dictionary:
	if map_name in [SILVER_DOCKS, GOLD_STATION]:
		return _fergal_step(map_name)
	if not has_pass():
		return {"text": CAPTAIN_NO_PASS}
	if not is_built(BOATS.get(map_name, "")):
		return {"text": CAPTAIN_NOT_RUNNING}
	if too_late():
		return {"text": CAPTAIN_TOO_LATE}
	return {"text": CAPTAIN_ASK[map_name], "ask": true}


## The boat between Port Silver and Goldridge keeps the train's rules.
static func _fergal_step(map_name: String) -> Dictionary:
	if not has_pass():
		return {"text": FERGAL_NO_PASS}
	if not Goldridge.is_open():
		return {"text": FERGAL_NOT_YET}
	if too_late():
		return {"text": FERGAL_TOO_LATE}
	if GameState.get_follower() != "":
		return {"text": BOAT_FOLLOWER_TEXT % PokemonHome.name_of(GameState.get_follower())}
	return {"text": CAPTAIN_ASK[map_name], "ask": true}


static func ride_boat(from_map: String) -> void:
	var leaves := GameState.clock_hours()
	var to_map: String = BOATS[from_map]
	var to_region: String = {SILVER_DOCKS: SILVER, GOLD_STATION: GOLD}.get(to_map, region())
	var hours := ISLAND_BOAT_HOURS if to_region == region() else GOLD_BOAT_HOURS
	pass_hours(hours, to_region)
	leave_for(to_map, BOAT_MARKER, TravelCrossing.BOAT, leaves, hours)


## `leaves` and `hours`: what the light outside shows on the way.
static func leave_for(map_name: String, marker: String, kind: String, leaves: float, hours: float, quick: bool = false) -> void:
	GameState.entering_from = ""
	GameState.arrive_at_marker = marker
	TravelCrossing.play(kind, MAPS % map_name, leaves, leaves + hours, quick)

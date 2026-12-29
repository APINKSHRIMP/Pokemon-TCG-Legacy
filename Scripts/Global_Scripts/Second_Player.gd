class_name SecondPlayer
extends RefCounted
## THE TWO PLAYERS OF ONE SAVE. The second one arrives with the passport at the start of chapter 3 and has a whole
## save of their own (progress, name, cards, decks, Field Guide) in GameState.SECOND_PLAYER inside the slot folder.
## Whoever is active is the one every GameState path points at.
##
## After the EX final the first player gives the second everything (hand_over), and from then on the phone's Swap app
## goes back and forth between the two.
##
## The second player meets the old towns as a stranger: _open_the_world() leaves the stories there told, and recast()
## gives people the lines in Second_Player_Lines.json. All the cards and all the matches are theirs, but they never
## fish or catch a Pokemon (can_catch) and the timed events aren't for them. The first one, once everything is handed
## over (is_retired), fishes, catches, eats, dresses and buys dolls, but has no cards: nobody challenges them, no card
## counter serves them and no shop shows them a sleeve or a coin (sells).

## In both saves once the first player has given everything away.
const HANDED_OVER := "handed_over"
## Puts the Swap app on the phone: from the end of chapter 2.5, where it starts chapter 3.
const SWAP_FLAG := "swap_app"

## What moves across besides the cards: lists in progress.
const COLLECTIONS := ["coins", "sleeves", "energy_styles", "packs_unlocked"]

const LINES_PATH := "res://NPC_and_Opponent_Data/Second_Player_Lines.json"
const FRIENDS := ["Olly", "Ellie", "Alexander", "Mum", "Dad"]
## Counters with nothing for somebody without a card.
const CARD_COUNTERS := ["shop", "card_buyer", "weighted_pack_seller", "theme_deck_battler", "theme_deck_seller",
		"registrar", "gym_registrar", "neo_registrar", "neo_desk", "kahuna_kiosk", "gold_registrar", "games_champion", "coin_flipper", "juice_vendor"]
const SLEEVE_SHOPS := ["gym_plaza_sleeves", "forest_sleeves", "card_mart_sleeves", "league_shop", "coin_mart"]
const CARD_GOODS := ["sleeve", "coin", "theme_deck"]
## Region -> the day it is there when the second player first turns up: after everything the first one saw.
const FIRST_DAYS := {Travel.HARBOUR: 40, Travel.SILVER: 30, Travel.GOLD: 20, Travel.EX: 1}
const FIRST_HOUR := 9.0

static var _lines: Dictionary = {}


static func exists() -> bool:
	return FileAccess.file_exists(GameState.person_folder(GameState.current_slot, true) + "Player_Game_Progress.json")


static func is_active() -> bool:
	return GameState.second_player


## The passport is stamped: a fresh save for the second player, who is the active one from here on.
static func begin(fields: Dictionary) -> void:
	GameState.save_progress()
	GameState._delete_folder_recursive(GameState.person_folder(GameState.current_slot, true))
	GameState.switch_person(true)
	GameState.update_current_data(fields)
	GameState.progress["trainer_since"] = GameState.today_string()
	GameState.progress["familiarity"] = GameState.FAMILIARITY_EXPERT
	GameState.add_costumes_to_collection(starting_looks())
	_open_the_world()
	GameState.mark_first_launch_complete()


## The stories of chapters 1 to 2.5 are over, the trains run and the clocks stand after all of it.
static func _open_the_world() -> void:
	Chapter.begin_two()
	GameState.progress[OllyIntroCutscene.STAGE_KEY] = OllyIntroCutscene.STAGE_DONE
	GameState.progress[SilverStory.KEY] = SilverStory.STAGES[-1]
	var done := [GameState.INTRO_DONE_FLAG, GymChampionCutscene.TRAVEL_FLAG, Goldridge.INVITED_FLAG, League.NEO_FLAG,
			FishShopStaffCutscene.DONE_FLAG, RegistrationReminders.TRIO_DONE_FLAG, ForestTrioCutscene.FOREST_TRIO_DONE_FLAG,
			CardMartDuoCutscene.GONE_FLAG, GameState.MEWTWO_VANISHED_FLAG, IslandStory.MET_ELLIE_FLAG]
	done += SilverDays.SCENES.keys().map(func(id: String) -> String: return SilverDays.SEEN % id)
	done += GoldDays.SCENES.keys().map(func(id: String) -> String: return GoldDays.SEEN % id)
	for flag: String in done:
		GameState.set_flag(flag)
	GameState.add_item_to_collection(Travel.PASS_ITEM)
	GameState.add_item_to_collection(MapManager.TRACKER_ITEM)
	var clocks := {}
	for region: String in FIRST_DAYS:
		clocks[region] = {"date": FIRST_DAYS[region], "hour": FIRST_HOUR}
	clocks.erase(Travel.EX)
	GameState.progress[Travel.REGION_KEY] = Travel.EX
	GameState.progress[Travel.REGION_CLOCKS] = clocks
	GameState.set_clock(FIRST_DAYS[Travel.EX], FIRST_HOUR)


## The first player, with nothing left to play with.
static func is_retired() -> bool:
	return not is_active() and GameState.has_flag(HANDED_OVER)


## Rods and nets are for the first player.
static func can_catch() -> bool:
	return not is_active()


## What the second player thinks at the water ("no_fishing") or when they reach for a net ("no_net").
static func no_catching(key: String) -> String:
	return str(_text(key)).replace("[OTHER]", str(other().get("name", "")))


## May a shop show whoever is playing its pages of this kind?
static func sells(kind: String) -> bool:
	return not (is_retired() and kind in CARD_GOODS)


# ============================================================
# WHAT PEOPLE MAKE OF THEM
# ============================================================

static func _text(key: String) -> Variant:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	return _lines[key]


## A map's people, reworked for whoever is playing.
static func recast(cast: Dictionary) -> Dictionary:
	if is_retired():
		for who: Dictionary in cast.get("opponents", []):
			var idle := CharacterSchedule.merge_constants(who, "opponents", str(who["name"]))
			idle.erase("lead_in")
			cast["npcs"].append(idle)
		cast["opponents"] = []
	if not is_active():
		return cast
	if ExLeague.here():
		return ExLeague.recast(cast)
	cast["opponents"] = cast.get("opponents", []).filter(func(who: Dictionary) -> bool:
		return not str(who["name"]).get_slice(" ", 0) in FRIENDS)
	for who: Dictionary in cast.get("npcs", []):
		var said := _said_by(str(who["name"]))
		if said.is_empty():
			continue
		for key in ["lead_in", "reactions", "trade", "gift_type", "gift_value"]:
			who.erase(key)
		who["meet_text"] = said["meet"]
		who["repeat_text"] = said["repeat"]
	return cast


static func _said_by(who: String) -> Dictionary:
	var people: Dictionary = _text("people")
	var said: Dictionary = people.get(who, {})
	if said.is_empty() and who.get_slice(" ", 0) in FRIENDS:
		said = people[who.get_slice(" ", 0)]
	if said.has("before"):
		said = said["after" if GameState.has_flag(HANDED_OVER) else "before"]
	if said.is_empty():
		return {}
	var first := str(other().get("name", ""))
	return {"meet": str(said["meet"]).replace("[OTHER]", first), "repeat": str(said["repeat"]).replace("[OTHER]", first)}


## What somebody says instead of whatever their job is, [] when they do their job.
static func steps(npc: Node, seen: bool) -> Array:
	if is_retired():
		var turned_away: bool = (npc.npc_type in CARD_COUNTERS and not FishShopDialogue.is_keeper(npc.npc_name)) \
				or str(npc.get("shop_id")) in SLEEVE_SHOPS
		return [{"text": (_text("retired") as Array)[absi(hash(npc.npc_name)) % 3]}] if turned_away else []
	if not is_active():
		return []
	if FishShopDialogue.is_keeper(npc.npc_name):
		var first := str(other().get("name", ""))
		return (_text("fish_again" if seen else "fish") as Array).map(func(line: String) -> Dictionary:
			return {"text": line.replace("[OTHER]", first)})
	if npc.npc_type == "fishing_captain" and Travel.in_harbour():
		return [{"text": _text("captain")}]
	if npc.npc_type == "gym_registrar":
		return [{"text": str(_text("gym_desk")).replace("[OTHER]", str(other().get("name", "")))}]
	if npc.npc_type in ["neo_registrar", "neo_desk"]:
		return [{"text": npc.repeat_text if seen else npc.meet_text}]
	return []


## Why an opponent won't play them just now, "" when they will.
static func refusal() -> String:
	var unknown := is_active() and Travel.in_harbour() and not GameState.league_active()
	return str(_text("not_registered")) if unknown else ""


## The looks a new player can choose from, which are theirs to keep.
static func starting_looks() -> Array:
	return Array(GameState.list_asset_files(GameState.COSTUME_ASSET_FOLDER).keys()).filter(func(file: String) -> bool:
		return file.begins_with("1") and file.ends_with(".webp"))


## The other player's name, look and place, read off their files without loading them.
static func other() -> Dictionary:
	return GameState.person_summary(GameState.current_slot, not GameState.second_player)


static func swap() -> void:
	GameState.save_progress()
	GameState.switch_person(not GameState.second_player)
	if GameState.has_saved_player_position():
		GameState.save_menu_return_state(GameState.get_saved_scene_path(), GameState.get_saved_player_position(),
			GameState.get_player_direction())
	SceneCache.change_scene(GameState.get_saved_scene_path())


## Every card, deck, coin and sleeve of the first player goes to the second, who must be the active one.
static func hand_over() -> void:
	if GameState.has_flag(HANDED_OVER) or not is_active():
		return
	GameState.save_progress()
	GameState.switch_person(false)
	var given := {}
	for key: String in COLLECTIONS:
		given[key] = GameState.progress.get(key, []).duplicate()
	var store := GameState.save_folder()
	GameState.set_flag(HANDED_OVER)

	GameState.switch_person(true)
	for file in DirAccess.get_files_at(store + "Player_Owned_Cards/"):
		if file.ends_with(".json"):
			Theft.merge_cards(store + "Player_Owned_Cards/" + file, GameState.OWNED_CARDS_FOLDER + file)
	for file in DirAccess.get_files_at(store + "Player_Decks/"):
		if file.ends_with(".json"):
			DirAccess.copy_absolute(store + "Player_Decks/" + file, _free_deck_path(file))
	GameState.set_flag(SWAP_FLAG)
	for key: String in COLLECTIONS:
		var mine: Array = GameState.progress.get(key, [])
		for thing in given[key]:
			if not thing in mine:
				mine.append(thing)
		GameState.progress[key] = mine
	GameState.set_flag(HANDED_OVER)
	GameState.invalidate_set_unlocks()

	GameState.switch_person(false)
	_empty_pockets()
	GameState.switch_person(true)


static func _free_deck_path(file: String) -> String:
	var path := GameState.PLAYER_DECKS_FOLDER + file
	if FileAccess.file_exists(path):
		path = GameState.PLAYER_DECKS_FOLDER + Theft.OLD_DECK_NAME % file.get_basename() + ".json"
	return path


## The first player keeps the coin and the sleeve they are using: the match screens and the trainer card need one.
static func _empty_pockets() -> void:
	var now := GameState.current_data()
	GameState.progress["coins"] = [str(now.get("coin", "")) + ".webp"]
	GameState.progress["sleeves"] = [str(now.get("sleeve", ""))]
	GameState._reset_all_owned_cards()
	for file in DirAccess.get_files_at(GameState.PLAYER_DECKS_FOLDER):
		DirAccess.remove_absolute(GameState.PLAYER_DECKS_FOLDER + file)
	GameState.update_current_data({"deck": ""})
	GameState.invalidate_set_unlocks()
	GameState.save_progress()

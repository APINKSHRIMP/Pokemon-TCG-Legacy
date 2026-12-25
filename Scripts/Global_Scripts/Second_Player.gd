class_name SecondPlayer
extends RefCounted
## THE TWO PLAYERS OF ONE SAVE. The second one arrives with the passport at the start of chapter 3 and has a whole
## save of their own (progress, name, cards, decks, Field Guide) in GameState.SECOND_PLAYER inside the slot folder.
## Whoever is active is the one every GameState path points at.
##
## After the EX final the first player gives the second everything (hand_over), and from then on the phone's Swap app
## goes back and forth between the two.

## In both saves once the first player has given everything away. The Swap app needs it.
const HANDED_OVER := "handed_over"

## What moves across besides the cards: lists in progress.
const COLLECTIONS := ["coins", "sleeves", "energy_styles", "packs_unlocked"]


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
	GameState.mark_first_launch_complete()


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

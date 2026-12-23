class_name Theft
extends RefCounted
## THE THEFT on the first train to Port Silver. Nothing is ever lost: every card, deck, dollar and
## the travel pass move out of the player's reach into STORE (a folder in the save slot) and
## progress[KEY], and give_back() adds them to whatever has been earned since.
## Coins, sleeves, costumes, food and everything else stay with the player.

const KEY := "stolen"
const RETURNED_FLAG := "stolen_returned"
const STORE := "_stolen/"
const CARDS := "Player_Owned_Cards/"
const DECKS := "Player_Decks/"
const OLD_DECK_NAME := "%s (Old)"


static func is_missing() -> bool:
	return GameState.progress.has(KEY)


## A line for shops and people who would otherwise say something about cards the player no longer has.
static func has_happened() -> bool:
	return is_missing() or GameState.has_flag(RETURNED_FLAG)


static func _store() -> String:
	return GameState.slot_folder(GameState.current_slot) + STORE


static func _saved_files(folder: String) -> Array:
	return Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool: return file.ends_with(".json"))


static func steal() -> void:
	if has_happened():
		return
	var store := _store()
	GameState._delete_folder_recursive(store)
	for folder in [[GameState.OWNED_CARDS_FOLDER, store + CARDS], [GameState.PLAYER_DECKS_FOLDER, store + DECKS]]:
		DirAccess.make_dir_recursive_absolute(folder[1])
		GameState._copy_folder_files(folder[0], folder[1])
	GameState.progress[KEY] = {
		"cash": GameState.get_cash(),
		"pass": GameState.has_item(Travel.PASS_ITEM),
		"deck": GameState.current_data().get("deck", ""),
	}
	GameState.progress["cash"] = 0
	GameState.progress.get("items", {}).erase(Travel.PASS_ITEM)
	GameState.save_progress()
	GameState._reset_all_owned_cards()
	for file in DirAccess.get_files_at(GameState.PLAYER_DECKS_FOLDER):
		DirAccess.remove_absolute(GameState.PLAYER_DECKS_FOLDER + file)
	GameState.update_current_data({"deck": ""})
	GameState.invalidate_set_unlocks()


## Returns what came back: {"cash", "cards", "decks"}.
static func give_back() -> Dictionary:
	if not is_missing():
		return {}
	var stolen: Dictionary = GameState.progress[KEY]
	var store := _store()
	var back := {"cash": int(stolen["cash"]), "cards": 0, "decks": 0}
	for file in _saved_files(store + CARDS):
		back["cards"] += _merge_cards(store + CARDS + file, GameState.OWNED_CARDS_FOLDER + file)
	for file in _saved_files(store + DECKS):
		var target: String = file
		if FileAccess.file_exists(GameState.PLAYER_DECKS_FOLDER + file):
			target = OLD_DECK_NAME % file.get_basename() + ".json"
		DirAccess.copy_absolute(store + DECKS + file, GameState.PLAYER_DECKS_FOLDER + target)
		back["decks"] += 1
	GameState.progress.erase(KEY)
	GameState.progress["cash"] = GameState.get_cash() + int(back["cash"])
	if stolen["pass"]:
		GameState.add_item_to_collection(Travel.PASS_ITEM)
	GameState.set_flag(RETURNED_FLAG)
	GameState._delete_folder_recursive(store)
	GameState.invalidate_set_unlocks()
	return back


static func _merge_cards(from: String, into: String) -> int:
	var stolen: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from))
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(into))
	var rows := {}
	for entry in now["owned_cards"]:
		rows[entry["card_id"]] = entry
	var added := 0
	for entry in stolen["owned_cards"]:
		var copies := int(entry.get("owned", 0))
		added += copies
		if rows.has(entry["card_id"]):
			rows[entry["card_id"]]["owned"] = int(rows[entry["card_id"]].get("owned", 0)) + copies
		else:
			now["owned_cards"].append(entry)
	now["set_unlocked"] = bool(now.get("set_unlocked", false)) or bool(stolen.get("set_unlocked", false))
	GameState.write_text_atomic(into, JSON.stringify(now, "\t"))
	return added

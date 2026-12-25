class_name CardScan
extends RefCounted
## The Scan app's facts: how every Pokemon in the e-Card sets is feeling and what it had for breakfast
## (Scan_Breakfasts.json: name -> [feeling, breakfast]), and which ones the player has asked.

const FILE := "res://NPC_and_Opponent_Data/Scan_Breakfasts.json"
const KEY := "scanned_pokemon"
const FLAG := "gold_day_launch"

static var _facts: Dictionary = {}


static func facts() -> Dictionary:
	if _facts.is_empty():
		_facts = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _facts


static func scanned() -> Array:
	return GameState.progress.get(KEY, [])


static func count() -> int:
	return scanned().size()


## name -> one owned card of it, in the sets' own order.
static func owned() -> Dictionary:
	var out := {}
	for set_id: String in Goldridge.SETS:
		var have := {}
		var path: String = GameState.OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json"
		if not FileAccess.file_exists(path):
			continue
		for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)).get("owned_cards", []):
			if int(entry.get("owned", 0)) > 0:
				have[str(entry["card_id"])] = true
		for card: Dictionary in GameDataManager.set_cards(set_id):
			var who := str(card.get("name", ""))
			if not out.has(who) and facts().has(who) and have.has(str(card["id"])):
				out[who] = str(card["id"])
	return out


static func note(who: String) -> void:
	if who in scanned():
		return
	GameState.progress[KEY] = scanned() + [who]
	GameState.medals_dirty = true
	GameState.save_progress()

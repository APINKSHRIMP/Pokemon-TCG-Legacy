extends Node

## The card database: every set's card JSON parsed once and shared, plus the set list.
## To add a set: drop <set_id>.json into Card_Set_Data/ and add it to Set_List.json (release order, with
## its era: the card search's set-filter line).

const CARD_SET_DIR := "res://Card_Set_Data/"
const SET_LIST_PATH := "res://Card_Set_Data/Set_List.json"

## The two sides of the current match / best-of-three series.
var opponent_data: Dictionary
var player_data: Dictionary

var _sets: Array = []                  # [{set_id, set_name, era}] in release order
var _set_names: Dictionary = {}        # set_id -> set_name
var _set_eras: Dictionary = {}         # set_id -> era
var _set_cards: Dictionary = {}        # set_id -> Array of card dicts (shared, never edit)
var _cards: Dictionary = {}            # lowercased card id -> card dict
var _all_loaded := false


func _ready() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SET_LIST_PATH))
	if not (parsed is Dictionary) or not (parsed.get("set_list") is Array):
		push_error("GameDataManager: cannot read " + SET_LIST_PATH)
		return
	for entry in parsed["set_list"]:
		var id := String(entry.get("set_id", ""))
		if id == "":
			continue
		_sets.append({"set_id": id, "set_name": String(entry.get("set_name", "")), "era": String(entry.get("era", ""))})
		_set_names[id] = String(entry.get("set_name", ""))
		_set_eras[id] = String(entry.get("era", ""))


## Every set as {set_id, set_name, era}, in release order (a fresh copy, safe to edit).
func set_list() -> Array:
	return _sets.duplicate(true)


## Every set id, in release order.
func set_ids() -> Array:
	var out: Array = []
	for entry in _sets:
		out.append(entry["set_id"])
	return out


## The printed set name ("Jungle"), or the id itself for an unknown set.
func set_display_name(set_id: String) -> String:
	return _set_names.get(set_id, set_id)


## The set's era ("base", "neo", "ecard", "ex", "pop"), "" if unknown.
func set_era(set_id: String) -> String:
	return _set_eras.get(set_id, "")


## Every era, in the order it first appears in the set list.
func eras() -> Array:
	var out: Array = []
	for entry in _sets:
		if entry["era"] != "" and not entry["era"] in out:
			out.append(entry["era"])
	return out


func has_set(set_id: String) -> bool:
	return _set_names.has(set_id)


## All cards of one set, in file order. Shared data: read it, never edit it.
func set_cards(set_id: String) -> Array:
	if not _set_cards.has(set_id):
		var cards: Array = []
		var path := CARD_SET_DIR + set_id + ".json"
		if FileAccess.file_exists(path):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Array:
				cards = parsed
			else:
				push_error("GameDataManager: unexpected format in " + path)
		_set_cards[set_id] = cards
		for c in cards:
			if c is Dictionary:
				_cards[String(c.get("id", "")).to_lower()] = c
	return _set_cards[set_id]


## One card's data by id ("base1-4", any case), or {} if there is no such card. Shared: never edit.
func card(card_id: String) -> Dictionary:
	var id := card_id.strip_edges().to_lower()
	if not _cards.has(id):
		var dash := id.find("-")
		if dash <= 0:
			return {}
		set_cards(id.substr(0, dash))
	return _cards.get(id, {})


## Every card of every set in the set list, in release order.
func all_cards() -> Array:
	var out: Array = []
	for id in set_ids():
		out.append_array(set_cards(id))
	return out


## Parses every set now (e.g. behind a loading screen) so later lookups never touch disk.
func load_all() -> void:
	if _all_loaded:
		return
	for id in set_ids():
		set_cards(id)
	_all_loaded = true

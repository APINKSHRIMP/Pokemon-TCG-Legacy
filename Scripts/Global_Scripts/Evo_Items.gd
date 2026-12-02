class_name EvoItems
extends RefCounted

## EVOLUTION ITEMS (2026-12-01): the stones, trade items and Linking Cord the player can
## find, be gifted, win or buy. The list lives in NPC_and_Opponent_Data/Pokemon/Evo_Items.json
## (id -> name, description, evolves); the sprite is Image_Assets/Evo_Items/<id>.png, a plain 32px
## Pokesprite icon (items/, NO white outline -- user, 2026-12-01; the three Legends Arceus
## items are from the Essentials pack), always drawn NEAREST and spun as a thin 3D cut-out
## (Spin3D, "darken" edge, mirrored back -- the same look as a costume).
##
## Owning them is GameState (progress["evo_items"] = {id: count}); handing one over with the
## reveal is MapManager.give_evo_item(). Nothing USES them yet: the evolution rules are
## still to come, and the per-item `evolves` notes are what they will follow.

const DATA_PATH := "res://NPC_and_Opponent_Data/Pokemon/Evo_Items.json"
const ART_DIR := "res://Image_Assets/Evo_Items/"
const PICKUPS_PATH := "res://NPC_and_Opponent_Data/Pokemon/Evo_Item_Pickups.json"
## Story flag set when a pickup is collected: FOUND_FLAG_PREFIX + its id.
const FOUND_FLAG_PREFIX := "evo_found_"

static var _items: Dictionary = {}
static var _order: Array = []
static var _loaded: bool = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary) or not (parsed.get("items") is Dictionary):
		push_error("EvoItems: could not read %s" % DATA_PATH)
		return
	_items = parsed["items"]
	_order = _items.keys()


## Every item id, in the file's order (the bag's order).
static func ids() -> Array:
	_load()
	return _order.duplicate()


## "Fire Stone", "fire_stone", "FIRESTONE" or "fire-stone" -> "fire-stone"; "" if unknown.
static func normalise(raw: String) -> String:
	_load()
	var s := raw.strip_edges().to_lower()
	if _items.has(s):
		return s
	var flat := s.replace(" ", "").replace("_", "").replace("-", "").replace("'", "")
	for id in _order:
		var id_flat := str(id).replace("-", "")
		var name_flat := str(_items[id].get("name", "")).to_lower().replace(" ", "").replace("-", "").replace("'", "")
		if flat == id_flat or flat == name_flat:
			return str(id)
	return ""


static func exists(id: String) -> bool:
	return normalise(id) != ""


static func label(id: String) -> String:
	_load()
	var key := normalise(id)
	return str(_items[key].get("name", key)) if key != "" else id


static func description(id: String) -> String:
	_load()
	var key := normalise(id)
	return str(_items[key].get("description", "")) if key != "" else ""


static func evolves(id: String) -> Array:
	_load()
	var key := normalise(id)
	return (_items[key].get("evolves", []) as Array).duplicate() if key != "" else []


static func art_path(id: String) -> String:
	var key := normalise(id)
	return ART_DIR + (key if key != "" else id) + ".png"


## "fire-stone x2" / "fire-stone,moon-stone" -> [{"id": "fire-stone", "count": 2}, ...].
## Unknown names are dropped with a warning. Used by NPC gifts and match rewards.
static func parse_list(raw: String) -> Array:
	var out: Array = []
	for part in raw.split(","):
		var p := part.strip_edges()
		if p == "":
			continue
		var count := 1
		var m := RegEx.create_from_string("^(.*?)\\s*[xX×]\\s*(\\d+)$").search(p)
		if m != null:
			p = m.get_string(1)
			count = maxi(1, int(m.get_string(2)))
		var id := normalise(p)
		if id == "":
			push_warning("EvoItems: unknown evolution item '%s'" % p)
			continue
		out.append({"id": id, "count": count})
	return out


## "a Fire Stone" / "an Up-Grade" / "3 Fire Stones" -- for the reveal text.
static func phrase(id: String, count: int = 1) -> String:
	var name := label(id)
	if count > 1:
		return "%d %s%s" % [count, name, "" if name.ends_with("s") else "s"]
	return ("an " if "AEIOU".contains(name.left(1).to_upper()) else "a ") + name

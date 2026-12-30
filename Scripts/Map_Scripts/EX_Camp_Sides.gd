class_name ExCampSides
extends RefCounted
## The camp's two sides. Somebody with a `side` ("aqua" / "magma") in the camp's Characters files battles whoever wears the
## other side's costume. Their own side gets `mates` instead, and ordinary clothes get `asks`. Once Archie and Maxie have
## made up, nobody minds what anybody wears or plays.
##
## `then` (somebody who has to be beaten first) holds an opponent back in the same way with `waits`. `as` is what somebody
## is called in their tent: whoever `moves_out` leaves it for good once beaten there, after the two sides have made up.

const COSTUMES := {"aqua": ["TeamAqua_M", "TeamAqua_F"], "magma": ["TeamMagma_M", "TeamMagma_F"]}
const OTHER_SIDE := {"aqua": "magma", "magma": "aqua"}
const PEACE_SCENE := "camp_giovanni"


## Which side the player is dressed for ("" = neither).
static func worn_side() -> String:
	for side: String in COSTUMES:
		for costume: String in COSTUMES[side]:
			if costume.to_lower() == NpcConditions.worn_sprite().to_lower().trim_suffix(".webp"):
				return side
	return ""


static func apply(cast: Dictionary) -> Dictionary:
	var peace := ExDays.seen(PEACE_SCENE)
	var worn := worn_side()
	var opponents: Array = []
	for entry: Dictionary in cast.get("opponents", []):
		if entry.get("moves_out", false) and peace and GameState.has_beaten_opponent(entry["name"]):
			continue
		if entry.has("as") and not GameState.has_beaten_opponent(entry["as"]):
			continue
		if entry.has("then") and not GameState.has_beaten_opponent(entry["then"]):
			cast["npcs"].append(_only_talks(entry, entry["waits"]))
		elif not entry.has("side"):
			opponents.append(entry)
		elif peace:
			entry.erase("restrictions")
			opponents.append(entry)
		elif worn == OTHER_SIDE[entry["side"]]:
			opponents.append(entry)
		else:
			cast["npcs"].append(_only_talks(entry, entry["asks"] if worn == "" else entry["mates"]))
	cast["opponents"] = opponents
	return cast


## The same person in the same place, with one thing to say and no match.
static func _only_talks(entry: Dictionary, words: String) -> Dictionary:
	var person := CharacterSchedule.merge_constants(entry, "opponents", entry["name"])
	person["npc_type"] = "text_only"
	person["meet_text"] = words
	person["repeat_text"] = words
	person.erase("lead_in")
	return person

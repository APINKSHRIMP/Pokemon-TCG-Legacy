class_name NpcConditions
extends RefCounted

# ============================================================
# ============================================================
# One condition is a dictionary {"type": ..., <its value keys>, "not": true?}. The same shape is used
#   - in a character's `requires` (who is on the map at all - checked when the map loads), and
#   - in a character's `reactions` (IF -> THEN rules - checked every time the player talks to them).
# MapManager._evaluate_condition() runs the original types (beaten / met / flag / all / any) and hands
# everything listed in EXTRA_TYPES to evaluate_extra() here. `"not": true` flips any of them.
#
# A reaction rule (character file, key `reactions`, a list - the first rule whose IF passes wins):
# {"id": "r1", stable key the save remembers the rule by "if": [cond, ...], ALL must be true (empty
# = always) "every_time": true, true = only while the IF is true right now false = once it has
# fired it stays on for good "first": "...", said the first time the rule fires "after": "...",
# said every time after that ("" = say `first` again) "gift_type": "...", "gift_value": "...",
# handed over once, on the first firing "trade": {"give": {id: n}, "receive": {id: n}}, offered
# until it is done (see MapManager) "despawn": true} fades out after the box closes and never comes
# back
#
# "@self" as a target means the character the rule belongs to (so renaming them never breaks it).

const SELF := "@self"

## Every type the editor offers, in dropdown order: type -> [label, value kind]. Value kinds:
##   person  - a character name (or THIS NPC)       medal   - medal id + tier (-1 = any grade)
##   costume / coin / sleeve / pokemon - an asset name     card - card id + count
##   number  - "min"                                 flag    - a story flag key
const EDITOR_TYPES := {
	"npc_met":           ["Has talked to", "person"],
	"opponent_defeated": ["Has beaten", "person"],
	"medal":             ["Owns medal", "medal"],
	"wearing_costume":   ["Is wearing costume", "costume"],
	"following":         ["Has Pokémon following", "pokemon"],
	"owns_card":         ["Owns card (at least)", "card"],
	"owns_costume":      ["Owns costume", "costume"],
	"owns_coin":         ["Owns coin", "coin"],
	"owns_sleeve":       ["Owns sleeve", "sleeve"],
	"league_rank":       ["League rank at least", "number"],
	"cash":              ["Has money at least", "number"],
	"beaten_count":      ["Has beaten N opponents", "number"],
	"flag_set":          ["Story flag is set", "flag"],
	"day":               ["Day at least", "number"],
}

## Types evaluate_extra() owns (the rest live in MapManager._evaluate_condition).
const EXTRA_TYPES := ["medal", "wearing_costume", "following", "owns_card", "owns_costume",
	"owns_coin", "owns_sleeve", "league_rank", "cash", "beaten_count", "area_wins", "has_item",
	"tournament_beaten", "set_unlocked", "following_shiny", "medals_earned", "sets_finished", "set_complete", "story", "scene", "day"]

## The negated spellings the older data uses, folded into {type, not: true} for the editor.
const NEGATED_ALIASES := {
	"opponent_not_defeated": "opponent_defeated",
	"npc_not_met": "npc_met",
	"flag_not_set": "flag_set",
}


## evaluate_extra: true/false for the types above.
static func evaluate_extra(cond: Dictionary) -> bool:
	match str(cond.get("type", "")):
		"story":
			return SilverStory.in_range(str(cond["stage"]))
		"day":
			return GameState.get_date() >= int(cond.get("min", 1))
		"scene":   # one of SilverDays' is waiting to be walked into
			if ExDays.scenes().has(str(cond["scene"])):
				return ExDays.is_due(str(cond["scene"]))
			return GoldDays.is_due(str(cond["scene"])) if GoldDays.SCENES.has(str(cond["scene"])) else SilverDays.is_due(str(cond["scene"]))
		"medal":
			return medal_tier(str(cond.get("medal", ""))) >= maxi(0, int(cond.get("tier", -1)))
		"wearing_costume":
			return _norm(worn_sprite()) == _norm(str(cond.get("target", "")))
		"following":
			var follower := GameState.get_follower()
			if follower == "":
				return false
			var want := str(cond.get("target", ""))
			return want == "" or OverworldPokemonData.species_of(follower) == want
		"owns_card":
			return GameState.owned_card_count(str(cond.get("card", ""))) >= maxi(1, int(cond.get("count", 1)))
		"owns_costume":
			return GameState.has_costume(_norm(str(cond.get("target", ""))))
		"owns_coin":
			return GameState.has_coin(str(cond.get("target", "")))
		"owns_sleeve":
			return str(cond.get("target", "")) in GameState.get_sleeves()
		"league_rank":
			return GameState.league_rank() >= int(cond.get("min", 0))
		"cash":
			return GameState.get_cash() >= int(cond.get("min", 0))
		"has_item":
			return GameState.has_item(str(cond.get("target", "")))
		"tournament_beaten":   # leaders beaten so far in the Gym Challenge, or the "neo" one
			return Tournament.beaten_count(str(cond.get("tournament", "gym"))) >= int(cond.get("min", 1))
		"set_unlocked":   # its packs are on sale
			return GameState.is_set_unlocked(str(cond.get("target", "")))
		"following_shiny":
			return GameState.get_follower() != "" and PokemonHome.is_shiny(GameState.get_follower())
		"medals_earned":
			return MedalData.count_earned(MedalData.make_context()) >= int(cond.get("min", 1))
		"set_complete":   # every card in it owned
			var set_tally: Dictionary = MedalData.scan_collection()["per_set"].get(str(cond.get("target", "")), {})
			return int(set_tally.get("total", 0)) > 0 and set_tally["owned"] >= set_tally["total"]
		"sets_finished":
			var finished := 0
			for tally: Dictionary in MedalData.scan_collection()["per_set"].values():
				if tally["total"] > 0 and tally["owned"] >= tally["total"]:
					finished += 1
			return finished >= int(cond.get("min", 1))
		"area_wins":   # different people beaten in one area of the EX League or Holon
			return ExLeague.area_wins(str(cond["area"])) >= int(cond.get("min", 1))
		"beaten_count":
			return (GameState.progress.get("opponents_beaten", []) as Array).size() >= int(cond.get("min", 0))
	return true


## Highest grade index of a medal the player has (0 = first grade), -1 = not earned.
static func medal_tier(medal_id: String) -> int:
	for def in MedalData.all():
		if def is Dictionary and str(def.get("id", "")) == medal_id:
			return MedalData.earned_tier(def, MedalData.make_context())
	return -1


## The costume sprite the player is wearing now ("" if unknown).
static func worn_sprite() -> String:
	return String(GameState.current_data().get("sprite", ""))


static func _norm(sprite: String) -> String:
	return sprite.strip_edges().to_lower().trim_suffix(".webp")


## A copy of `cond` (and anything nested in it) with "@self" swapped for `who`.
static func with_self(cond: Variant, who: String) -> Variant:
	if cond is String:
		return who if cond == SELF else cond
	if cond is Array:
		var out: Array = []
		for c in cond:
			out.append(with_self(c, who))
		return out
	if cond is Dictionary:
		var out: Dictionary = {}
		for k in cond:
			out[k] = with_self(cond[k], who)
		return out
	return cond


## Turn a stored `requires` (string shorthand, a dict, a single condition or an "all" of
## conditions) into the editor's row list.
static func requires_to_rows(req: Variant) -> Variant:
	if req == null or (req is String and str(req).strip_edges() == ""):
		return []
	var cond := CharacterSchedule.to_condition(req)
	if cond.is_empty():
		return null
	return _cond_to_rows(cond)


static func _cond_to_rows(cond: Dictionary) -> Variant:
	var t := str(cond.get("type", ""))
	match t:
		"all":
			var rows: Array = []
			for sub in cond.get("conditions", []):
				if not sub is Dictionary:
					return null
				var got = _cond_to_rows(sub)
				if got == null:
					return null
				rows.append_array(got)
			return rows
		"all_opponents_defeated":
			var rows2: Array = []
			for who in cond.get("targets", []):
				rows2.append({"type": "opponent_defeated", "target": str(who)})
			return rows2
		"not_all_opponents_defeated", "any_opponent_defeated", "any":
			return null
	var row: Dictionary = cond.duplicate(true)
	if NEGATED_ALIASES.has(t):
		row["type"] = NEGATED_ALIASES[t]
		row["not"] = true
	if not EDITOR_TYPES.has(str(row["type"])):
		return null
	return [row]


## The editor's rows back into what the file stores: the readable shorthand for one simple
## row ("not beaten: Pikachu Fan Leaf"), otherwise a dict ("all" for several).
static func rows_to_requires(rows: Array) -> Variant:
	if rows.is_empty():
		return null
	if rows.size() == 1:
		var short := _shorthand(rows[0])
		if short != "":
			return short
		return rows[0]
	return {"type": "all", "conditions": rows.duplicate(true)}


static func _shorthand(row: Dictionary) -> String:
	var heads := {"opponent_defeated": "beaten", "npc_met": "met", "flag_set": "flag"}
	var t := str(row.get("type", ""))
	if not heads.has(t):
		return ""
	var arg := str(row.get("flag" if t == "flag_set" else "target", ""))
	return ("not " if bool(row.get("not", false)) else "") + "%s: %s" % [heads[t], arg]


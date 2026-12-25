class_name CharacterSchedule
extends RefCounted

## Resolves a map's character file into the cast for one (day, time-of-day) slot.
##
## Character files live in NPC_and_Opponent_Data/Characters/ -- one per map, each
## character defined once with a `when` rule list.
##
## The entries handed back are in the same shape MapManager has always spawned, so
## everything downstream (constants merge, condition evaluation, actor setup) is
## untouched by the format change.

const DIR := "res://NPC_and_Opponent_Data/Characters/"

const STORY_CAST := "Story_Cast.json"

const TIME_LETTERS := {
	"M": "Morning", "A": "Afternoon", "E": "Evening", "N": "Night", "B": "Bedtime",
}

## Bedtime is opt-in: nobody is out that late unless their times name "B".
const OPT_IN_TIMES := ["Bedtime"]

## Anyone with no Bedtime rule of their own reads their Night rule instead, so a match that ends in
## Bedtime doesn't empty the room around the player.
const BEDTIME_KEEPS_NIGHT_CAST := [
	"Cafe", "Card_Mart", "Fish_Shop", "Fish_Shop_Downstairs", "Hotel", "Rocket_Mart", "TrainStation",
	"TownHall", "TownHall_Upstairs", "Windmill", "Ellie_House_Downstairs", "Ellie_House_Upstairs",
	"Alexander_House_Downstairs", "Alexander_House_Upstairs",
]

const CHAPTER_2_STARTED := {"type": "flag_set", "flag": "port_silver_reached"}

## Keys that describe the schedule itself rather than the character.
const SCHEDULE_KEYS := ["when", "days", "times", "loop", "kind"]

static var _cache: Dictionary = {}


## Load and cache one map's character file.
static func load_map(map_name: String) -> Dictionary:
	if _cache.has(map_name):
		return _cache[map_name]
	var path := DIR + map_name + ".json"
	var doc: Dictionary = {}
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				doc = parsed
			else:
				push_error("CharacterSchedule: %s is not a JSON object" % path)
	_add_story_cast(map_name, doc)
	_cache[map_name] = doc
	return doc


## Every map with anybody on it.
static func map_names() -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(DIR):
		if file.get_extension() == "json" and file != STORY_CAST:
			out.append(file.get_basename())
	for map_name: String in JSON.parse_string(FileAccess.get_file_as_string(DIR + STORY_CAST)):
		if not map_name.begins_with("_") and map_name not in out:
			out.append(map_name)
	return out


## The story's own people (Story_Cast.json) stand among the map's, placed by marker name.
static func _add_story_cast(map_name: String, doc: Dictionary) -> void:
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + STORY_CAST))
	for section: String in story.get(map_name, {}):
		if not doc.has(section):
			doc[section] = {}
		doc[section].merge(story[map_name][section])


## Drop the cache so an edited file is picked up without restarting.
static func invalidate(map_name: String = "") -> void:
	if map_name == "":
		_cache.clear()
	else:
		_cache.erase(map_name)


## Map a real date onto the authored day it repeats.
static func resolve_day(calendar: Dictionary, day: int) -> int:
	var loop: Dictionary = calendar.get("loop", {})
	if loop.is_empty():
		return day
	var from: int = int(loop.get("from", 1))
	var period: int = int(loop.get("period", 1))
	if period <= 0 or day < from:
		return day
	return from + ((day - from) % period)


## "3-6" | "1,3,5" | "2-8/2" | "4".
static func days_match(spec: Variant, day: int) -> bool:
	if spec == null:
		return true
	var text := str(spec).strip_edges()
	if text == "" or text == "*":
		return true
	for raw in text.split(","):
		var part := raw.strip_edges()
		if part == "":
			continue
		var step := 1
		var slash := part.find("/")
		if slash != -1:
			step = maxi(1, int(part.substr(slash + 1)))
			part = part.substr(0, slash)
		var dash := part.find("-", 1)   # from index 1, so a negative day survives
		if dash == -1:
			if int(part) == day:
				return true
			continue
		var lo := int(part.substr(0, dash))
		var hi := int(part.substr(dash + 1))
		if day >= lo and day <= hi and (day - lo) % step == 0:
			return true
	return false


## "M,A" | "MAEN" | "E" | "B".
static func times_match(spec: Variant, time_of_day: String) -> bool:
	if spec == null:
		return not OPT_IN_TIMES.has(time_of_day)
	var text := str(spec).strip_edges()
	if text == "" or text == "*":
		return not OPT_IN_TIMES.has(time_of_day)
	for i in text.length():
		var ch := text[i]
		if TIME_LETTERS.has(ch) and TIME_LETTERS[ch] == time_of_day:
			return true
	return false


## `condition_eval` is an optional Callable(Dictionary) -> bool, supplied by
## MapManager so rule selection can take progress into account.
##
## Without it a rule is chosen on days/times alone, and two rules covering the same
## slot but gated on opposite states -- "spread across the forest until you beat me"
## / "clustered by the gate once you have" -- could never both work: the first would
## always win and the second would never be reachable.
static func _rule_matches(rule: Dictionary, day: int, time_of_day: String,
		condition_eval: Callable = Callable(), inherited_requires: Variant = null) -> bool:
	if not days_match(rule.get("days"), day):
		return false
	if not times_match(rule.get("times"), time_of_day):
		return false
	var req = rule.get("requires")
	if req == null:
		req = inherited_requires
	if req != null and condition_eval.is_valid():
		var cond := to_condition(req)
		if not cond.is_empty() and not condition_eval.call(cond):
			return false
	return true


## Turn the readable `requires` shorthand back into the condition dictionary
## MapManager._evaluate_condition already understands.
static func to_condition(req: Variant) -> Dictionary:
	if req == null:
		return {}
	if req is Dictionary:
		var listy := {
			"all_beaten": "all_opponents_defeated",
			"any_beaten": "any_opponent_defeated",
			"not_all_beaten": "not_all_opponents_defeated",
		}
		for key in listy:
			if req.has(key):
				return {"type": listy[key], "targets": req[key]}
		return req
	var text := str(req).strip_edges()
	var negated := text.begins_with("not ")
	if negated:
		text = text.substr(4).strip_edges()
	var colon := text.find(":")
	if colon == -1:
		push_warning("CharacterSchedule: unparsable requires: " + str(req))
		return {}
	var head := text.substr(0, colon).strip_edges()
	var arg := text.substr(colon + 1).strip_edges()
	match head:
		"beaten":
			return {"type": "opponent_not_defeated" if negated else "opponent_defeated",
					"target": arg}
		"met":
			return {"type": "npc_not_met" if negated else "npc_met", "target": arg}
		"flag":
			return {"type": "flag_not_set" if negated else "flag_set", "flag": arg}
		"story":
			return {"type": "story", "stage": arg, "not": negated}
		"scene":
			return {"type": "scene", "scene": arg, "not": negated}
	push_warning("CharacterSchedule: unknown requires head: " + head)
	return {}


## Did the rule at `rule_index` state `field` itself, rather than inheriting it?
static func _rule_sets(character: Dictionary, rule_index: int, field: String) -> bool:
	if rule_index < 0:
		return false
	var rules = character.get("when")
	if not (rules is Array) or rule_index >= rules.size():
		return false
	var rule = rules[rule_index]
	return rule is Dictionary and rule.get(field) != null


## Expand one character body into the legacy entry shape the spawner consumes.
static func to_entry(name: String, body: Dictionary) -> Dictionary:
	var entry: Dictionary = {"name": name}

	var at = body.get("at")
	if at is Array and at.size() == 1:
		entry["at_marker"] = [at[0], 0, 0]
	elif at is Array and at.size() >= 2:
		if at[0] is String:
			entry["at_marker"] = at
		else:
			entry["position"] = {"x": at[0], "y": at[1]}
	elif at is String:
		entry["at_marker"] = [at, 0, 0]

	var move = body.get("move")
	if move is String:
		entry["pattern"] = move
	elif move is Dictionary:
		if move.has("pattern"):
			entry["pattern"] = move["pattern"]
		if move.has("speed"):
			entry["patrol_speed"] = move["speed"]
		if move.get("steps") is Array:
			entry["route_steps"] = move["steps"]
		if move.has("mode"):
			entry["route_mode"] = move["mode"]
		if move.has("radius"):
			entry["wander_radius"] = move["radius"]
		if move.get("box") is Array:
			entry["wander_box"] = move["box"]

	var says = body.get("says")
	if says is Dictionary:
		if says.has("meet"):        entry["meet_text"] = says["meet"]
		if says.has("repeat"):      entry["repeat_text"] = says["repeat"]
		if says.has("first_win"):   entry["first_win_text"] = says["first_win"]
		if says.has("rematch_win"): entry["rematch_win_text"] = says["rematch_win"]
		if says.has("loss"):        entry["loss_text"] = says["loss"]

	if body.get("requires") != null:
		var cond := to_condition(body["requires"])
		if not cond.is_empty():
			entry["condition"] = cond

	for key in body:
		if key in SCHEDULE_KEYS or key in ["at", "move", "says", "requires"]:
			continue
		entry[key] = body[key]
	return entry


## Rewrite one character's schedule from a list of {days, times} slots.
##
## One pair describes a rectangle -- those days, at those times -- and a real schedule
## often is not one ("day 2 mornings, day 3 evenings").
##
## `group` is the rule indices the slots currently occupy -- one variant's rules, as
## the character editor grouped them.
##
## Lives here rather than in the placement tool because this is the class that owns
## the schedule format, and because it is free of autoloads and can therefore be
## exercised by the headless verifier.
static func apply_schedule(character: Dictionary, schedule: Dictionary) -> Dictionary:
	var slots: Array = schedule.get("slots", [])
	if slots.is_empty():
		return {}
	var group: Array = schedule.get("group", [])
	var rules = character.get("when")

	if rules is Array and not rules.is_empty():
		if group.is_empty():
			# The editor always names the rules it owns.
			push_warning("CharacterSchedule: schedule named no owning rules, rule list left alone")
			return {}
		return _splice_rules(character, rules, slots, group)

	if slots.size() == 1:
		_write_slot(character, slots[0])
		return {}
	# More slots than one pair can state.
	character.erase("days")
	character.erase("times")
	var fresh: Array = []
	for slot in slots:
		fresh.append(_write_slot({}, slot))
	character["when"] = fresh
	return {}


## Replace the rules one variant owns with one rule per slot, in place.
##
## Slots are laid into the group's existing positions in order, so a rule that is not
## part of the group never moves relative to the ones that are -- `when` is evaluated
## top to bottom, first match wins, and shuffling it changes which variant answers.
static func _splice_rules(character: Dictionary, rules: Array, slots: Array,
		group: Array) -> Dictionary:
	# Every rule in the group states the same overrides -- that is what made it a group
	# -- so all the new rules are built from the first one's.
	var content: Dictionary = {}
	var first: int = int(group[0])
	if first >= 0 and first < rules.size() and rules[first] is Dictionary:
		content = (rules[first] as Dictionary).duplicate(true)

	var built: Array = []
	for slot in slots:
		built.append(_write_slot(content.duplicate(true), slot))

	var out: Array = []
	var remap: Dictionary = {}
	var used := 0
	var last_owned: int = int(group[group.size() - 1])
	for i in rules.size():
		if group.find(i) == -1:
			remap[i] = out.size()
			out.append(rules[i])
			continue
		if used < built.size():
			remap[i] = out.size()
			out.append(built[used])
			used += 1
		else:
			# The variant now needs fewer rules than it had.
			remap[i] = int(remap.get(first, 0))
		if i == last_owned:
			while used < built.size():
				out.append(built[used])
				used += 1
	# A group index past the end of the list (the file was edited by hand since the
	# map loaded) would otherwise lose its slots silently.
	while used < built.size():
		out.append(built[used])
		used += 1
	character["when"] = out
	return remap


## Put one {days, times} pair onto a dictionary.
static func _write_slot(target: Dictionary, slot: Variant) -> Dictionary:
	var pair: Dictionary = slot if slot is Dictionary else {}
	for key in ["days", "times"]:
		var value := str(pair.get(key, "")).strip_edges()
		if value == "":
			target.erase(key)
		else:
			target[key] = value
	return target


## The cast for one slot: { "npcs": [entry, ...], "opponents": [entry, ...] }.
static func cast_for(map_name: String, day: int, time_of_day: String,
		condition_eval: Callable = Callable()) -> Dictionary:
	var doc := load_map(map_name)
	var out := {"npcs": [], "opponents": []}
	if doc.is_empty():
		return out

	var calendar: Dictionary = doc.get("calendar", {})
	var looped_day := resolve_day(calendar, day)
	# A character's own Bedtime rule wins; Night is only the fallback.
	var times_to_try: Array = [time_of_day]
	if time_of_day == "Bedtime" and BEDTIME_KEEPS_NIGHT_CAST.has(map_name):
		times_to_try.append("Night")

	# People who leave for good when chapter 1 closes (Chapter.gd).
	var gone: Array = calendar.get("chapter_1_only", [])
	if not gone.is_empty() and not (condition_eval.is_valid() and condition_eval.call(CHAPTER_2_STARTED)):
		gone = []

	for section in ["npcs", "opponents"]:
		var cast: Dictionary = doc.get(section, {})
		for name in cast:
			if name in gone:
				continue
			var character: Dictionary = cast[name]
			# Story characters opt out of the loop and are matched against the real
			# date, so they stop existing once their authored days run out instead of
			# reappearing every time the calendar comes back around.
			var day_for_match: int = looped_day if character.get("loop", true) else day

			var body: Dictionary = {}
			for key in character:
				if key not in SCHEDULE_KEYS:
					body[key] = character[key]

			# -1 means the character's own top-level fields matched with no rule.
			var rule_index := -1
			var rules = character.get("when")
			if rules is Array:
				var hit: Dictionary = {}
				var matched := false
				for try_time in times_to_try:
					for i in rules.size():
						var rule = rules[i]
						if rule is Dictionary and _rule_matches(rule, day_for_match, try_time,
								condition_eval, character.get("requires")):
							hit = rule
							rule_index = i
							matched = true
							break
					if matched:
						break
				if not matched:
					continue
				for key in hit:
					if key in ["days", "times"]:
						continue
					# An explicit null clears a field the character sets above.
					if hit[key] == null:
						body.erase(key)
					else:
						body[key] = hit[key]
				if hit.has("kind"):
					body["kind"] = hit["kind"]
			else:
				var own_match := false
				for try_time in times_to_try:
					if _rule_matches(character, day_for_match, try_time, condition_eval):
						own_match = true
						break
				if not own_match:
					continue

			var target: String = section
			match body.get("kind", ""):
				"npc":      target = "npcs"
				"opponent": target = "opponents"
			var built := to_entry(name, body)
			# `at_owner` / `move_owner` record where the value actually came from: the rule
			# index if that rule overrode it, or -1 for the character's defaults.
			built["_source"] = {
				"section": section, "spawned_as": target, "name": name, "rule": rule_index,
				"at_owner": rule_index if _rule_sets(character, rule_index, "at") else -1,
				"move_owner": rule_index if _rule_sets(character, rule_index, "move") else -1,
			}
			out[target].append(built)
	return out


## Day and time are passed in rather than read from GameState so this whole class
## stays a pure function of its data -- which is what lets verify_schedule.gd
## exercise it headlessly, with no autoloads and no save file.
static func find_opponent(map_name: String, opponent_name: String,
		day: int, time_of_day: String, condition_eval: Callable = Callable()) -> Dictionary:
	var cast := cast_for(map_name, day, time_of_day, condition_eval)
	var wanted := opponent_name.strip_edges().to_lower()
	for entry in cast.get("opponents", []):
		if str(entry.get("name", "")).strip_edges().to_lower() == wanted:
			return merge_constants(entry, "opponents", entry.get("name", ""))
	# The opponent may have been filtered out by its own condition after being
	# beaten -- fall back to the character's defaults so the outro can still find
	# its rewards and dialogue.
	var doc := load_map(map_name)
	var pool: Dictionary = doc.get("opponents", {})
	var matched := AssetLookup.match_key(pool, opponent_name)
	var character = pool.get(matched) if matched != "" else null
	if character is Dictionary:
		var body: Dictionary = {}
		for key in character:
			if key not in SCHEDULE_KEYS:
				body[key] = character[key]
		return merge_constants(to_entry(matched, body), "opponents", matched)
	# Somebody only a cutscene fights stands on no map at all.
	var made_up := {"name": opponent_name}
	var known := merge_constants(made_up.duplicate(), "opponents", opponent_name)
	return known if known.size() > made_up.size() else {}


## Layer All_NPC_Constant_Data.json underneath an entry.
static func merge_constants(entry: Dictionary, section: String, name: String) -> Dictionary:
	var file := FileAccess.open("res://NPC_and_Opponent_Data/All_NPC_Constant_Data.json",
			FileAccess.READ)
	if file == null:
		return entry
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return entry
	var pool: Dictionary = parsed.get(section, {})
	var matched := AssetLookup.match_key(pool, name)
	var consts: Dictionary = pool.get(matched, {}) if matched != "" else {}
	var merged := entry.duplicate(true)
	for key in consts:
		if not merged.has(key):
			merged[key] = consts[key]
	return merged

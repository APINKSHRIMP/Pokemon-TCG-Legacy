class_name PokemonPrefs
extends RefCounted

## WHAT EACH POKÉMON LIKES (2026-11-24): one food and one bed per Pokémon, read from
## NPC_and_Opponent_Data/Pokemon/Pokemon_Food_And_Beds.csv (the user fills it in; Excel is fine).
## Many Pokémon can share a food or a bed -- Rattata and Pikachu both like Rat Cheese, but
## Rattata sleeps on a Hay Bale and Pikachu on the Glowing Crystal Rock.
##
## Columns used (found by header name, any order): "Pokemon" (display name, so every variant
## sheet -- 019_Rattata, 019_Rattata_Alolan -- shares the row), "Food", "Bed", "Evolution",
## "Hunger" (hours until it is hungry; blank = never - PokemonCare), "Sleeps" (the ONE time
## slot it sleeps in: Morning / Afternoon / Evening / Night, blank = Night - PokemonCare;
## Night includes after midnight), "Follower Rate" and "Eat And Run" (BUG NET, 2026-11-29:
## percent chances, "35" or "35%" - see FollowingPokemon.net_follow_roll). Other columns
## are notes for the user. Names are matched ignoring case, and a bed may be written as its
## name ("Hay Bale") or its sprite file name ("Haybale", "Lily_Pad_Big").
##   * Food blank -> no food attracts it (only the debug SUPER FOOD).
##   * Bed blank, or a name Pokemon_Beds.json does not have -> Pokemon_Beds.json's default_bed.
## The CSV has a "keep" .import next to it so Godot ships it as-is instead of importing it
## as a translation table.

const CSV_PATH := "res://NPC_and_Opponent_Data/Pokemon/Pokemon_Food_And_Beds.csv"

static var _rows: Dictionary = {}   ## lower-case display name -> {"food": String, "bed": String}
static var _loaded: bool = false
static var _bad_beds_reported: Dictionary = {}


static func rows() -> Dictionary:
	if not _loaded:
		_loaded = true
		_rows = _parse()
	return _rows


static func reload() -> void:
	_loaded = false
	_bad_beds_reported.clear()


static func _parse() -> Dictionary:
	var out: Dictionary = {}
	if not FileAccess.file_exists(CSV_PATH):
		push_error("PokemonPrefs: no %s" % CSV_PATH)
		return out
	var f := FileAccess.open(CSV_PATH, FileAccess.READ)
	if f == null:
		return out
	var header := f.get_csv_line()
	var cols := {}
	for i in header.size():
		cols[header[i].replace("﻿", "").strip_edges().to_lower()] = i
	var name_col: int = cols.get("pokemon", -1)
	var food_col: int = cols.get("food", -1)
	var bed_col: int = cols.get("bed", -1)
	var evo_col: int = cols.get("evolution", -1)
	var hunger_col: int = cols.get("hunger", -1)
	var sleeps_col: int = cols.get("sleeps", -1)
	var follow_col: int = cols.get("follower rate", cols.get("follow rate", -1))
	var run_col: int = cols.get("eat and run", -1)
	if name_col < 0:
		push_error("PokemonPrefs: %s has no 'Pokemon' column" % CSV_PATH)
		return out
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() <= name_col:
			continue
		var pokemon := line[name_col].strip_edges()
		if pokemon == "":
			continue
		out[pokemon.to_lower()] = {
			"food": line[food_col].strip_edges() if food_col >= 0 and line.size() > food_col else "",
			"bed": line[bed_col].strip_edges() if bed_col >= 0 and line.size() > bed_col else "",
			"evolution": line[evo_col].strip_edges() if evo_col >= 0 and line.size() > evo_col else "",
			"hunger": line[hunger_col].strip_edges() if hunger_col >= 0 and line.size() > hunger_col else "",
			"sleeps": line[sleeps_col].strip_edges() if sleeps_col >= 0 and line.size() > sleeps_col else "",
			"follow_rate": line[follow_col].strip_edges() if follow_col >= 0 and line.size() > follow_col else "",
			"eat_and_run": line[run_col].strip_edges() if run_col >= 0 and line.size() > run_col else "",
		}
	return out


static func _row(species_key: String) -> Dictionary:
	return rows().get(OverworldPokemonData.display_name(species_key).to_lower(), {})


## The one food this species likes, "" for none.
static func food_of(species_key: String) -> String:
	return str(_row(species_key).get("food", ""))


## The KIND of bed this species sleeps in: a key of Pokemon_Beds.json "beds", never "".
static func bed_of(species_key: String) -> String:
	var written := str(_row(species_key).get("bed", ""))
	if written != "":
		var bed := PokemonHome.canonical_bed(written)
		if bed != "":
			return bed
		if not _bad_beds_reported.has(written):
			_bad_beds_reported[written] = true
			push_warning("PokemonPrefs: bed '%s' (CSV) is not in Pokemon_Beds.json, using the default" % written)
	return PokemonHome.default_bed()


## The CSV's Evolution cell for this species, as written ("" for none). PokemonEvolution reads it.
static func evolution_of(species_key: String) -> String:
	return str(_row(species_key).get("evolution", ""))


## The CSV's Hunger cell: hours until this species is hungry. 0 = blank / not a number = never.
static func hunger_of(species_key: String) -> float:
	var cell := str(_row(species_key).get("hunger", ""))
	return maxf(cell.to_float(), 0.0) if cell.is_valid_float() else 0.0


## BUG NET: the CSV's "Follower Rate" cell - the % chance a caught Pokémon that smells a
## food it likes in your bag eats it. Blank / not a number = `fallback` (the food's own
## chance from Pokemon_Foods.json).
static func follow_rate_of(species_key: String, fallback: float) -> float:
	return _percent(str(_row(species_key).get("follow_rate", "")), fallback)


## BUG NET: the CSV's "Eat And Run" cell - the % chance that, having eaten the food, it
## runs off anyway instead of following you. Blank = 0 (it never runs).
static func eat_and_run_of(species_key: String) -> float:
	return _percent(str(_row(species_key).get("eat_and_run", "")), 0.0)


## "35", "35%" or " 35.5 % " -> 35.0 (clamped 0-100); anything else -> `fallback`.
static func _percent(cell: String, fallback: float) -> float:
	var t := cell.replace("%", "").strip_edges()
	return clampf(t.to_float(), 0.0, 100.0) if t.is_valid_float() else fallback


## The CSV's Sleeps cell: the time slot this species sleeps in ("Morning", "Afternoon",
## "Evening" or "Night"); blank or anything else = "Night".
const SLEEP_SLOTS := ["Morning", "Afternoon", "Evening", "Night"]

static func sleeps_of(species_key: String) -> String:
	var cell := str(_row(species_key).get("sleeps", "")).strip_edges().capitalize()
	return cell if cell in SLEEP_SLOTS else "Night"


## Every food any Pokémon in the CSV likes, in first-seen order.
static func food_names() -> Array:
	var out: Array = []
	for row in rows().values():
		var food := str(row.get("food", ""))
		if food != "" and food not in out:
			out.append(food)
	return out

class_name PokemonPrefs
extends RefCounted

## WHAT EACH POKÉMON LIKES (2026-11-24): one food and one bed per Pokémon, read from
## NPC_and_Opponent_Data/Pokemon/Pokemon_Food_And_Beds.csv (the user fills it in; Excel is fine).
## Many Pokémon can share a food or a bed -- Rattata and Pikachu both like Rat Cheese, but
## Rattata sleeps on a Hay Bale and Pikachu on the Glowing Crystal Rock.
##
## Columns used (found by header name, any order): "Pokemon" (display name, so a variant sheet
## -- 025_Pikachu_Female -- shares the row; a REGIONAL form has its own, see _row), "Food", "Bed", "Evolution",
## "Belly" + "Depletion" (BELLY, 2026-12-01: belly size 20-1000 and how much of it empties
## per in-game hour; blank Belly = never hungry - PokemonCare), "Sleeps" (the ONE time
## slot it sleeps in: Morning / Afternoon / Evening / Night, blank = Night - PokemonCare;
## Night includes after midnight), "Follower Rate" and "Eat And Run" (BUG NET, 2026-11-29:
## percent chances, "35" or "35%" - see FollowingPokemon.net_follow_roll). Other columns
## are notes for the user. Names are matched ignoring case, and a bed may be written as its
## name ("Hay Bale") or its sprite file name ("Haybale", "Swirl_Doormat").
##   * Food is a FOOD RULE over Food_Categories.csv (2026-12-01, see FOOD GROUPS below);
##     "Bait" (fish) and "Seed" (hopping birds) columns name one extra item each.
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
	_food_tags_loaded = false
	_rule_cache.clear()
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
	var belly_col: int = cols.get("belly", -1)
	var depletion_col: int = cols.get("depletion", -1)
	var sleeps_col: int = cols.get("sleeps", -1)
	var follow_col: int = cols.get("follower rate", cols.get("follow rate", -1))
	var run_col: int = cols.get("eat and run", -1)
	var bait_col: int = cols.get("bait", -1)
	var seed_col: int = cols.get("seed", -1)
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
			"belly": line[belly_col].strip_edges() if belly_col >= 0 and line.size() > belly_col else "",
			"depletion": line[depletion_col].strip_edges() if depletion_col >= 0 and line.size() > depletion_col else "",
			"sleeps": line[sleeps_col].strip_edges() if sleeps_col >= 0 and line.size() > sleeps_col else "",
			"follow_rate": line[follow_col].strip_edges() if follow_col >= 0 and line.size() > follow_col else "",
			"eat_and_run": line[run_col].strip_edges() if run_col >= 0 and line.size() > run_col else "",
			"bait": line[bait_col].strip_edges() if bait_col >= 0 and line.size() > bait_col else "",
			"seed": line[seed_col].strip_edges() if seed_col >= 0 and line.size() > seed_col else "",
		}
	return out


## REGIONAL FORMS (user 2026-12-01) are SEPARATE species: "037_Vulpix_Alolan" reads only its own
## row "Vulpix (Alolan)" (food, bed, belly, sleep, evolution... - an Alolan Vulpix sleeps Cooled,
## not Heated) and never the plain Vulpix row. Other forms (Female, Furfrou trims, Burmy cloaks,
## Basculin stripes...) still share the plain row, except for Evolution (evolution_rule_of).
const REGIONAL_FORMS := ["Alolan", "Galarian", "Hisuian", "Paldean"]


static func is_regional(species_key: String) -> bool:
	var parts := OverworldPokemonData.species_of(species_key).split("_")
	return parts.size() > 2 and parts[2] in REGIONAL_FORMS


## The CSV row name for a form sheet, the Field Guide way: "038_Ninetales_Alolan" ->
## "Ninetales (Alolan)", "128_Tauros_Paldean_Aqua" -> "Tauros (Paldean Aqua)".
static func form_row_name(species_key: String) -> String:
	var key := OverworldPokemonData.species_of(species_key)
	var parts := key.split("_")
	if parts.size() <= 2:
		return OverworldPokemonData.display_name(key)
	return "%s (%s)" % [OverworldPokemonData.display_name(key), " ".join(Array(parts).slice(2)).replace("_", " ")]


static func _row(species_key: String) -> Dictionary:
	if is_regional(species_key):
		return rows().get(form_row_name(species_key).to_lower(), {})
	return rows().get(OverworldPokemonData.display_name(species_key).to_lower(), {})


## The CSV's Food cell as written: a FOOD RULE ("Meat + Cooked + Hot / Spicy"), "" for none.
## Use likes_food() / liked_foods() to ask what it actually eats.
static func food_of(species_key: String) -> String:
	return str(_row(species_key).get("food", ""))


## FISHING BAIT (2026-12-01): the one bait this species bites on ("" = not a fish). Each
## family in a fishing spot's time slot has its own bait, so a bait aims at one family.
static func bait_of(species_key: String) -> String:
	return str(_row(species_key).get("bait", ""))


## BIRD SEED (2026-12-01): the seed a hopping-bird line comes down for ("" = none).
static func seed_of(species_key: String) -> String:
	return str(_row(species_key).get("seed", ""))


# ============================================================
# FOOD GROUPS (2026-12-01)
# ============================================================
# Every food and its tags live in Food_Categories.csv (columns Name, Categories; tags
# comma-separated). A Pokémon's Food cell is a RULE over names and tags:
#   "/"  = OR      "Green / Vegetable"         anything green, or any vegetable
#   "+"  = AND     "Meat + Cooked + Hot"       hot cooked meat only
#   "!"  = NOT     "Fruit + !Sour"             fruit that isn't sour
# A word matches a food when it is the food's NAME or one of its TAGS (ignoring case), so
# "Dragon Fruit" is that one food, "Rock" every rock, and "Orange" the fruit plus every
# orange-coloured food. A bait or seed name works as a word too.

const FOOD_CATEGORIES_PATH := "res://NPC_and_Opponent_Data/Pokemon/Food_Categories.csv"
## Item names for bait and seeds. Their art is in Image_Assets/Food/Bait and /Seeds
## (Pokemon_Foods.json "sprite" names the file).
const FRESH_BAITS := ["Earthworm Bait", "Leech Bait", "Bug Bait"]
const SEA_BAITS := ["Sardine Bait", "Shrimp Bait", "Squid Bait"]
const SEEDS := ["Basic Seeds", "Spicy Seeds", "Salty Seeds", "Luscious Seeds"]

static var _food_tags: Dictionary = {}   ## lower-case food name -> {"name": String, "tags": [lower-case]}
static var _food_tags_loaded: bool = false
static var _rule_cache: Dictionary = {}  ## rule text -> parsed [[{word, not}]]


static func _categories() -> Dictionary:
	if _food_tags_loaded:
		return _food_tags
	_food_tags_loaded = true
	_food_tags = {}
	if not FileAccess.file_exists(FOOD_CATEGORIES_PATH):
		push_error("PokemonPrefs: no %s" % FOOD_CATEGORIES_PATH)
		return _food_tags
	var f := FileAccess.open(FOOD_CATEGORIES_PATH, FileAccess.READ)
	if f == null:
		return _food_tags
	var header := f.get_csv_line()
	var name_col := -1
	var cat_col := -1
	var fill_col := -1
	var quality_col := -1
	for i in header.size():
		match header[i].replace("﻿", "").strip_edges().to_lower():
			"name": name_col = i
			"categories": cat_col = i
			"belly fill": fill_col = i
			"quality": quality_col = i
	if name_col < 0:
		push_error("PokemonPrefs: %s has no 'Name' column" % FOOD_CATEGORIES_PATH)
		return _food_tags
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() <= name_col or line[name_col].strip_edges() == "":
			continue
		var tags: Array = []
		if cat_col >= 0 and line.size() > cat_col:
			for t in line[cat_col].split(","):
				if t.strip_edges() != "":
					tags.append(t.strip_edges().to_lower())
		var food_name := line[name_col].strip_edges()
		var fill := line[fill_col].strip_edges() if fill_col >= 0 and line.size() > fill_col else ""
		var quality := line[quality_col].strip_edges() if quality_col >= 0 and line.size() > quality_col else ""
		_food_tags[food_name.to_lower()] = {"name": food_name, "tags": tags,
				"fill": fill.to_int() if fill.is_valid_int() else -1,
				"quality": quality.to_int() if quality.is_valid_int() else -1}
	return _food_tags


## Every eating food in Food_Categories.csv, in file order (bait and seeds not included).
static func category_foods() -> Array:
	var out: Array = []
	for entry in _categories().values():
		out.append(str(entry["name"]))
	return out


## A food's tags as written in Food_Categories.csv (lower case); [] for bait, seeds, unknowns.
static func food_tags(food_name: String) -> Array:
	return _categories().get(food_name.strip_edges().to_lower(), {}).get("tags", [])


static func _parse_rule(rule: String) -> Array:
	if _rule_cache.has(rule):
		return _rule_cache[rule]
	var any_of: Array = []
	for option in rule.split("/"):
		var all_of: Array = []
		for word in option.split("+"):
			var w := word.strip_edges().to_lower()
			var negate := w.begins_with("!")
			if negate:
				w = w.substr(1).strip_edges()
			if w != "":
				all_of.append({"word": w, "not": negate})
		if not all_of.is_empty():
			any_of.append(all_of)
	_rule_cache[rule] = any_of
	return any_of


## Does `food_name` satisfy a food rule? (See FOOD GROUPS above.)
static func rule_matches(rule: String, food_name: String) -> bool:
	var name := food_name.strip_edges().to_lower()
	var tags := food_tags(food_name)
	for all_of in _parse_rule(rule):
		var ok := true
		for term in all_of:
			var hit: bool = term["word"] == name or tags.has(term["word"])
			if hit == bool(term["not"]):
				ok = false
				break
		if ok:
			return true
	return false


## Does this species eat `food_name`? Its Food rule, its Bait or its Seed.
static func likes_food(species_key: String, food_name: String) -> bool:
	var item := food_name.strip_edges()
	if item == "":
		return false
	for single in [bait_of(species_key), seed_of(species_key)]:
		if single != "" and single.to_lower() == item.to_lower():
			return true
	var rule := food_of(species_key)
	return rule != "" and rule_matches(rule, item)


## Every eating food this species' Food rule accepts (bait and seed not included).
static func liked_foods(species_key: String) -> Array:
	var out: Array = []
	var rule := food_of(species_key)
	if rule == "":
		return out
	for food_name in category_foods():
		if rule_matches(rule, food_name):
			out.append(food_name)
	return out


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


## EVOLUTION RULES (2026-12-01): the Evolution cell is written on the EVOLVED species (the
## user's choice: Eevee's split is spread over Vaporeon, Jolteon...). A regional / other form
## ("038_Ninetales_Alolan") reads its OWN row, named the Field Guide way - "Ninetales (Alolan)",
## "Lycanroc (Midnight)" - and never the plain species' row ("" when that row is missing).
static func evolution_rule_of(target_key: String) -> String:
	var key := OverworldPokemonData.species_of(target_key)
	if key.split("_").size() > 2:
		return str(rows().get(form_row_name(key).to_lower(), {}).get("evolution", ""))
	return evolution_of(key)


## BELLY (2026-12-01): the CSV's Belly cell - how big its belly is (20-1000). 0 = blank / not
## a number = it never gets hungry (and can't be fed).
static func belly_of(species_key: String) -> float:
	var cell := str(_row(species_key).get("belly", ""))
	return maxf(cell.to_float(), 0.0) if cell.is_valid_float() else 0.0


## The CSV's Depletion cell: how much of its belly empties per in-game hour (blank = 0).
static func depletion_of(species_key: String) -> float:
	var cell := str(_row(species_key).get("depletion", ""))
	return maxf(cell.to_float(), 0.0) if cell.is_valid_float() else 0.0


## How much of a belly one of `food_name` fills: Food_Categories.csv "Belly Fill", or
## "belly_fill" in Pokemon_Foods.json for bait and seeds. DEFAULT_BELLY_FILL if neither says.
const DEFAULT_BELLY_FILL := 30
const DEFAULT_QUALITY := 2

static func belly_fill(food_name: String) -> int:
	var fill := int(_categories().get(food_name.strip_edges().to_lower(), {}).get("fill", -1))
	if fill < 0:
		fill = int(FollowingPokemon.food_info(food_name).get("belly_fill", -1))
	return fill if fill >= 0 else DEFAULT_BELLY_FILL


## A food's Quality, 1-10 = the affection one feed of it gives (Food_Categories.csv "Quality",
## or "quality" in Pokemon_Foods.json). PokemonCare.feed() adds it.
static func food_quality(food_name: String) -> int:
	var q := int(_categories().get(food_name.strip_edges().to_lower(), {}).get("quality", -1))
	if q < 0:
		q = int(FollowingPokemon.food_info(food_name).get("quality", -1))
	return clampi(q if q > 0 else DEFAULT_QUALITY, 1, 10)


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


## Every bag food: the eating foods (Food_Categories.csv), then the baits, then the seeds.
static func food_names() -> Array:
	var out: Array = category_foods()
	for item in FRESH_BAITS + SEA_BAITS + SEEDS:
		if item not in out:
			out.append(item)
	return out

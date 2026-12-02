class_name FishingData
extends RefCounted

## Which Pokémon can be hooked where, and at what time of day.
##
## A fishing SPOT is a spawn point like any other -- template `fishing_spot`, placed and
## given its water rectangle with V in the placement tool (DEL -> NEW NPC / OPPONENT /
## POKÉMON -> Fishing spot). It spawns nothing: what it carries is the water and the
## four tables.
##
##   { "id": "fishing_spot_1", "template": "fishing_spot", "at": [-715, 3009],
##     "region": [-1056, 2799, -374, 3218],
##     "tables": { "Morning": { "table": [ {"species": "129_Magikarp", "percent": 60} ] },
##                 "Afternoon": { "table": [] }, "Evening": {...}, "Night": {...} } }
##
## A map may have as many as it likes and they fish differently: a cast uses the spot
## whose water the player is standing in, or failing that the nearest one
## (OverworldPokemonData.nearest_fishing_spot). The Fish_* rects in the map scene still
## say only which way the player faces to cast -- they name no spot and need no edits.
##
## Percentages are WEIGHTS, not probabilities -- the same convention as every other
## table in the spawn file. A cast always rolls exactly one fish, so unlike a spawn point
## there is no `chance` and no `interval`. An empty table means nothing bites at that
## time of day and the player has to reel in by hand.
##
## The six numbers that make up a fish's fight (energy, line strength, recharge time,
## reel step, initial distance, lateral speed) are NOT here: they belong to the species,
## in Overworld_Pokemon.json, so a species fights the same way at every spot and time of
## day. They are edited on the same form and read through OverworldPokemonData.fish_stats().

static var _cache: Dictionary = {}


## Every fishing spot on a map, in file order.
static func spots_for(map_data: String) -> Array:
	if _cache.has(map_data):
		return _cache[map_data]
	var spots := OverworldPokemonData.fishing_spots(OverworldPokemonData.load_spawns(map_data))
	_cache[map_data] = spots
	return spots


## The spot a cast from `world_pos` fishes: the one the player is stood in, else the
## nearest. {} when the map has no fishing spots at all.
static func spot_at(map_data: String, world_pos: Vector2) -> Dictionary:
	return OverworldPokemonData.nearest_fishing_spot(spots_for(map_data), world_pos)


## The water a spot's hooked fish fights inside, in world coordinates. An empty Rect2
## for no spot at all, which is what puts the minigame on its own fixed distances.
static func region_of(spot: Dictionary) -> Rect2:
	return OverworldPokemonData.fishing_region(spot) if not spot.is_empty() else Rect2()


## One spot's species rows for the time it is right now.
static func current_table(spot: Dictionary) -> Array:
	var table := OverworldPokemonData.time_table(spot.get("tables"), GameState.get_time())
	var rows = table.get("table", [])
	return rows if rows is Array else []


## One row rolled off a spot's current table -- {species, percent} -- or {} when nothing
## is listed. The row and not just the species, because its `percent` is the fish's
## rarity on THIS table and feeds its Fish Coin reward. How the fish FIGHTS is not here:
## it belongs to the species, in the registry -- see OverworldPokemonData.fish_stats().
##
## The roll uses the CURRENT ROD's rates (FishingRods.adjusted_rate): big fish up or
## gone, small fish down. The row handed back is the table's own, untouched, so its
## `percent` -- and therefore the Fish Coin reward -- never depends on the rod.
##
## BAIT (2026-12-01): with a `bait` on the hook, every species that bites on it (its CSV
## Bait, PokemonPrefs.bait_of) has its weight x BAIT_MULTIPLIER before the roll, still
## weighed against the rest. No bait = the table's own rates.
const BAIT_MULTIPLIER := 5.0

static func pick_fish_row(spot: Dictionary, bait: String = "") -> Dictionary:
	var rows: Array = []
	var weights: Array = []
	var total := 0.0
	for row in current_table(spot):
		if not row is Dictionary:
			continue
		var species := str(row.get("species", ""))
		var w := FishingRods.adjusted_rate(maxf(0.0, float(row.get("percent", 0))),
				OverworldPokemonData.species_big_fish(species))
		if w <= 0.0:
			continue
		if bait != "" and PokemonPrefs.bait_of(species).to_lower() == bait.to_lower():
			w *= BAIT_MULTIPLIER
		rows.append(row)
		weights.append(w)
		total += w
	if total <= 0.0:
		return {}
	var r := randf() * total
	for i in rows.size():
		r -= float(weights[i])
		if r <= 0.0:
			return rows[i]
	return rows[rows.size() - 1]


## BAIT (2026-12-01): which baits work in a spot's water - PokemonPrefs.SEA_BAITS or
## FRESH_BAITS, decided by the baits of the fish in ALL its tables (whichever kind most of
## them bite on). [] for a spot with no baited fish.
static func baits_for_spot(spot: Dictionary) -> Array:
	var sea := 0
	var fresh := 0
	var tables = spot.get("tables")
	if tables is Dictionary:
		for slot in tables:
			var table = tables[slot]
			var rows = table.get("table", []) if table is Dictionary else []
			for row in (rows if rows is Array else []):
				if not row is Dictionary:
					continue
				var bait := PokemonPrefs.bait_of(str(row.get("species", "")))
				if bait in PokemonPrefs.SEA_BAITS:
					sea += 1
				elif bait in PokemonPrefs.FRESH_BAITS:
					fresh += 1
	if sea == 0 and fresh == 0:
		return []
	return PokemonPrefs.SEA_BAITS.duplicate() if sea >= fresh else PokemonPrefs.FRESH_BAITS.duplicate()


# ============================================================
# FISH COINS
# ============================================================
# Every landed fish pays out Fish Coins, scaled by how rare it is and how hard it is to
# land. The formula is the one in Spreadsheets/Fish_Export.xlsx (columns S..AC) -- keep
# the two in step. Every term reads a fish stat from the registry, plus the row's rate:
#
#   rarity      200 - rate * 4             commoner fish pay less (can go negative)
#   big         +150 if a big silhouette
#   size        100 * fish_size            the species' size, NOT the per-catch roll
#   line        200 / (line_strength/100)^2   a weak line is harder to keep
#   rest        200 / recharge_time        short rests = short reel windows
#   reel        20 / reel_step^2 * 100     small reel steps = more reeling
#   run         initial_distance / 2
#   speed       lateral_speed / 2
#   energy      energy / 2
#
#   coins = round(sum / FISH_COIN_DIVISOR * size_roll), at least 1.
#
# `size_roll` is the same 0.8..1.2 the minigame drew the fish at, so a big one of its
# kind is worth more. At the /20 divisor: Magikarp at rate 35 lands ~14-20, Wailord ~55-80.

## TWEAKABLE. The spreadsheet's AC column divides by 10; halved to 20 on 2026-10-07 (keep the
## sheet in step if it is used for tuning).
const FISH_COIN_DIVISOR := 20.0
const FISH_COIN_BIG_BONUS := 150.0
## Per-catch size roll -- the fish is drawn this much bigger or smaller than its species'
## fish_size, and its reward scales by the same factor.
const FISH_SIZE_ROLL_MIN := 0.8
const FISH_SIZE_ROLL_MAX := 1.2
## The flat bonus for a catch that is SENT TO FISH (there was room in its tanks) --
## paid on top of the catch reward, never instead of it. A catch with no room is not
## penalised: it just misses the bonus. "Big" is the registry's big-silhouette flag.
const FISH_SHOP_BONUS_SMALL := 10
const FISH_SHOP_BONUS_BIG := 25


static func roll_fish_size() -> float:
	return randf_range(FISH_SIZE_ROLL_MIN, FISH_SIZE_ROLL_MAX)


## The un-rolled reward sum for a species caught off a row of rate `rate` -- the
## spreadsheet's CALCULATION column. Exposed on its own for tuning tools.
static func fish_coin_points(species: String, rate: float) -> float:
	return fish_coin_points_for(OverworldPokemonData.fish_stats(species), rate,
			OverworldPokemonData.species_big_fish(species))


## The same sum from a stats dictionary (the fish_stats() keys) rather than the saved
## registry -- what the FISH TABLE editor uses to price a row as it is being edited.
static func fish_coin_points_for(s: Dictionary, rate: float, big: bool) -> float:
	var line := maxf(0.01, float(s["line_strength"]) / 100.0)
	var reel := maxf(0.01, float(s["reel_step"]))
	var total := 200.0 - rate * 4.0
	if big:
		total += FISH_COIN_BIG_BONUS
	total += 100.0 * float(s["fish_size"])
	total += 200.0 / (line * line)
	total += 200.0 / maxf(0.01, float(s["recharge_time"]))
	total += 20.0 / (reel * reel) * 100.0
	total += float(s["initial_distance"]) / 2.0
	total += float(s["lateral_speed"]) / 2.0
	total += float(s["energy"]) / 2.0
	return total


## What one landed fish is worth. fish_stats() clamps every stat above zero, so none of
## the divisions can blow up.
static func fish_coin_reward(species: String, rate: float, size_roll: float) -> int:
	var coins := fish_coin_points(species, rate) / FISH_COIN_DIVISOR * size_roll
	return maxi(1, int(round(coins)))


## The AVERAGE reward for a catch with these stats -- a size roll of 1.0, the middle of
## FISH_SIZE_ROLL_MIN..MAX. Excludes the sent-to-FISH bonus.
static func average_fish_coin_reward(stats: Dictionary, rate: float, big: bool) -> int:
	return maxi(1, int(round(fish_coin_points_for(stats, rate, big) / FISH_COIN_DIVISOR)))


## The sent-to-FISH bonus for this species (see FISH_SHOP_BONUS_*).
static func fish_shop_bonus(species: String) -> int:
	return FISH_SHOP_BONUS_BIG if OverworldPokemonData.species_big_fish(species) \
			else FISH_SHOP_BONUS_SMALL


## Dropped after the placement tool writes, so the next cast reads the new spots.
static func invalidate() -> void:
	_cache.clear()

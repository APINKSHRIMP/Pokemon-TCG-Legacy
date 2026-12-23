class_name PokemonSitter
extends RefCounted
## PRIMROSE, who feeds the Pokémon living at home. Never the one following you.
##
##   FREE   Olly has arranged it, from the first train to Port Silver until the bag is found:
##          hunger and affection stand still.
##   PAID   booked and cancelled over the phone. The day's money is taken when it is booked and
##          then every morning; hunger falls to PokemonCare.EAT_AT and stays there, affection
##          stands still. If the money isn't there she stops.

const MODE_KEY := "pokemon_sitter"
const FREE := "free"
const PAID := "paid"
## Set once Olly has passed her number on.
const NUMBER_FLAG := "pokemon_sitter_number"
const WHO := "Primrose"
## Hours a day a Pokémon spends awake and getting hungry.
const HOURS_A_DAY := 16.0
const SHOP_PATH := "res://NPC_and_Opponent_Data/cosmetic_shop_inventory.json"
const STOPPED_KEY := "pokemon_sitter_stopped"

const HELLO := "[HAPPY] Hello [NAME], it's Primrose!"
const NOBODY_HOME := "You don't have any Pokémon at home for me to look after. Give me a call when you do!"
const OFFER := "Would you like me to feed your Pokémon at home? Their food comes to $%d a day. I'll keep them from going hungry, but they'll still want to see you! Shall I start today?"
const STARTED := "Lovely, I'll head over now! I'll take $%d every morning until you tell me to stop."
const NOT_STARTED := "No problem at all. You know where I am!"
const TOO_POOR := "It'd be $%d for today, and it doesn't look like you've got that right now. Give me a call when you do!"
const RUNNING := "They're all doing well! It's $%d a day at the moment. Do you want me to carry on?"
const CARRY_ON := "Great, I'll see them in the morning!"
const CANCELLED := "Alright, I'll leave their food to you from now on. Don't forget, they get hungry!"
const STOPPED_TEXT := "Primrose couldn't take today's $%d, so she has stopped feeding the Pokémon at home."

const OLLY_CALL_ID := "silver_olly_care"
const OLLY_LOOK := {"speaker": "Olly", "character": "Olly", "clothes": "White", "pill_sprite": "1Olly_White", "colour": "aqua",
	"background": "BlurryTreeBackground"}
const OLLY_HELLO := "[NAME]!!! Ellie just told me EVERYTHING! She chased them over a FENCE! I can't believe I missed it for a bacon roll!"
const OLLY_FREE_IS_OVER := "Oh, while I've got you. My friend Primrose has been feeding your Pokémon at home for nothing since we got robbed. I feel a bit bad about it now we've all got our wallets back."
const OLLY_ASK := "It'd be $%d a day for all of their food. Shall I ask her to carry on?"
const OLLY_YES := "Brilliant, I'll tell her! She'll be so pleased, she loves them to bits."
const OLLY_NO := "No worries, I'll let her know! Just don't leave them too long, they'll be getting hungry again."
const OLLY_NOBODY_HOME := "Oh, while I've got you. My friend Primrose looks after people's Pokémon at home while they're away. She's brilliant with them."
const OLLY_BYE := "I'll send you her number. Give her a ring whenever you want to start or stop. Right, I've got a lake to fish! See ya!"

static var _food_prices: Dictionary = {}


static func mode() -> String:
	return str(GameState.progress.get(MODE_KEY, ""))


static func set_mode(new_mode: String) -> void:
	GameState.progress[MODE_KEY] = new_mode
	GameState.save_progress()


static func looks_after(species_key: String) -> bool:
	return mode() != "" and species_key in PokemonHome.home_pokemon()


# ---- the cost -------------------------------------------------------------------

## food name -> the lowest price any shop sells it for.
static func _prices() -> Dictionary:
	if _food_prices.is_empty():
		_collect(JSON.parse_string(FileAccess.get_file_as_string(SHOP_PATH)), "")
	return _food_prices


static func _collect(node: Variant, kind: String) -> void:
	if node is Array:
		for child in node:
			_collect(child, kind)
	elif node is Dictionary:
		var here: String = str(node.get("kind", kind))
		if here == "food" and node.has("name") and node.has("cost"):
			var food := str(node["name"])
			_food_prices[food] = minf(float(_food_prices.get(food, INF)), float(node["cost"]))
		for key in node:
			_collect(node[key], here)


## The cheapest way to feed `species_key` for a day, 0 for one that never gets hungry.
static func cost_of(species_key: String) -> float:
	var species := PokemonHome.species_of(species_key)
	var needs := PokemonCare.belly_rate(species_key) * HOURS_A_DAY * PokemonCare.belly_size(species_key)
	if needs <= 0.0:
		return 0.0
	var best := INF
	for food: String in _prices():
		var fill := PokemonPrefs.belly_fill(food)
		if fill > 0 and PokemonPrefs.likes_food(species, food):
			best = minf(best, needs / float(fill) * float(_prices()[food]))
	return best if best < INF else 0.0


static func daily_cost() -> int:
	var total := 0.0
	for id in PokemonHome.home_pokemon():
		total += cost_of(str(id))
	return maxi(ceili(total), 1)


# ---- the days -------------------------------------------------------------------

## Every morning, wherever the player woke up.
static func new_day() -> void:
	if mode() != PAID or PokemonHome.home_pokemon().is_empty():
		return
	var cost := daily_cost()
	if GameState.get_cash() >= cost:
		GameState.add_cash(-cost)
		return
	GameState.progress[STOPPED_KEY] = cost
	set_mode("")


## The one-off notice after she stops, "" when there is none.
static func take_stopped_notice() -> String:
	if not GameState.progress.has(STOPPED_KEY):
		return ""
	var cost := int(GameState.progress[STOPPED_KEY])
	GameState.progress.erase(STOPPED_KEY)
	GameState.save_progress()
	return STOPPED_TEXT % cost


# ---- on the phone ---------------------------------------------------------------

## Olly, once everyone has their money back: Primrose stops working for nothing.
static func olly_call() -> Dictionary:
	var call: Dictionary = OLLY_LOOK.duplicate()
	call["lines"] = [OLLY_HELLO]
	if mode() == FREE and not PokemonHome.home_pokemon().is_empty():
		call["lines"].append(OLLY_FREE_IS_OVER)
		call["lines"].append({"ask": OLLY_ASK % daily_cost(), "yes": _olly_yes, "no": _olly_no})
	else:
		call["lines"].append(OLLY_NOBODY_HOME)
	call["lines"].append(OLLY_BYE)
	return call


static func _olly_yes() -> Array:
	return [OLLY_YES] if _start()[0] != TOO_POOR % daily_cost() else _olly_no()


static func _olly_no() -> Array:
	PokemonAffection.credit_hours()
	PokemonCare.credit_hunger()
	set_mode("")
	return [OLLY_NO]


static func olly_call_played() -> void:
	if mode() == FREE:
		_olly_no()
	GameState.set_flag(NUMBER_FLAG)


static func call_lines() -> Array:
	if PokemonHome.home_pokemon().is_empty():
		return [HELLO, NOBODY_HOME]
	var cost := daily_cost()
	if mode() == PAID:
		return [HELLO, {"ask": RUNNING % cost, "yes": func() -> Array: return [CARRY_ON],
				"no": func() -> Array:
					PokemonCare.credit_hunger()
					set_mode("")
					return [CANCELLED]}]
	return [HELLO, {"ask": OFFER % cost, "yes": _start, "no": func() -> Array: return [NOT_STARTED]}]


static func _start() -> Array:
	var cost := daily_cost()
	if GameState.get_cash() < cost:
		return [TOO_POOR % cost]
	PokemonAffection.credit_hours()
	PokemonCare.credit_hunger()
	GameState.add_cash(-cost)
	set_mode(PAID)
	return [STARTED % cost]

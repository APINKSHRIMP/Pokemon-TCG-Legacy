class_name NeoRules
extends RefCounted
## THE NEO FORMAT. Once the player's cards are back (day 5), everyone in Port Silver plays one of two:
##   "neo"   Neo cards only: the four Neo sets, Southern Islands, VS and the later promos.
##   "neo+"  those, plus Team Rocket and the two Gym sets, less BANNED.
## Basic Energy from any set is always fine. Which one an opponent plays is read off their own deck.
## Restrictions blocks carry it as {"format": "neo"}; the message box shows it as the "Neo+" chip.

const NEO := "neo"
const NEO_PLUS := "neo+"
const NEO_SETS := ["neo1", "neo2", "neo3", "neo4", "si1", "vs1"]
const PLUS_SETS := ["base5", "gym1", "gym2"]
const PROMO_SET := "basep"
const FIRST_NEO_PROMO := 31
const BANNED := [
	"Here Comes Team Rocket!", "Rocket's Sneak Attack", "The Rocket's Trap", "Imposter Oak's Revenge",
	"No Removal Gym", "Chaos Gym", "Lt. Surge's Secret Plan",
]
const CHIP_TEXT := "Neo+"
const RULE_TEXT := {
	NEO: "Only cards from the Neo sets are allowed (basic Energy from any set is fine).",
	NEO_PLUS: "Only Neo, Team Rocket and Gym cards are allowed (basic Energy from any set is fine). These are banned: %s.",
}

## A deck counts as a Darkness or Metal deck when this share of its Pokémon are.
const ENERGY_GIFT_SHARE := 0.35
const ENERGY_GIFTS := {"Darkness": "neo1-104", "Metal": "neo1-19"}


## The restrictions an opponent on the current map plays by, given their own block and deck.
static func restrictions_for(own: Dictionary, deck: String) -> Dictionary:
	if own.has("format") or Travel.in_harbour() or (Travel.in_silver() and not SilverStory.reached("returned")):
		return own
	var rules := own.duplicate(true)
	rules["format"] = ExLeague.format() if ExLeague.here() else Goldridge.FORMAT if Goldridge.here() else format_of(deck)
	return rules


static func format_of(deck: String) -> String:
	for row in _entries(deck):
		if breaks(NEO, str(row["id"])):
			return NEO_PLUS
	return NEO


static func breaks(format: String, card_id: String) -> bool:
	var card := GameDataManager.card(card_id)
	if card.get("supertype", "") == "Energy" and "Basic" in card.get("subtypes", []):
		return false
	if format == Goldridge.FORMAT:
		return Goldridge.breaks(card_id)
	if format in ExLeague.FORMATS:
		return ExLeague.breaks(format, card_id)
	var set_id := card_id.get_slice("-", 0)
	if set_id in NEO_SETS or (set_id == PROMO_SET and int(card_id.get_slice("-", 1)) >= FIRST_NEO_PROMO):
		return false
	return format == NEO or set_id not in PLUS_SETS or str(card.get("name", "")) in BANNED


## What the message box shows for the format of wherever the player is.
static func chip_text() -> String:
	return ExLeague.CHIP_TEXT[ExLeague.format()] if ExLeague.here() else Goldridge.CHIP_TEXT if Goldridge.here() else CHIP_TEXT


static func rule_line(format: String) -> String:
	if format == Goldridge.FORMAT:
		return Goldridge.RULE_TEXT
	if format in ExLeague.FORMATS:
		return ExLeague.RULE_TEXT[format]
	return RULE_TEXT[format] % ", ".join(BANNED) if format == NEO_PLUS else RULE_TEXT[format]


## The Special Energy for a first win against a Darkness or Metal deck, "" for any other deck.
static func energy_gift(deck: String) -> String:
	var pokemon := 0
	var of_type := {}
	for row in _entries(deck):
		var card := GameDataManager.card(str(row["id"]))
		if not str(card.get("supertype", "")).begins_with("Pok"):
			continue
		pokemon += int(row["count"])
		for type in card.get("types", []):
			of_type[type] = int(of_type.get(type, 0)) + int(row["count"])
	for type: String in ENERGY_GIFTS:
		if pokemon > 0 and float(of_type.get(type, 0)) / pokemon >= ENERGY_GIFT_SHARE:
			return ENERGY_GIFTS[type]
	return ""


static func _entries(deck: String) -> Array:
	return DeckValidationHelper.load_deck_entries(AssetLookup.deck_path(deck))

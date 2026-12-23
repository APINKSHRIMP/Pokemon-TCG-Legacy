class_name ThemeDecks

# ============================================================
# THEME DECKS — the official boxed decks, as something the player can buy
# ============================================================
# Named "<set id>_<Deck Name>" (base1_Zap!), the same as the box art. The recipes live in
# NPC_and_Opponent_Data/Theme_Decks/<set display name>/<Deck Name>.json.
# ============================================================

const FOLDER := "res://NPC_and_Opponent_Data/Theme_Decks/"


static func set_of(id: String) -> String:
	return id.get_slice("_", 0)


static func deck_of(id: String) -> String:
	return id.substr(id.find("_") + 1)


static func recipe_path(id: String) -> String:
	return FOLDER + GameDataManager.set_display_name(set_of(id)) + "/" + deck_of(id) + ".json"


## Banks the cards and saves the deck into the player's deck list.
static func grant(id: String) -> void:
	GameState.grant_deck_file(recipe_path(id), deck_of(id))


## "3 Voltorb, 2 Pikachu, ...": Pokémon, then Trainers, then Energy.
static func contents_text(id: String) -> String:
	var deck = JSON.parse_string(FileAccess.get_file_as_string(recipe_path(id)))
	if not deck is Array:
		return ""
	var groups := {"Pokémon": PackedStringArray(), "Trainer": PackedStringArray(), "Energy": PackedStringArray()}
	for entry in deck:
		var card: Dictionary = GameDataManager.card(String(entry["id"]))
		var line := "%d %s" % [int(entry["count"]), String(card.get("name", entry["id"]))]
		groups[String(card.get("supertype", "Pokémon"))].append(line)
	return ", ".join(groups["Pokémon"] + groups["Trainer"] + groups["Energy"])

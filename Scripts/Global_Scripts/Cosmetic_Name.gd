class_name CosmeticName
extends RefCounted

## What a coin, costume or card sleeve is called on screen, worked out from its file name.

const COLOURS := ["red", "blue", "gold", "silver", "green", "black", "purple", "pink", "brown", "yellow", "orange", "white"]
## Words the file names squash together or misspell.
const WORDS := {
	"Hooh": "Ho-Oh", "Farfetchd": "Farfetch'd", "Sirfetchd": "Sirfetch'd", "Mrmime": "Mr. Mime",
	"Pokeball": "Poké Ball", "Trainerred": "Trainer Red", "Fluttermane": "Flutter Mane",
	"Roaringbolt": "Raging Bolt", "Roaringmoon": "Roaring Moon", "Chiyu": "Chi-Yu", "Rowlett": "Rowlet",
	"Yampa": "Yamper", "Pokemon": "Pokémon", "Poke": "Poké", "Pokemaniac": "Poké Maniac",
}
const SLEEVES := {
	"151_ETB": "Original 151", "Karp": "Magikarp", "Small_Fellas": "Small Fellas", "Rocket_Boss": "Team Rocket Boss",
	"Onions_Far": "Farfetch'd", "Onions_Far_G": "Galarian Farfetch'd", "Onions_Sir": "Sirfetch'd",
	"PikaPikachu_YE": "Yellow Pikachu", "PikaPikachu_BL": "Blue Pikachu", "PokeBalls": "Poké Balls",
	"Pokeball_1_1_Poke": "Poké Ball", "Pokeball_1_2_Great": "Great Ball", "Pokeball_1_3_Ultra": "Ultra Ball",
	"Pokeball_1_4_Master": "Master Ball", "Pokeball_R": "Rainbow Poké Ball", "Pokeball_Black": "Black Poké Ball",
	"Type_Red": "Fire Type", "Type_Blue": "Water Type", "Type_Green": "Grass Type",
}


## "Zz Gyarados Blue 2" -> "Rare Blue Gyarados Coin".
static func coin(raw: String) -> String:
	var words := raw.get_basename().trim_prefix("coin_").replace("_", " ").split(" ", false)
	var pieces: Array[String] = []
	if words[0] in ["Zz", "Zzz", "Zzzz"]:
		words.remove_at(0)
		pieces.append("Rare")
	if words[-1].is_valid_int():
		words.remove_at(words.size() - 1)
	if words.size() > 1 and words[-1].to_lower() in COLOURS:
		pieces.append(words[-1].capitalize())
		words.remove_at(words.size() - 1)
	for word in words:
		pieces.append(_word(word))
	pieces.append("Coin")
	return " ".join(pieces)


## "CoolTrainer_F2" -> "Cool Trainer".
static func costume(raw: String) -> String:
	var file := GameState.costume_path(raw).get_file().get_basename()
	var parts := (file if file != "" else raw.get_basename()).split("_", false)
	if parts.size() > 1 and parts[-1].left(1) in ["F", "M"] and parts[-1].length() <= 2:
		parts.remove_at(parts.size() - 1)
	var pieces: Array[String] = []
	for part in parts:
		for word in part.lstrip("0123456789").rstrip("0123456789").capitalize().split(" ", false):
			pieces.append(_word(word))
	return " ".join(pieces)


## "Van_Gogh_Eevee" -> "Van Gogh Eevee", "24_Pikachu" -> "Pikachu".
static func sleeve(raw: String) -> String:
	var name := raw.get_basename()
	if SLEEVES.has(name):
		return SLEEVES[name]
	var pieces: Array[String] = []
	for part in name.split("_", false):
		if not part.is_valid_int() and part != "ETB":
			pieces.append(_word(part))
	return " ".join(pieces)


static func _word(word: String) -> String:
	return WORDS.get(word, word.left(1).to_upper() + word.substr(1))

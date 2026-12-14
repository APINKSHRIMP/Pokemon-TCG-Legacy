class_name CreditsData
extends RefCounted

## Who made what: NPC_and_Opponent_Data/Credits.json, kept in step with Spreadsheets/credits.xlsx.
## The Credits screen lists its sections; the costume and sleeve previews name a single item's artist.

const PATH := "res://NPC_and_Opponent_Data/Credits.json"

static var _data: Dictionary = {}
static var _costume_artists: Dictionary = {}   # lower-cased costume name -> artist


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not (parsed is Dictionary):
			push_error("CreditsData: cannot read " + PATH)
			return {}
		_data = parsed
		for artist in _data["costumes"]:
			for costume in _data["costumes"][artist]:
				_costume_artists[String(costume).to_lower()] = String(artist)
	return _data


## The artist to credit for a costume, or "" when it needs no credit.
static func costume_artist(item_name: String) -> String:
	data()
	return _costume_artists.get(item_name.get_basename().to_lower(), "")


## The artist to credit for a sleeve, or "" when it needs no credit.
static func sleeve_artist(item_name: String) -> String:
	var prefixes: Dictionary = data().get("sleeve_prefixes", {})
	for prefix in prefixes:
		if item_name.begins_with(prefix):
			return prefixes[prefix]
	return ""

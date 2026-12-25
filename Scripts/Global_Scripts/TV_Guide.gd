class_name TVGuide
extends RefCounted
## What every TV shows (Map_Data/TV_Programmes.json): news, sport, adverts, weather and shows,
## picked by day, time and story. Channels take turns, so each press is something different.

const DATA_PATH := "res://Map_Data/TV_Programmes.json"
const CHANNEL_NAMES := {"news": "NEWS", "sport": "SPORT", "advert": "ADVERT", "weather": "WEATHER"}
const ORDER := ["news", "advert", "sport", "news", "show", "advert", "weather"]

static var _programmes: Array = []
static var _turn := 0
## Channel -> texts already shown in this time slot.
static var _shown := {}
static var _shown_slot := ""


static func next_line() -> String:
	var slot := "%d|%s" % [GameState.get_date(), GameState.get_time()]
	if slot != _shown_slot:
		_shown_slot = slot
		_shown.clear()
		_turn = 0
	for tries in ORDER.size():
		var channel: String = ORDER[_turn % ORDER.size()]
		_turn += 1
		var text := _pick(channel)
		if text != "":
			return "%s: %s" % [CHANNEL_NAMES[channel], text] if CHANNEL_NAMES.has(channel) else text
	return "There's nothing on."


static func _pick(channel: String) -> String:
	var on := _on_now(channel)
	if on.is_empty():
		return ""
	var seen: Array = _shown.get_or_add(channel, [])
	for text: String in on:
		if not seen.has(text):
			seen.append(text)
			return text
	seen.clear()
	seen.append(on[0])
	return on[0]


## Texts that fit right now. News and sport start with the latest story; the rest start
## somewhere different each day.
static func _on_now(channel: String) -> Array:
	if _programmes.is_empty():
		_programmes = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)).get("programmes", [])
	var day := GameState.get_date()
	var time := GameState.get_time().left(1)
	var out: Array = []
	for show: Dictionary in _programmes:
		if show.get("region", Travel.HARBOUR) != Travel.region():
			continue
		var days: Array = show.get("days", [])
		if show["channel"] != channel or (not days.is_empty() and (day < days[0] or day > days[1])):
			continue
		if show.has("times") and not time in show["times"]:
			continue
		if show.has("requires") and not MapManager.evaluate_condition(
				CharacterSchedule.to_condition(show["requires"])):
			continue
		out.append(show["text"])
	if channel in ["news", "sport"]:
		out.reverse()
	elif out.size() > 1:
		var shift := day % out.size()
		out = out.slice(shift) + out.slice(0, shift)
	return out

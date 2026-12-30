class_name SmallTalk
## EVERYDAY PEOPLE standing about in ones, twos and threes with something to say to whoever talks to them. No scene, nothing
## to watch: NPC_and_Opponent_Data/Small_Talk.json, a list of
##
##   id, map      region (Travel's, default harbour), days, times, requires, player as in Small_Scenes.json
##   people       name -> {at, facing, says}; strangers also a sprite and a colour, the three friends don't.
##                then  = said from the second time on;  after = a line in brackets once the talking is over
##
## A friend who already has a match to offer on that map stays where they are, and the group isn't there.

const FILE := "res://NPC_and_Opponent_Data/Small_Talk.json"

static var _all: Array = []


static func groups() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


static func join(map_name: String, day: int, time_of_day: String, cast: Dictionary) -> Dictionary:
	for group: Dictionary in groups():
		if group["map"] != map_name or not _is_out(group, day, time_of_day):
			continue
		var friends: Array = group["people"].keys().filter(func(who: String) -> bool: return PartyCutscene.LOOKS.has(who))
		if cast["opponents"].any(func(other: Dictionary) -> bool: return _first_name(other) in friends):
			continue
		cast["npcs"] = cast["npcs"].filter(func(other: Dictionary) -> bool: return not _first_name(other) in friends)
		for who: String in group["people"]:
			cast["npcs"].append(_entry(group["id"], who, group["people"][who]))
	return cast


static func _is_out(group: Dictionary, day: int, time_of_day: String) -> bool:
	if Travel.region() != group.get("region", Travel.HARBOUR):
		return false
	var second := SecondPlayer.is_active()
	if group.has("player") and int(group["player"]) != (2 if second else 1) or not second and not GameState.has_flag(GameState.INTRO_DONE_FLAG):
		return false
	return CharacterSchedule.days_match(group.get("days"), day) and CharacterSchedule.times_match(group.get("times"), time_of_day) \
			and MapManager.evaluate_condition(CharacterSchedule.to_condition(group.get("requires")))


static func _first_name(entry: Dictionary) -> String:
	return str(entry.get("name", "")).get_slice(" ", 0)


static func _entry(id: String, who: String, about: Dictionary) -> Dictionary:
	return {
		"name": "%s (%s)" % [who, id], "friendly_name": who,
		"sprite": about.get("sprite", PartyCutscene.LOOKS.get(who, "")),
		"message_colour": about.get("colour", PartyCutscene.COLOURS.get(who, "")),
		"position": {"x": about["at"][0], "y": about["at"][1]}, "pattern": "idle_" + str(about["facing"]),
		"meet_text": about["says"], "repeat_text": about.get("then", about["says"]), "after": about.get("after", ""),
	}

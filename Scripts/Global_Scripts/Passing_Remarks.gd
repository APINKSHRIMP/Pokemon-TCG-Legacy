class_name PassingRemarks
extends RefCounted
## Now and then somebody you have already met notices something about you (your follower,
## medals, cards, the time of day) instead of repeating themselves. Lines in
## Passing_Remarks.json.

const DATA_PATH := "res://NPC_and_Opponent_Data/Passing_Remarks.json"
const MAPS := ["Celeste_Harbour", "Cafe", "TownHall", "TownHall_Upstairs", "Verdant_Forest",
	"Gym_Plaza", "Gym_Challenge_Reception"]
## Sprites of story people and Pokémon ("1Ellie_Dress", "Elder", "Gym_Challenge_Koga").
const NOT_SPRITES := ["1", "Elder", "Gym_Challenge_", "Lapras"]
const ONE_IN := 3
const SAID_KEY := "remarks_said"
const SAID_KEPT := 40

static var _remarks: Array = []
## Who has made a remark in this time slot (each person makes one at most).
static var _spoke := {}
static var _slot := ""


## The remark `npc` makes right now, or "" for their usual line.
static func for_npc(npc: Node) -> String:
	var sprite := String(npc.sprite)
	if sprite == "" or not MapManager.get_map_data() in MAPS \
			or NOT_SPRITES.any(func(s: String) -> bool: return sprite.begins_with(s)):
		return ""
	var slot := "%d|%s" % [GameState.get_date(), GameState.get_time()]
	if slot != _slot:
		_slot = slot
		_spoke.clear()
	var who := String(npc.npc_name)
	if _spoke.has(who) or posmod(hash(who + slot), ONE_IN) != 0:
		return ""
	_spoke[who] = true
	return _pick()


static func _pick() -> String:
	if _remarks.is_empty():
		_remarks = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))["remarks"]
	var said: Array = GameState.progress.get(SAID_KEY, [])
	var order := _remarks.duplicate()
	order.shuffle()
	# Something about the player before small talk about the hour or the place.
	order.sort_custom(func(a, b) -> bool: return a.has("requires") and not b.has("requires"))
	for remark: Dictionary in order:
		if not _fits(remark):
			continue
		var fresh: Array = remark["lines"].filter(func(l: String) -> bool: return not float(l.hash()) in said)
		if fresh.is_empty():
			continue
		var text: String = fresh.pick_random()
		said.append(float(text.hash()))
		GameState.progress[SAID_KEY] = said.slice(-SAID_KEPT)
		GameState.save_progress()
		var follower := GameState.get_follower()
		return text.format({"pokemon": OverworldPokemonData.display_name(follower) if follower != "" else ""})
	return ""


static func _fits(remark: Dictionary) -> bool:
	if remark.has("maps") and not MapManager.get_map_data() in remark["maps"]:
		return false
	if remark.has("times") and not GameState.get_time().left(1) in remark["times"]:
		return false
	var days: Array = remark.get("days", [])
	if not days.is_empty() and (GameState.get_date() < days[0] or GameState.get_date() > days[1]):
		return false
	return not remark.has("requires") or MapManager.evaluate_condition(
			CharacterSchedule.to_condition(remark["requires"]))

class_name Chapter
extends RefCounted
## CHAPTERS -- chapter 1 (Celeste Harbour to the Gym Hero Challenge) closes for good the first
## time the player sets foot in Port Silver.
##
## What closes with it:
##   people        "chapter_1_only" in a Characters file's calendar (CharacterSchedule.cast_for)
##   doors         LOCKED_DOORS here (BaseMapScene._locked_door_text)
##   scenery       the SS Anne (Celeste_Harbour.gd), the four plaza stalls (Gym_Plaza.gd)
##   packs         MOVED_PACKS go on sale at the Card Mart (Pack_Purchase_Script.gd)

const TWO_FLAG := "port_silver_reached"

const LOCKED_DOORS := {
	"Rocket_Mart": "Huh, a sign saying \"CLOSED PERMENENTLY. LONG LIVE TEAM ROCKET.\" spelled very poorly is on the door.",
	"Gym_Challenge_Reception": "The hall is shut, there are no events on at the moment!",
}
const MOVED_PACKS := ["base5", "gym1", "gym2"]


static func two_started() -> bool:
	return GameState.has_flag(TWO_FLAG)


static func begin_two() -> void:
	if two_started():
		return
	var unlocked: Array = GameState.progress.get("packs_unlocked", [])
	for set_id: String in MOVED_PACKS:
		if not set_id in unlocked:
			unlocked.append(set_id)
	GameState.progress["packs_unlocked"] = unlocked
	GameState.set_flag(TWO_FLAG)


static func locked_door_text(target_map: String) -> String:
	return LOCKED_DOORS.get(target_map, "") if two_started() else ""

class_name ColdWaterCall
extends RefCounted

## Olly's call about the ice floes, on the day after the travel pass call: it puts the cold
## water permit on the FISH shelf. The slot it rings in is rolled when that day starts.

const CALL_ID := "cold_water_olly"
const PERMIT := "Cold_Water_Fishing_Permit"
const ANNOUNCED_FLAG := "cold_water_announced"
## {"date": the day it rings, "slot": the earliest TIMES entry it rings in}
const PLAN_KEY := "cold_water_call"
const TIMES := ["Morning", "Afternoon", "Evening"]
const MAPS := ["Celeste_Harbour", "Verdant_Forest", "Gym_Plaza"]


static func reminder_due() -> String:
	if GameState.has_flag(ANNOUNCED_FLAG) or GymChampionCutscene.stage() != GymChampionCutscene.STAGE_DONE:
		return ""
	var plan: Dictionary = GameState.progress.get(PLAN_KEY, {})
	if plan.is_empty():
		plan = {"date": GameState.get_date() + 1, "slot": randi() % TIMES.size()}
		GameState.progress[PLAN_KEY] = plan
	var slot := TIMES.find(GameState.get_time())
	var due := GameState.get_date() > int(plan["date"]) \
			or (GameState.get_date() == int(plan["date"]) and slot >= int(plan["slot"]))
	return CALL_ID if due and slot >= 0 and MapManager.get_map_data() in MAPS else ""


static func is_reminder(call_id: String) -> bool:
	return call_id == CALL_ID


static func reminder_played(_call_id: String) -> void:
	announce()


static func announce() -> void:
	GameState.set_flag(ANNOUNCED_FLAG)
	GameState.progress.erase(PLAN_KEY)


## The call with its permit reveal spliced in, for PhoneCall.play_call.
static func build_config() -> Dictionary:
	return FishShopCalls.with_reveal(PhoneCall.load_call_data(CALL_ID), {
		"reveal_text": FishShopDialogue.UNLOCK_NOTICE % FishingRods.label(PERMIT),
		"reveal_image": FishShopDialogue.item_image(PERMIT),
		"on_shown": announce,
	})

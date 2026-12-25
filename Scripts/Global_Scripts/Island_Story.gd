class_name IslandStory
extends RefCounted
## SOUTHERN ISLAND -- the Kahuna Challenge. Sign up at the kiosk (npc_type kahuna_kiosk), beat the
## three Kahunas, and the card hut opens its box of Southern Islands packs. Every match on the island
## then pays Kahuna Points (League.ISLAND).
##
## Ellie is always there. Olly fishes with you both on your second day there, and is back with a deck
## the next day you come after that; beaten, he goes home for good.

const MAPS := "Southern_Island"
const KIOSK := "kahuna_kiosk"
const ENTERED_FLAG := "kahuna_challenge_entered"
const CROWNED_FLAG := "kahuna_challenge_complete"
const MET_ELLIE_FLAG := "island_ellie_met"
const FISHED_FLAG := "island_fished"
## Up while he is on the pier: fishing, then wanting a match.
const OLLY_FISHING_FLAG := "island_olly_fishing"
const OLLY_MATCH_FLAG := "island_olly_match"
const DAYS_KEY := "island_days"
const LAST_DAY_KEY := "island_last_day"
const KAHUNAS := ["Kahuna Nanu", "Kahuna Hapu", "Kahuna Olivia"]
const FISHING_NEAR := 72.0

const KIOSK_MEET := [
	"Alola! No, hang on, that's a different island. Hello! Welcome to the Kahuna Challenge!",
	"There are three Kahunas. Nanu's down on the shore, Hapu's up in the jungle and Olivia's over in the hills. It's best of three against each of them.",
	"Once you're signed up, every match you play on the island earns you Kahuna Points. You get a few for beating an islander, and a LOT for beating a Kahuna.",
]
const KIOSK_ASK := "It's free to enter. They said I could charge for it, but then I'd have to count the money. Would you like to sign up?"
const KIOSK_THANKS := [
	"Done! I've written your name on my hand, so I can't wash it until you've finished.",
	"You can spend your Kahuna Points next door with Leilani. She's only got three things, but they're three really good things.",
]
const KIOSK_REPEAT := {
	0: "Nanu's on the shore, Hapu's in the jungle and Olivia's in the hills. Start with whichever walk looks the shortest. I would.",
	1: "One down, two to go! I felt the whole island go \"ooh\".",
	2: "TWO?! There's only one of them left. Don't tell them I said this, but they've been practising.",
}
const KIOSK_CROWNED := [
	"All three Kahunas! Do you know how many people have done that this year? Two! And the other one was your friend with the ponytail, and she told me about it for an hour.",
	"There's no trophy, but there IS a box. Kailani in the card hut has been guarding it all season. Go and see her, she'll sell you Southern Islands packs now.",
	"And I can finally wash my hand.",
]
const KIOSK_AFTER := "Our champion! Well, one of them. The islanders and the Kahunas are always up for another match, and they still pay points."


static func on_island() -> bool:
	return MapManager.get_map_data().begins_with(MAPS)


static func entered() -> bool:
	return GameState.has_flag(ENTERED_FLAG)


static func kahunas_beaten() -> int:
	return KAHUNAS.filter(func(who: String) -> bool: return GameState.has_beaten_opponent(who)).size()


## Before the map's people are picked: a new day here moves Olly on.
static func note_day(map_name: String) -> void:
	if not map_name.begins_with(MAPS):
		return
	var today := GameState.get_date()
	if int(GameState.progress.get(LAST_DAY_KEY, 0)) == today:
		return
	var days := int(GameState.progress.get(DAYS_KEY, 0)) + 1
	GameState.progress[LAST_DAY_KEY] = today
	GameState.progress[DAYS_KEY] = days
	var fished := GameState.has_flag(FISHED_FLAG)
	GameState.progress[OLLY_FISHING_FLAG] = days >= 2 and not fished
	GameState.progress[OLLY_MATCH_FLAG] = fished
	GameState.save_progress()


static func begin_on(map: BaseMapScene) -> void:
	if map.get_map_data_name() != MAPS or SecondPlayer.is_active():
		return
	if not GameState.has_flag(MET_ELLIE_FLAG):
		IslandCutscene.start(map, "arrive")
	elif GameState.has_flag(OLLY_FISHING_FLAG) and not GameState.has_flag(FISHED_FLAG) \
			and GameState.get_time() in ["Morning", "Afternoon", "Evening"]:
		SceneTrigger.wait_at(map, "Fishing_Player", FISHING_NEAR, IslandCutscene.start.bind(map, "fishing"))


static func kiosk_steps(seen: bool) -> Array:
	if not entered():
		return ([] if seen else SilverServices._said(KIOSK_MEET)) + [{"text": KIOSK_ASK, "ask": true}]
	var beaten := kahunas_beaten()
	if beaten < KAHUNAS.size():
		return [{"text": KIOSK_REPEAT[beaten]}]
	if GameState.has_flag(CROWNED_FLAG):
		return [{"text": KIOSK_AFTER}]
	GameState.set_flag(CROWNED_FLAG)
	return SilverServices._said(KIOSK_CROWNED)


static func sign_up() -> void:
	GameState.set_flag(ENTERED_FLAG)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager._run_npc_steps(SilverServices._said(KIOSK_THANKS), 0)

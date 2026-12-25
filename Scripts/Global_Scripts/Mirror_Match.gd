class_name MirrorMatch
## THE MIRROR: a room on the hotel's third floor that is only there at Bedtime, for somebody carrying Morty's
## cracked hand mirror. The reflection in it plays the player's own deck, coin, sleeve, costume and name.

const OPPONENT := "The Mirror"
const ROOM := "Port_Silver_Mirror_Room"
const ITEM := "Cracked_Mirror"
const LABEL := "Cracked Hand Mirror"
## "won" / "lost" for the moment after the match, then gone.
const RESULT_KEY := "mirror_result"
const MET_FLAG := "mirror_met"
## The grey is off it: an ordinary mirror from now on.
const MENDED_FLAG := "mirror_mended"


static func door_is_there() -> bool:
	return GameState.has_item(ITEM) and GameState.get_time() == "Bedtime"


static func is_mended() -> bool:
	return GameState.has_flag(MENDED_FLAG)


## start_forced_battle's overrides: the player, exactly as they are now.
static func as_you_are() -> Dictionary:
	GameState.pick_up_a_playable_deck()
	var me := GameState.current_data()
	return {
		"sprite": str(me.get("sprite", "")), "deck": str(me.get("deck", "")), "sleeve": str(me.get("sleeve", "")),
		"coin_reward": str(me.get("coin", "")), "result_key": RESULT_KEY, "no_time_advance": true,
	}

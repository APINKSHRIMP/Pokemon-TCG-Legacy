class_name TournamentDesk
extends RefCounted
## WHERE A TOURNAMENT IS ENTERED: the person who takes the fee, checks the deck and locks it in
## (Tournament.gd). One npc_type per desk; MapManager runs steps(), and accept() on a Yes.

const DESKS := {"gym_registrar": "gym", "neo_desk": "neo"}

const TEXT := {
	"gym": {
		"not_yet": [
			"Welcome! Are you here to enter the Gym Hero Challenge? Before I can take your entrance fee I'll need to see your Medal of Elders.",
			"Only trainers who have defeated all 3 Card Elders at the Celeste Harbour Town Hall may enter. Come back once you've earned it!",
		],
		"pitch": [
			"Welcome! Are you here to enter the Gym Hero Challenge? May I see your Medal of Elders please?",
			"Wonderful, that's all in order! The entrance fee is $100, paid in full up front. Winning will grant you a large cash prize, free travel on any Bakushin transport service and a unique coin!",
			"You may only use one deck for the whole challenge, so once it's registered it's locked in. You can lose as many times as you like, but you must beat all 8 Gym Leaders with that same deck.",
			"The first 7 can be fought in any order. Giovanni will only see you once the others are beaten.",
		],
		"ask": "Would you like to register \"%s\" and enter the Gym Hero Challenge for $100?",
		"thanks": "Thank you, \"%s\" is locked in and you're all registered! Security will let you through to the hall whenever you're ready. Good luck!!",
		"thanks_early": "Thank you, \"%s\" is locked in and you're all registered! The leaders sit down on day 13 and security will let you through to the hall from then. Good luck!!",
		"champion": "Oh my goodness, it's the champion! I was the one who registered you! I've told everybody!",
	},
	"neo": {
		"not_yet": [
			"Hello, and welcome to the Neo Gym Tournament! It's for Neo League players only, so you'll need to register at the Town Hall first.",
			"It's just over the road. Tell them I sent you! They won't do anything about it, but it's nice to be mentioned.",
		],
		"pitch": [
			"Hello, and welcome to the Neo Gym Tournament! Have you come all the way from the Gym Hero Challenge? We watched every minute of it in here.",
			"It went so well that they've let us have one of our own. Eight Gym Leaders from Johto, and Clair at the end of it. It's $200 to enter.",
			"It's one deck for the whole tournament, locked in from the moment I stamp it. Lose as often as you like, but all 8 have to be beaten with that same deck.",
			"You can play the first 7 in any order. Clair says she'll come out when there's somebody worth coming out for.",
		],
		"ask": "Would you like to register \"%s\" and enter the Neo Gym Tournament for $200?",
		"thanks": "\"%s\" is stamped and locked in! The hall's just through there. Good luck, we're all rooting for you!",
		"thanks_early": "\"%s\" is stamped and locked in! The leaders get here on day 10, so come back then and go straight through. Good luck!",
		"champion": "It's you! The Neo champion! I kept the stamp. I'm having it framed.",
	},
}
const BANNED := "I'm sorry, I can't register \"%s\". Take another look at it and come back to me when it follows the rules."
const SAME_DECK := "You're registered with \"%s\". If you ever want to use a different deck, choose it first and then come and see me. It's $%d to change, and you'd have to start again from the first leader."
const CHANGE_ASK := "You're registered with \"%s\". Would you like to change to \"%s\" for $%d? Every leader you've beaten will need to be beaten again."
const CHANGED := "All done, \"%s\" is locked in now. That's a clean slate, so every leader is waiting for you again. Good luck!!"


static func _may_enter(id: String) -> bool:
	return GameState.has_item(GameState.MEDAL_OF_ELDERS_ITEM) if id == "gym" else GameState.league_active()


## Is there a fee to pay here (the cash chip)?
static func takes_money(npc_type: String) -> bool:
	var id: String = DESKS[npc_type]
	return _may_enter(id) and not Tournament.is_won(id)


static func steps(npc_type: String) -> Array:
	var id: String = DESKS[npc_type]
	var text: Dictionary = TEXT[id]
	var fee := int(Tournament.INFO[id]["change_fee"])
	if Tournament.is_won(id):
		return [{"text": text["champion"]}]
	if Tournament.is_registered(id):
		if Tournament.current_deck_is_locked(id):
			return [{"text": SAME_DECK % [Tournament.locked_deck_name(id), fee]}]
		return [{"text": CHANGE_ASK % [Tournament.locked_deck_name(id), Tournament.current_deck_name(), fee], "ask": true}]
	if not _may_enter(id):
		return text["not_yet"].map(func(line: String) -> Dictionary: return {"text": line})
	return text["pitch"].map(func(line: String) -> Dictionary: return {"text": line}) \
			+ [{"text": text["ask"] % Tournament.current_deck_name(), "ask": true}]


## Yes: check the deck, take the fee and lock it in. The gym's reception also walks its guard away from
## the hall door while the thank-you is up.
static func accept(npc_type: String) -> void:
	var id: String = DESKS[npc_type]
	var info: Dictionary = Tournament.INFO[id]
	var changing := Tournament.is_registered(id)
	var fee := int(info["change_fee" if changing else "fee"])
	if GameState.get_cash() < fee:
		MapManager._show_message_with_ok(MapManager.REGISTRAR_BROKE_MSG)
		return
	var deck := Tournament.current_deck_name()
	var check := Tournament.check_current_deck(id)
	if not check["passed"]:
		MapManager.show_message_then(BANNED % deck, MapManager._handle_deck_validation_failure.bind(check))
		return
	GameState.add_cash(-fee)
	Tournament.lock_current_deck(id)
	if changing:
		MapManager._show_message_with_ok(CHANGED % deck)
		return
	var scene := MapManager.get_tree().current_scene
	if scene != null and scene.has_method("refresh_hall_access"):
		scene.refresh_hall_access()
	MapManager._show_message_with_ok(TEXT[id]["thanks" if Tournament.has_started(id) else "thanks_early"] % deck)

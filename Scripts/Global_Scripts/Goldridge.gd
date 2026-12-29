class_name Goldridge
extends RefCounted
## GOLDRIDGE (chapter 2.5) -- what the bottom and the top of the mountain share: when the train starts running, which doors are
## still shut, the cable car, the e-Card desk, and the rule that every table's reader only takes e-Cards.
## Its scenes are GoldDays.SCENES.

const INVITED_FLAG := "gold_invited"
const CALL_ID := "gold_launch_call"
const HARBOUR := "Goldridge_Harbour"
const RIDGE := "Goldridge_Ridge"
const INN := "Goldridge_Inn"
const INN_ROOM := "Goldridge_Inn_Room"
const ARENA := "Goldridge_Arena"
const SHOP := "Goldridge_Card_Shop"
const AQUARIUM := "Goldridge_Aquarium"
const TUNNEL := "Goldridge_Aquarium_Tunnel"
const MINE := "Goldridge_Mine"

const CABLE := "cable_car"
const REGISTRAR := "gold_registrar"
const SERVICES := [CABLE, REGISTRAR]
const CABLE_MARKER := "Cable_Arrival"
const CABIN_MARKER := "Cable_Cabin"
## The first ride has all the time in the world. After that it costs nothing.
const CABLE_HOURS := 0.25

const SHOP_SHUT := "There's a sign on the door. \"PACKS TOMORROW. The queue starts here. No pickaxes.\""
const AQUARIUM_SHUT := "There's a sign on the door. \"OPENING ON DAY 3. The fish are still practising.\""
const ARENA_SHUT := "It's all ladders and cables in there. Somebody's shouting \"Who's got the big screwdriver?\""
const ARENA_BETWEEN := "It's locked. There's a note. \"THE CONFETTI IS BEING COUNTED. PLEASE COME BACK FOR THE CHAMPIONSHIP.\""
const ARENA_NOT_IN := "It's players only. Xenia's stood just out here with the list."
const ARENA_NIGHT := "It's shut for the night. The championship starts again in the morning."
const ARENA_AFTER := "It's locked. Somebody's left a sign on the door. \"THANK YOU FOR COMING. WHOSE CUSHION IS THIS?\""
const MINE_SHUT := "There's a chain across, and a sign. \"MINE CLOSED FOR A TIDY. Open from day 6. Yes, we know it's a mine.\""
const ROOM_SHUT := "I should find the others first. I don't even know which bunk's mine."
const TUNNEL_SHUT := "The big tank's shut for a bit. There's a sign with a picture of a Lapras and the word \"SOON\"."

const CABLE_NOT_YET := "They're polishing the seats. Go and find your friends first. One of them's been stood down there since nine, with biscuits."
const REGISTRAR_MEET := [
	"Welcome to the e-Card League! Sorry, I've got to read this off the card. \"Every match in Goldridge goes through a reader, and the reader never forgets.\" That sounds worse than it is.",
	"Win, and it gives you E-Points. You can spend them with Isambard, just over there. Lose, and it makes a little noise. We've asked for the noise to be changed.",
]
const REGISTRAR_NOTICE := "You've joined the e-Card League!\nWin matches in Goldridge to earn E-Points."
const REGISTRAR_REPEAT := "You've won %d E-Points in all, so far! It's just gone \"ping\". That's the nice noise."
const CUP_SHORT := "The Championship's for anybody with %d E-Points. You're %d short. That's only a couple of days, if you skip lunch. Don't skip lunch."
const CUP_ASK := "You've got the points! I can put you in the Championship with the deck you're using now, \"%s\". The reader takes a copy, so that's the one you'll play with. Shall I?"
const CUP_LATER := "Take your time. I'm here all day. I live quite near."
const CUP_BAD_DECK := "The reader's gone red. It says: \"%s\""
const CUP_NOTICE := "You're in the e-Card Championship!\nIt's in the arena from day 9. Go in any time before night."
const CUP_IN := "You're number 1 of 64! That isn't a prediction, it's just the order they came in. It's in the arena, from day 9."
const CUP_WON := "You WON! I put your name in the computer and it played a little tune. I didn't know that it could do that."
const REGISTRAR_EARLY := "The readers get switched on after the launch. If you touch one now it just says \"PLEASE STOP\"."

const FORMAT := "ecard"
const SETS := ["ecard1", "ecard2", "ecard3"]
const FOSSIL := "base3-62"
const CHIP_TEXT := "e-Cards"
const RULE_TEXT := "The reader only takes cards with a strip: Expedition, Aquapolis and Skyridge (basic Energy from any set is fine)."


static func here() -> bool:
	return Travel.region() == Travel.GOLD


static func is_open() -> bool:
	return GameState.has_flag(INVITED_FLAG) and Travel.is_built(HARBOUR)


## Alexander rings the morning after the dinner where he tells everybody, or later.
static func call_due() -> bool:
	return Travel.in_silver() and SilverDays.seen("dinner_silph") and not GameState.has_flag(INVITED_FLAG) \
			and str(GameState.progress.get(SilverDays.SLOT_KEY, "")).to_int() < GameState.get_date() and Travel.is_built(HARBOUR)


## Nobody battles until the player has an e-Card deck.
static func no_opponents() -> bool:
	return here() and not GoldDays.seen("inn")


static func breaks(card_id: String) -> bool:
	return card_id.get_slice("-", 0) not in SETS and card_id != FOSSIL


## Why a door here won't open just now ("" = it does).
static func blocked_text(from_map: String, to_map: String) -> String:
	if not here():
		return ""
	match to_map:
		SHOP:
			return "" if GoldDays.seen("launch") else SHOP_SHUT
		AQUARIUM:
			return "" if GameState.get_date() >= 3 or from_map == TUNNEL else AQUARIUM_SHUT
		TUNNEL:
			return "" if GoldDays.seen("aquarium") else TUNNEL_SHUT
		MINE:
			return "" if GameState.get_date() >= 6 else MINE_SHUT
		ARENA:
			return _arena_text()
		INN_ROOM:
			return "" if GoldDays.seen("inn") else ROOM_SHUT
	return ""


static func _arena_text() -> String:
	if SecondPlayer.is_active():
		return ARENA_AFTER
	if GoldDays.is_due("launch") or GoldCup.is_on():
		return ""
	if not GoldDays.seen("launch"):
		return ARENA_SHUT
	if GoldCup.is_won():
		return ARENA_AFTER
	if not GoldDays.seen("announce") or GameState.get_date() < GoldCup.FIRST_DAY:
		return ARENA_BETWEEN
	return ARENA_NIGHT if GoldCup.has_entered() else ARENA_NOT_IN


# ============================================================
# WHO TO TALK TO
# ============================================================

static func steps(npc: Node, seen: bool) -> Array:
	if npc.npc_type == CABLE:
		if cable_refusal() != "":
			return [{"text": cable_refusal()}]
		return [{"text": npc.repeat_text if seen and npc.repeat_text != "" else npc.meet_text}]
	if GameState.has_flag(League.GOLD_FLAG):
		return _cup_steps() if GoldDays.seen("announce") else [{"text": REGISTRAR_REPEAT % GameState.league_xp(League.GOLD)}]
	if not GoldDays.seen("launch"):
		return [{"text": REGISTRAR_EARLY}]
	return REGISTRAR_MEET.map(func(text: String) -> Dictionary: return {"text": text}) + [{"do": _join}]


static func _cup_steps() -> Array:
	var points := GameState.league_xp(League.GOLD)
	if SecondPlayer.is_active():
		return [{"text": REGISTRAR_REPEAT % points}]
	if GoldCup.is_won():
		return [{"text": CUP_WON}]
	if GoldCup.has_entered():
		return [{"text": CUP_IN}]
	if points < GoldCup.ENTRY_POINTS:
		return [{"text": REGISTRAR_REPEAT % points}, {"text": CUP_SHORT % [GoldCup.ENTRY_POINTS, GoldCup.ENTRY_POINTS - points]}]
	return [{"do": _ask_cup}]


static func _ask_cup() -> void:
	MapManager.show_cutscene_choice(CUP_ASK % Tournament.current_deck_name(), {}, _enter_cup,
			func() -> void: MapManager._run_npc_steps.call_deferred([{"text": CUP_LATER}], 0))


static func _enter_cup() -> void:
	var problem := GoldCup.enter()
	if problem != "":
		MapManager._run_npc_steps.call_deferred([{"text": CUP_BAD_DECK % problem}], 0)
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager.show_big_notice(CUP_NOTICE, func() -> void: MapManager._end_or_next_step([], 0))


static func _join() -> void:
	GameState.set_flag(League.GOLD_FLAG)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager.show_big_notice(REGISTRAR_NOTICE, func() -> void: MapManager._end_or_next_step([], 0))


# ============================================================
# THE CABLE CAR (Cable_Car.gd)
# ============================================================

## Why nobody gets into the cabin yet, "" when they do.
static func cable_refusal() -> String:
	return "" if GoldDays.seen("ridge") else CABLE_NOT_YET


## Whoever runs this station, from where they stand.
static func operator_says(text: String) -> void:
	for npc: Node in MapManager.get_tree().get_nodes_in_group("npcs"):
		if npc.npc_type == CABLE:
			var who := CharacterSchedule.merge_constants({}, "npcs", npc.npc_name)
			MapManager.show_cutscene_message(text, {"name": who["friendly_name"], "sprite": who["sprite"],
					"colour": who["message_colour"], "node": npc}, func() -> void: MapManager.end_cutscene_message())
			return


static func other_level() -> String:
	return HARBOUR if MapManager.get_map_data() == RIDGE else RIDGE


static func ride(level: String, quick: bool = false) -> void:
	var leaves := GameState.clock_hours()
	var hours := 0.0 if quick else CABLE_HOURS
	TravelCrossing.climb(MapManager.get_map_data(), level)
	if not quick:
		Travel.pass_hours(hours, Travel.GOLD)
	Travel.leave_for(level, CABLE_MARKER, TravelCrossing.CABLE, leaves, hours, quick)


# ============================================================
# WHAT'S ON THE SHELVES
# ============================================================

static func packs_in_stock() -> Array:
	var stock := ["ecard1"]
	if GameState.get_date() >= 4:
		stock.append("ecard2")
	if GoldDays.seen("giovanni"):
		stock.append("ecard3")
	return stock

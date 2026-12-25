class_name Tournament
extends RefCounted

## TOURNAMENTS -- one locked deck against a hall of leaders (the Gym Hero Challenge in Celeste Harbour, the
## Neo Gym Tournament in Port Silver).
##
## THE DECK LOCK. The desk takes a copy of the current deck when the player registers. Every leader is
## fought with that copy, whatever happens to the deck afterwards. Swapping it costs `change_fee` and puts
## every leader back to unbeaten FOR THE RUN; first-win rewards are still paid once per save.
##
## THE HALL. The leaders can be beaten in any order, each once per run, and the boss only once the rest have
## fallen. Every time the player walks in or finishes a match, 1-3 leaders are busy with somebody else --
## a hopeful, or one of the trio -- but one unbeaten leader is always free.
##
## THE TRIO. Olly, Ellie and Alexander are in it too. Each remembers who they have beaten, who beat them and
## how often they started again, and talks about it (TRIO_LINES). A match they were seen playing is decided
## the next time the hall is rolled.
##
## State: progress["tournaments"][id] = {deck_name, cards, beaten, hall: {busy: {leader: who}}, trio: {who: {...}}}

const STATE_KEY := "tournaments"

const INFO := {
	"gym": {
		"map": "Gym_Challenge_Hall",
		"title": "Gym Hero Challenge",
		"prefix": "Gym Challenge ",
		"leaders": ["Gym Challenge Brock", "Gym Challenge Misty", "Gym Challenge Lt. Surge", "Gym Challenge Erika",
			"Gym Challenge Koga", "Gym Challenge Sabrina", "Gym Challenge Blaine"],
		"boss": "Gym Challenge Giovanni",
		"entry_flag": "gym_challenge_entered",
		"won_flag": "gym_challenge_complete",
		"starts": 13,
		"fee": 100,
		"change_fee": 50,
	},
	"neo": {
		"map": "Neo_Tournament_Hall",
		"title": "Neo Gym Tournament",
		"prefix": "Neo Challenge ",
		"leaders": ["Neo Challenge Falkner", "Neo Challenge Bugsy", "Neo Challenge Whitney", "Neo Challenge Morty",
			"Neo Challenge Chuck", "Neo Challenge Jasmine", "Neo Challenge Pryce"],
		"boss": "Neo Challenge Clair",
		"entry_flag": "neo_tournament_entered",
		"won_flag": "neo_tournament_complete",
		"prize_set": "vs1",
		"starts": 10,
		"fee": 200,
		"change_fee": 50,
	},
}

## Leader's position -> the chair across the table.
const CHALLENGER_OFFSET := Vector2(0, 42)
const PLAYER_CLEARANCE := 18.0
const MIN_BUSY := 1
const MAX_BUSY := 3
const TRIO_CHANCE := 0.45
const TRIO_WIN_CHANCE := 0.7
## One of the trio may be losing to the boss while the player has beaten this many.
const TRIO_BOSS_FROM := 4
const TRIO_BOSS_TO := 6
const TRIO_BOSS_CHANCE := 0.4

const TRIO := ["Olly", "Ellie", "Alexander"]
const HOPEFUL_PREFIX := "Elder Challenger "
const HOPEFUL_COUNT := 10
const HOPEFUL_LINES := [
	["I registered with my best deck. I've just remembered it's my best deck for looking at.", "It's very shiny, though."],
	["Don't talk to me. If I look away, I'll forget what I'm holding.", "It was an Energy card. Phew."],
	["My mum's in the stands. Smile and look like I'm winning.", "Is she still waving?"],
	["This is my third go. I'm getting very good at losing slowly.", "I lasted eleven turns last time."],
	["I can still win this. I just need four heads in a row and a small miracle.", "Three heads. That's nearly four."],
	["I changed my deck this morning. I miss my old deck.", "It cost me fifty dollars to learn that."],
	["Shh. This is the bit where I pretend to have a plan.", "I think they bought it."],
	["One Prize card left each! I may be sick!", "I'm fine. I'm fine. I'm not fine."],
]


# ── state ─────────────────────────────────────────────────────────────────────

static func _state(id: String) -> Dictionary:
	var all: Dictionary = GameState.progress.get(STATE_KEY, {})
	if not all.has(id):
		all[id] = {"deck_name": "", "cards": [], "beaten": [], "hall": {}, "trio": {}}
	GameState.progress[STATE_KEY] = all
	return all[id]


static func everyone(id: String) -> Array:
	return (INFO[id]["leaders"] as Array) + [INFO[id]["boss"]]


## The tournament this opponent belongs to, "" for anybody else.
static func of_opponent(opponent_name: String) -> String:
	for id: String in INFO:
		if opponent_name in everyone(id):
			return id
	return ""


## The tournament held on this map, "" for any other map.
static func of_map(map_name: String) -> String:
	for id: String in INFO:
		if INFO[id]["map"] == map_name:
			return id
	return ""


## Does every leader have a deck to play, and do the prize packs exist?
static func is_ready(id: String) -> bool:
	if INFO[id].has("prize_set") and GameDataManager.set_cards(str(INFO[id]["prize_set"])).is_empty():
		return false
	return everyone(id).all(func(leader: String) -> bool:
		return AssetLookup.deck_path(str(CharacterSchedule.merge_constants({}, "opponents", leader).get("deck", ""))) != "")


static func is_won(id: String) -> bool:
	return GameState.has_flag(str(INFO[id]["won_flag"]))


static func has_started(id: String) -> bool:
	return GameState.get_date() >= int(INFO[id]["starts"])


static func is_registered(id: String) -> bool:
	return GameState.has_flag(str(INFO[id]["entry_flag"]))


static func has_beaten(id: String, leader: String) -> bool:
	return leader in _state(id)["beaten"]


static func beaten_count(id: String) -> int:
	return (_state(id)["beaten"] as Array).size()


static func only_boss_left(id: String) -> bool:
	for leader in INFO[id]["leaders"]:
		if not has_beaten(id, leader):
			return false
	return true


## Every finished match comes through here (GameState.record_opponent_result).
static func note_result(opponent_name: String, won: bool) -> void:
	var id := of_opponent(opponent_name)
	if id != "" and won and not has_beaten(id, opponent_name):
		(_state(id)["beaten"] as Array).append(opponent_name)


# ── the locked deck ───────────────────────────────────────────────────────────

## The locked cards [{id, count}] a match against this opponent is played with, [] for a normal match.
static func locked_cards_for(opponent_name: String) -> Array:
	if GoldCup.is_playing():
		return GoldCup.cards()
	var id := of_opponent(opponent_name)
	return [] if id == "" else _state(id)["cards"]


static func locked_deck_name(id: String) -> String:
	if GoldCup.is_playing():
		return GoldCup.deck_name()
	return str(_state(id)["deck_name"])


static func current_deck_name() -> String:
	return String(GameState.current_data().get("deck", ""))


static func current_deck_path() -> String:
	return GameState.PLAYER_DECKS_FOLDER + current_deck_name() + ".json"


static func _tally(cards: Array) -> Dictionary:
	var out := {}
	for c in cards:
		out[str(c["id"])] = int(out.get(str(c["id"]), 0)) + int(c["count"])
	return out


## Is the deck the player is carrying card for card the one that is locked in?
static func current_deck_is_locked(id: String) -> bool:
	return _tally(DeckValidationHelper.load_deck_entries(current_deck_path())) == _tally(_state(id)["cards"])


## DeckValidationHelper.validate for the tournament's own rules (the boss's restrictions in the hall's file).
static func check_current_deck(id: String) -> Dictionary:
	var doc := CharacterSchedule.load_map(str(INFO[id]["map"]))
	var boss: Dictionary = (doc.get("opponents", {}) as Dictionary).get(INFO[id]["boss"], {})
	var result := DeckValidationHelper.validate(current_deck_path(), boss.get("restrictions", {}))
	var size := 0
	for n in _tally(DeckValidationHelper.load_deck_entries(current_deck_path())).values():
		size += int(n)
	if result["passed"] and size != DeckValidationHelper.DECK_SIZE:
		result["passed"] = false
		result["mode"] = "missing"
		result["missing_lines"] = ["Your deck needs exactly %d cards. This one has %d." % [DeckValidationHelper.DECK_SIZE, size]]
	return result


## Registers the deck the player is carrying and starts the run from nothing. The fee is the caller's job.
static func lock_current_deck(id: String) -> void:
	var state := _state(id)
	state["deck_name"] = current_deck_name()
	state["cards"] = DeckValidationHelper.load_deck_entries(current_deck_path()).duplicate(true)
	state["beaten"] = []
	state["hall"] = {}
	GameState.set_flag(str(INFO[id]["entry_flag"]))
	GameState.save_progress()


# ── the hall ──────────────────────────────────────────────────────────────────

## Reworks the hall's cast: beaten leaders become their "<name> Defeated" twin, the boss waits as "<boss> Locked",
## and busy leaders get somebody in their chair. `reroll` = the player has just walked in or finished a match.
static func apply(id: String, cast: Dictionary, player_pos, reroll: bool) -> Dictionary:
	var state := _state(id)
	var opponents: Array = cast.get("opponents", [])
	var npcs: Array = cast.get("npcs", [])
	var spots := {}
	for e: Dictionary in opponents:
		spots[str(e.get("name", ""))] = _pos(e)
	if reroll or (state["hall"] as Dictionary).is_empty():
		state["hall"] = {"busy": _roll(id, spots, player_pos)}
		GameState.save_progress()
	var busy: Dictionary = state["hall"]["busy"]
	var boss: String = INFO[id]["boss"]
	var boss_open := only_boss_left(id)

	npcs = npcs.filter(func(e: Dictionary) -> bool:
		var n := str(e.get("name", ""))
		if n.ends_with(" Defeated"):
			return has_beaten(id, n.trim_suffix(" Defeated"))
		if n.ends_with(" Locked"):
			return not boss_open
		return true)
	var stay: Array = []
	for e: Dictionary in opponents:
		var who := str(e.get("name", ""))
		if who not in everyone(id):
			stay.append(e)
		elif has_beaten(id, who) or (who == boss and not boss_open):
			continue
		elif busy.has(who):
			var as_npc := e.duplicate(true)
			var known := CharacterSchedule.merge_constants({}, "opponents", who)
			for key in ["sprite", "message_colour", "friendly_name"]:
				if known.has(key):
					as_npc[key] = known[key]
			var lines: Array = BUSY_LINES.get(who, ["", ""])
			as_npc["meet_text"] = lines[0]
			as_npc["repeat_text"] = lines[1]
			npcs.append(as_npc)
		else:
			stay.append(e)
	for leader: String in busy:
		if spots.get(leader) is Vector2:
			npcs.append(_challenger_entry(id, str(busy[leader]), leader, spots[leader] + CHALLENGER_OFFSET))
	cast["opponents"] = stay
	cast["npcs"] = npcs
	return cast


## Who is busy, and with whom: {leader: challenger}.
static func _roll(id: String, spots: Dictionary, player_pos) -> Dictionary:
	_settle_trio(id)
	if is_won(id):
		return {}
	var out := {}
	var fought: String = GameState.current_opponent_name if GameState.returning_from_battle else ""
	var can_be_busy := func(leader: String) -> bool:
		return leader != fought and not (player_pos is Vector2 and spots.get(leader) is Vector2 \
				and (spots[leader] + CHALLENGER_OFFSET).distance_to(player_pos) <= PLAYER_CLEARANCE)
	var free: Array = []
	var beaten: Array = []
	for leader in INFO[id]["leaders"]:
		(beaten if has_beaten(id, leader) else free).append(leader)
	var open: Array = free.filter(can_be_busy)
	open.shuffle()
	var wanted := randi_range(MIN_BUSY, MAX_BUSY)
	var picked: Array = open.slice(0, mini(wanted, maxi(0, free.size() - 1)))
	var others: Array = beaten.filter(can_be_busy)
	others.shuffle()
	picked.append_array(others.slice(0, wanted - picked.size()))

	var trio: Array = TRIO.filter(func(who: String) -> bool: return not _is_elsewhere(who, str(INFO[id]["map"])))
	trio.shuffle()
	var boss: String = INFO[id]["boss"]
	var won := beaten_count(id)
	if won >= TRIO_BOSS_FROM and won <= TRIO_BOSS_TO and not trio.is_empty() and randf() < TRIO_BOSS_CHANCE:
		var brave: String = trio.pop_back()
		out[boss] = brave
		_memory(id, brave)["beaten"] = (INFO[id]["leaders"] as Array).duplicate()
		_sit_down(id, brave, boss)
	var hopefuls: Array = range(1, HOPEFUL_COUNT + 1)
	hopefuls.shuffle()
	for leader: String in picked:
		var who := ""
		if randf() < TRIO_CHANCE:
			for friend: String in trio:
				if leader not in _memory(id, friend)["beaten"]:
					who = friend
					break
		if who != "":
			trio.erase(who)
			_sit_down(id, who, leader)
		else:
			who = HOPEFUL_PREFIX + str(hopefuls.pop_back())
		out[leader] = who
	return out


## Is this friend on another map in this slot?
static func _is_elsewhere(who: String, hall_map: String) -> bool:
	for file in DirAccess.get_files_at("res://NPC_and_Opponent_Data/Characters"):
		var map := file.get_basename()
		if file.get_extension() != "json" or map == hall_map:
			continue
		var cast := CharacterSchedule.cast_for(map, GameState.get_date(), GameState.get_time(), MapManager.evaluate_condition)
		for section in ["npcs", "opponents"]:
			for e: Dictionary in cast.get(section, []):
				var n := str(e.get("name", ""))
				if (n == who or n.begins_with(who + " ")) and MapManager.evaluate_condition(e.get("condition", {})):
					return true
	return false


static func _challenger_entry(id: String, who: String, leader: String, at: Vector2) -> Dictionary:
	var entry := {"name": who, "position": {"x": at.x, "y": at.y}, "pattern": "idle_up"}
	var lines: Array
	if who in TRIO:
		entry["name"] = who + " Challenger"
		lines = _trio_lines(id, who, leader)
	else:
		lines = HOPEFUL_LINES[hash([who, leader]) % HOPEFUL_LINES.size()]
	entry["meet_text"] = lines[0]
	entry["repeat_text"] = lines[1]
	return entry


static func _pos(entry: Dictionary):
	var p = entry.get("position", null)
	return Vector2(float(p.get("x", 0)), float(p.get("y", 0))) if p is Dictionary else null


# ── the trio's memory ─────────────────────────────────────────────────────────

static func _memory(id: String, who: String) -> Dictionary:
	var trio: Dictionary = _state(id)["trio"]
	if not trio.has(who):
		trio[who] = {"beaten": [], "lost_to": "", "playing": "", "restarts": 0, "line": 0}
	return trio[who]


static func _sit_down(id: String, who: String, leader: String) -> void:
	var m := _memory(id, who)
	m["playing"] = leader
	m["line"] = randi()


## The matches they were last seen playing have finished. The boss always wins, and sends them back to the start.
static func _settle_trio(id: String) -> void:
	for who: String in TRIO:
		var m := _memory(id, who)
		var leader := str(m["playing"])
		if leader == "":
			continue
		m["playing"] = ""
		m["lost_to"] = ""
		if leader == INFO[id]["boss"]:
			m["restarts"] = int(m["restarts"]) + 1
			m["beaten"] = []
			m["lost_to"] = leader
		elif randf() < TRIO_WIN_CHANCE:
			(m["beaten"] as Array).append(leader)
		else:
			m["lost_to"] = leader


## [meet, repeat] for a friend caught mid-match. [NOW] = who they are playing, [WON] = the last one they beat,
## [LEFT] = one they still have to face.
static func _trio_lines(id: String, who: String, leader: String) -> Array:
	var m := _memory(id, who)
	var beaten: Array = m["beaten"]
	var kind := "first"
	if leader == INFO[id]["boss"]:
		kind = "boss_again" if int(m["restarts"]) > 0 else "boss"
	elif str(m["lost_to"]) == INFO[id]["boss"]:
		kind = "restarted"
	elif str(m["lost_to"]) == leader:
		kind = "again"
	elif beaten.size() >= (INFO[id]["leaders"] as Array).size() - 1:
		kind = "nearly"
	elif not beaten.is_empty():
		kind = "going_well"
	elif str(m["lost_to"]) != "":
		kind = "lost_first"
	var pool: Array = TRIO_LINES[who][kind]
	if BOSS_LINES.get(id, {}).get(who, {}).has(kind):
		pool = BOSS_LINES[id][who][kind]
	var line: Array = pool[int(m["line"]) % pool.size()]
	var left := ""
	for other: String in INFO[id]["leaders"]:
		if other != leader and other not in beaten:
			left = other
	var names := {"[NOW]": leader, "[WON]": str(beaten.back()) if not beaten.is_empty() else "",
		"[LEFT]": left if left != "" else str(INFO[id]["boss"]), "[LOST]": str(m["lost_to"]), "[BOSS]": str(INFO[id]["boss"])}
	var out: Array = []
	for text: String in line:
		for token: String in names:
			text = text.replace(token, str(names[token]).trim_prefix(str(INFO[id]["prefix"])))
		out.append(text)
	return out


const TRIO_LINES := {
	"Olly": {
		"first": [
			["Hey mate! First match and I've drawn [NOW]. I've got a plan. It's mostly fish.", "Still fish."],
			["I thought I'd start with [NOW]. Figured I'd get it over with while I'm still brave!", "I'm less brave now."],
		],
		"going_well": [
			["I beat [WON]! Me! I nearly fell off the chair! Now [NOW] isn't giving me an inch.", "If I get past this one, I've still got [LEFT] to worry about."],
			["[WON] was close, mate. Came down to the last Prize card. [NOW] looks even tougher.", "I'm sweating. Is it hot in here?"],
		],
		"again": [
			["Round two with [NOW]. They got me last time, but I know their tricks now. I think.", "That trick was new."],
			["[NOW] beat me fair and square last time, so I'm having another go. No hard feelings!", "Some hard feelings."],
		],
		"lost_first": [
			["[LOST] flattened me, so I'm trying [NOW] instead. A change is as good as a rest!", "It is not as good as a rest."],
		],
		"nearly": [
			["This is it, mate. If I beat [NOW], only [BOSS] is left. I can't feel my hands.", "Tell Ellie I tried."],
		],
		"boss": [
			["I got to [BOSS]! I actually got here! And, er... I'm getting absolutely battered.", "I don't think he's blinked once."],
		],
		"boss_again": [
			["Back to [BOSS] again. New deck and everything. He just looked at it and sighed.", "He sighed again."],
		],
		"restarted": [
			["[BOSS] was so hard I had to register a whole new deck and start again! So, hello again, [NOW].", "I liked my old deck, too."],
			["Fifty dollars for a new deck and I'm right back at [NOW]. [BOSS] owes me a drink.", "Not that I'd dare ask for one."],
		],
	},
	"Ellie": {
		"first": [
			["Oh, hi! I've got [NOW] first. My hands are shaking, but Eevee believes in me!", "Eevee definitely believes in me."],
			["I picked [NOW] because everyone else looked busy. I'm starting to see why they were free.", "Okay. Okay. I can do this."],
		],
		"going_well": [
			["[WON] was so hard, but I just about won! [NOW] is giving me trouble, but if I can beat [LEFT] later, I can beat anybody!", "Come on, one more turn..."],
			["I beat [WON]! Did you see? Please say you saw. [NOW] is next and I'm not even scared!", "I'm a bit scared."],
		],
		"again": [
			["I'm not letting [NOW] beat me twice. I've been up half the night thinking about it!", "Don't distract me, I'm ahead! I think!"],
			["[NOW] won last time. I had one card left and it was the wrong one. Not today!", "It's a different wrong one today."],
		],
		"lost_first": [
			["I lost to [LOST], so I had a little sulk and a cake. Now I'm ready for [NOW]!", "The cake helped more than the sulk."],
		],
		"nearly": [
			["If I win this one, it's just [BOSS] left! I haven't told Olly, he'll only start cheering.", "Too late. I can hear him."],
		],
		"boss": [
			["I made it all the way to [BOSS]! He's horrible! I love it! I'm definitely losing!", "Everyone I send out just... goes away."],
		],
		"boss_again": [
			["[BOSS] remembered me. He said \"Again?\" and that's all he's said for ten minutes.", "He said \"Pity\" just now. So that's nice."],
		],
		"restarted": [
			["[BOSS] beat me, so I built a new deck and started all over. [NOW] was very kind about it.", "They're not being very kind now."],
			["Did you know you go right back to the start if you change your deck? I do! Hello, [NOW]!", "I kept all my Eevees, though."],
		],
	},
	"Alexander": {
		"first": [
			["Ah, hello! I calculated the best order and it begins with [NOW]. By turn six I should be winning.", "It's turn nine. I'll adjust the numbers."],
			["I'm starting with [NOW]. I've made a spreadsheet. Please don't tell [NOW] about the spreadsheet.", "Column F was wrong."],
		],
		"going_well": [
			["[WON] is done. That went exactly as I planned, apart from the middle and the end. Now for [NOW].", "I'll be seeing [LEFT] after this. Statistically."],
			["I beat [WON]! That's a professional win, that is. [NOW] will be my next professional win.", "This is a professional setback."],
		],
		"again": [
			["[NOW] got lucky last time. I checked, and it was a one-in-forty chance. It can't happen twice.", "It has happened twice."],
			["A rematch with [NOW]. I've studied every mistake I made. It took a while.", "I've found a new one."],
		],
		"lost_first": [
			["We don't need to discuss [LOST]. I'm playing [NOW] now and I'm feeling excellent.", "Fairly excellent."],
		],
		"nearly": [
			["One more after this and then [BOSS]. I did say I'd go professional, didn't I?", "I may have said it too early."],
		],
		"boss": [
			["[BOSS] has beaten every version of this match I ran in my head. Now he's doing it on the table.", "I should have run more versions."],
		],
		"boss_again": [
			["I've come back to [BOSS] with a completely new deck. He seems to have expected that.", "He expected that as well."],
		],
		"restarted": [
			["[BOSS] was extraordinary. I had to re-enter with a new deck, so I'm back with [NOW]. It's rather humbling.", "I'm enjoying it more this time, actually."],
			["Starting again after [BOSS]. I used to think losing meant I'd got it wrong. Anyway! [NOW]!", "I might be getting this wrong."],
		],
	},
}

## What the friends say about a particular boss, in place of TRIO_LINES.
const BOSS_LINES := {
	"neo": {
		"Olly": {
			"boss": [["I got to [BOSS], mate! She keeps her Dragons in a little row and every one of them is scowling at me.", "One of them definitely moved."]],
			"boss_again": [["Back to [BOSS]. I brought more fish this time. She says Dragons eat fish.", "They do eat fish."]],
		},
		"Ellie": {
			"boss": [["I made it to [BOSS]! She's so cool! I want her cape! I'm losing really, really badly!", "Do you think she'd tell me where she got the cape?"]],
			"boss_again": [["[BOSS] said I'm \"improving\". I've never been so happy to be losing!", "She nearly smiled. I saw it."]],
		},
		"Alexander": {
			"boss": [["I was so sure I'd worked [BOSS] out. She told me I think too loudly.", "I'm trying to think quieter."]],
			"boss_again": [["[BOSS] again. I haven't got a plan this time. I'm just seeing what happens, and I'm having a lovely time.", "What happens is that I lose. But still."]],
		},
	},
}

## A busy leader's lines [meet, repeat].
const BUSY_LINES := {
	"Neo Challenge Falkner": ["Hold on, I'm mid-flight here! Go and see who else is free.", "Still up in the air!"],
	"Neo Challenge Bugsy": ["Sorry! This one's right in the middle of an experiment. My experiment!", "It's just getting to the good bit!"],
	"Neo Challenge Whitney": ["I'm busy winning! If you distract me and I lose, I'll cry, and then you'll be sorry!", "Not yet! Shoo!"],
	"Neo Challenge Morty": ["I saw you coming. I also saw you walking off to play somebody else.", "Patience. I can't see the end of this one yet."],
	"Neo Challenge Chuck": ["WAHAHA! Wait your turn! I'm still warming this one up!", "Do some press-ups while you wait!"],
	"Neo Challenge Jasmine": ["Um... I'm sorry, somebody's already sitting there. Would you mind trying one of the others?", "I'm sorry. I'll be as quick as I can."],
	"Neo Challenge Pryce": ["I have waited out longer winters than this. You can wait out one match.", "Slowly, slowly. Ice does not hurry."],
	"Neo Challenge Clair": ["You can see that I'm busy. Stand up straight while you wait.", "Did I say I was finished?"],
	"Gym Challenge Brock": ["Sorry, I'm mid-match. My defence takes all of my attention. Try one of the others!", "Still going. Neither of us will budge."],
	"Gym Challenge Misty": ["Hey, I'm right in the middle of a wave here! Go and splash somebody else for a bit!", "Not yet! I'm winning!"],
	"Gym Challenge Lt. Surge": ["Stand down, soldier! I'm busy frying this one. Find yourself another target!", "I'll call you up when it's your turn!"],
	"Gym Challenge Erika": ["Oh, I do apologise. I have a guest at the moment. Perhaps one of the others is free?", "A good match can't be rushed, I'm afraid."],
	"Gym Challenge Koga": ["Fwahaha! You did not see that I already have a victim? Seek another!", "The poison is still working. Wait."],
	"Gym Challenge Sabrina": ["I knew you would ask. I also know that you'll go and play somebody else first.", "...Not yet."],
	"Gym Challenge Blaine": ["Hah! This one's still cooking! Try another table while I turn up the heat!", "Nearly well done!"],
	"Gym Challenge Giovanni": ["You will wait.", "I do not repeat myself."],
}

class_name GoldCup
extends RefCounted
## THE e-CARD CHAMPIONSHIP: 64 players, a qualifier and five rounds, one winner. Xenia, outside the arena, takes the entry
## (ENTRY_POINTS E-Points won in all) and a copy of the deck; the arena opens the day after the news, and every round
## is played one after the other in a single visit. The clock stands still until it's over.
##
## THE DRAW. The player is at the top. Whoever they meet in a round (`opponents`) wins everything up to that round, and
## the rest is drawn once, from a seed. Slots 0-1 meet in round 1, 0-3 in round 2, and so on.
##
## State: progress["gold_cup"] = {deck_name, cards, round: matches won so far, seed, playing}

const STATE_KEY := "gold_cup"
const RESULT_KEY := "gold_cup_result"
const ENTERED_FLAG := "gold_cup_entered"
const WON_FLAG := "gold_champion"
const ENTRY_POINTS := 600
const FIRST_DAY := 9
const HOURS := ["Morning", "Afternoon", "Evening"]
const PLAYERS := 64
const ROUNDS := 6
const ROUND_NAMES := ["Qualifier", "Round 1", "Last 16", "Quarter-final", "Semi-final", "Final"]
const FRIENDS := {2: "Alexander Finalist", 4: "Olly Finalist", 5: "Ellie Finalist"}
const LAST_EIGHT := ["Drifter Ezekiel", "Painter Evangeline", "Grandmaster Vladislav"]
## Mum gets through one round; the Rocket Grunt brought his own dice.
const MUM := "Mum"
const GRUNT := "Rocket Grunt"
const FIELD := ["Gym Challenge ", "Neo Challenge ", "Gym Hero ", "Elder ", "Ellie", "Olly", "Alexander", "Giovanni", "Silver", "Rocket"]


static func _state() -> Dictionary:
	if not GameState.progress.has(STATE_KEY):
		GameState.progress[STATE_KEY] = {"deck_name": "", "cards": [], "round": 0, "seed": randi(), "playing": false}
	return GameState.progress[STATE_KEY]


static func is_playing() -> bool:
	return bool(GameState.progress.get(STATE_KEY, {}).get("playing", false))


static func cards() -> Array:
	return _state()["cards"]


static func deck_name() -> String:
	return str(_state()["deck_name"])


static func round_now() -> int:
	return int(_state()["round"])


static func has_entered() -> bool:
	return GameState.has_flag(ENTERED_FLAG)


static func is_won() -> bool:
	return GameState.has_flag(WON_FLAG)


## Is the arena open for it right now?
static func is_on() -> bool:
	return has_entered() and not is_won() and GameState.get_date() >= FIRST_DAY and GameState.get_time() in HOURS


## Takes a copy of the deck in use. Returns what's wrong with it, "" when it's in.
static func enter() -> String:
	var path := Tournament.current_deck_path()
	var problem := DeckValidationHelper.deck_problem(path)
	if problem != "":
		return problem
	var rows = JSON.parse_string(FileAccess.get_file_as_string(path))
	for row in rows:
		if Goldridge.breaks(str(row["id"])) and not GameState.is_basic_energy_id(str(row["id"])):
			return Goldridge.RULE_TEXT
	var state := _state()
	state["deck_name"] = Tournament.current_deck_name()
	state["cards"] = rows
	state["round"] = 0
	state["seed"] = randi()
	GameState.set_flag(ENTERED_FLAG)
	GameState.save_progress()
	return ""


static func set_playing(on: bool) -> void:
	_state()["playing"] = on
	GameState.save_progress()


static func won_a_round() -> void:
	_state()["round"] = round_now() + 1
	GameState.save_progress()


## Back to the start, with the entry handed back so another deck can be put in.
static func quit() -> void:
	GameState.progress.erase(STATE_KEY)
	GameState.progress.erase(RESULT_KEY)
	GameState.set_flag(ENTERED_FLAG, false)
	GameState.save_progress()


static func begin_on(map: BaseMapScene) -> bool:
	if not is_on():
		return false
	GoldCupCutscene.start(map)
	return true


# ============================================================
# THE DRAW
# ============================================================

static func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_state()["seed"])
	return rng


static func _pick(from: Array, rng: RandomNumberGenerator) -> Variant:
	return from.pop_at(rng.randi() % from.size())


## The six people the player meets, in order.
static func opponents() -> Array:
	var rng := _rng()
	var easy := _locals(1, 3)
	var hard := _locals(4, 4)
	return [_pick(easy, rng), _pick(hard, rng), FRIENDS[2], LAST_EIGHT[rng.randi() % LAST_EIGHT.size()], FRIENDS[4], FRIENDS[5]]


## Everybody in Goldridge with this many stars.
static func _locals(from: int, to: int) -> Array:
	return _everybody().filter(func(who: String) -> bool:
		var entry := _entry(who)
		return str(entry.get("sprite", "")).begins_with("GoldGuest_") and who not in LAST_EIGHT \
				and int(entry.get("stars", 0)) >= from and int(entry.get("stars", 0)) <= to)


static var _people: Dictionary = {}


static func _entry(who: String) -> Dictionary:
	if _people.is_empty():
		_people = JSON.parse_string(FileAccess.get_file_as_string("res://NPC_and_Opponent_Data/All_NPC_Constant_Data.json"))["opponents"]
	return _people.get(who, {})


static func _everybody() -> Array:
	_entry("")
	return _people.keys().filter(func(who: String) -> bool:
		return who.contains(" ") and not FIELD.any(func(start: String) -> bool: return who.begins_with(start)) \
				and not who[-1].is_valid_int())


static func shown_name(who: String) -> String:
	if who == "":
		return GameState.get_player_name()
	return str(_entry(who).get("friendly_name", who))


## What there is room for on the board: one word of what they are, and who. "Long Way Walker Nathaniel" is Walker Nathaniel.
static func short_name(who: String) -> String:
	var words := shown_name(who).split(" ")
	return " ".join(words.slice(-3 if "And" in words else -2))


static func sprite_of(who: String) -> String:
	return str(GameState.current_data().get("sprite", "")) if who == "" else str(CharacterSchedule.merge_constants({}, "npcs" if who == MUM else "opponents", who).get("sprite", ""))


## 64 names in the order they sit on the board; "" is the player.
static func field() -> Array:
	var rng := _rng()
	var met := opponents()
	rng.randi()
	var pool := _everybody().filter(func(who: String) -> bool: return who not in met)
	var out: Array = []
	out.resize(PLAYERS)
	out[0] = ""
	for i in met.size():
		out[1 << i] = met[i]
	out[20] = MUM
	out[44] = GRUNT
	for i in PLAYERS:
		if out[i] == null:
			out[i] = _pick(pool, rng)
	return out


## Who is still in after `rounds_done` rounds: [the 64, the 32, ... ].
static func board(rounds_done: int) -> Array:
	var rng := _rng()
	var met := opponents()
	var columns: Array = [field()]
	for r in ROUNDS:
		var last: Array = columns[-1]
		var next: Array = []
		for i in range(0, last.size(), 2):
			next.append(_winner(last[i], last[i + 1], r, met, rng))
		if r < rounds_done:
			columns.append(next)
	return columns


static func _winner(a: String, b: String, r: int, met: Array, rng: RandomNumberGenerator) -> String:
	var toss := rng.randf() < 0.5
	for who: String in [a, b]:
		var other: String = b if who == a else a
		if who == "" or met.find(who) > r or who == MUM and r == 0 or other == GRUNT or other == MUM:
			return who
	return a if toss else b

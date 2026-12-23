class_name TrainDepartureCutscene
extends Cutscene
## THE FIRST TRAIN TO PORT SILVER -- Celeste Harbour Train Station, the first times the player goes
## for Platform 1 with the travel pass. Ellie, Olly and Alexander catch up, say what leaving means
## (it closes chapter 1) and ask. No = they wait, and next time only the question is asked.

const WARNED_FLAG := "port_silver_warned"

const DOOR := Vector2(234.0, 236.0)
const AISLE_Y := 146.0
const PLAYER_SPOT := Vector2(78.0, 74.0)
const FRIENDS := [
	{"who": "Ellie", "at": Vector2(78.0, 106.0)},
	{"who": "Olly", "at": Vector2(48.0, 116.0)},
	{"who": "Alexander", "at": Vector2(108.0, 116.0)},
]
const LOOKS := {"Ellie": "1Ellie_Hoodie", "Olly": "1Olly_Jeans_Bag", "Alexander": "1Alexander"}
const COLOURS := {"Ellie": "light_pink", "Olly": "aqua", "Alexander": "yellow"}
const WALK := 110.0
const BEAT := 0.35

const SHOUT := ["Ellie", "[NAME]! Wait for us! [!]"]
const HELLO := [
	["Ellie", "You weren't going to leave without us, were you?"],
	["Olly", "I've packed everything! Three fishing rods, four boxes of bait and a pair of socks."],
	["Alexander", "One pair of socks. For all of it."],
	["Olly", "They're good socks!"],
	["Ellie", "Your mum and dad are going to be so happy to see you, [NAME]. It's been over a month!"],
]
const WARNING := [
	["Alexander", "Hold on though. Port Silver's four hours away, and we could be there for a good while. If there's anything you still want to do here then do it first."],
	["Alexander", "The SS Anne's getting ready to leave, so most of the tourists and sailors will be gone by the time we're back."],
	["Ellie", "The Gym Plaza's packing up too. If there's anyone you still want to battle, or anything you've been meaning to buy, now's the time."],
]
const AT_HOME := [
	["Olly", "Don't worry about your Pokémon at home. My friend Primrose is going to pop in and feed them while we're away. It's all sorted!"],
]
const FOLLOWER := [
	["Olly", "Oh! You can't bring %s with you. They don't allow Pokémon on the train unless they're in a Poké Ball."],
	["Ellie", "Aww, sorry %s! Take it home first, [NAME]. We'll wait right here for you."],
]
const ASK := ["Ellie", "So, are you ready to go?"]
const ASK_AGAIN := ["Ellie", "There you are! We could be in Port Silver for a good while, so make sure you've done everything you want to here. Are you ready to go?"]
const YES := [
	["Olly", "Yes!!! New sea, new fish!"],
	["Ellie", "Port Silver, here we come!"],
]
const NO := ["Ellie", "No rush! We'll grab a drink. Just come back to the platform when you're ready."]

var _friends: Dictionary = {}


static func start(map_scene: Node2D) -> void:
	var cs := TrainDepartureCutscene.new()
	cs.install(map_scene)
	cs.run()


func run() -> void:
	var again := GameState.has_flag(WARNED_FLAG)
	await wait(BEAT)
	_arrive()
	await wait(BEAT)
	await _line(SHOUT)
	close_box()
	await player_walk_to(PLAYER_SPOT)
	player_face("down")
	while _friends.values().any(func(a) -> bool: return a.has_meta("walking")):
		await get_tree().process_frame
	if not again:
		await _lines(HELLO)
		await _lines(WARNING)
		if not PokemonHome.home_pokemon().is_empty():
			await _lines(AT_HOME)
		GameState.set_flag(WARNED_FLAG)
	var follower := GameState.get_follower()
	if follower != "":
		for line in FOLLOWER:
			await _line([line[0], line[1] % PokemonHome.name_of(follower)])
		await _leave_them()
		return
	var question: Array = ASK_AGAIN if again else ASK
	if not await ask(_speaker(question[0]), question[1]):
		await _line(NO)
		await _leave_them()
		return
	await _lines(YES)
	close_box()
	player_face("up")
	if not PokemonHome.home_pokemon().is_empty():
		PokemonAffection.credit_hours()
		PokemonCare.credit_hunger()
		PokemonSitter.set_mode(PokemonSitter.FREE)
	finish(true)
	TrainRideCutscene.leave_harbour()


func _speaker(who: String) -> Dictionary:
	return {"name": who, "sprite": LOOKS[who], "colour": COLOURS[who], "node": _friends.get(who)}


func _line(line: Array) -> void:
	await say(_speaker(line[0]), line[1])


func _lines(lines: Array) -> void:
	for line in lines:
		await _line(line)


func _arrive() -> void:
	for i in FRIENDS.size():
		var who: String = FRIENDS[i]["who"]
		var spot: Vector2 = FRIENDS[i]["at"]
		var actor := spawn(who, LOOKS[who], DOOR + Vector2(0, i * 14.0), "up")
		_friends[who] = actor
		actor.set_meta("walking", true)
		_walk_in(actor, [Vector2(DOOR.x, AISLE_Y + i * 6.0), Vector2(spot.x, AISLE_Y + i * 6.0), spot])


func _walk_in(actor: CutsceneActor, path: Array) -> void:
	await actor.walk_path(path, WALK)
	if is_instance_valid(actor):
		actor.face("up")
		actor.remove_meta("walking")


func _leave_them() -> void:
	close_box()
	for i in FRIENDS.size():
		var who: String = FRIENDS[i]["who"]
		(_friends[who] as CutsceneActor).walk_path([Vector2(FRIENDS[i]["at"].x, AISLE_Y + i * 6.0),
				Vector2(DOOR.x, AISLE_Y + i * 6.0), DOOR], WALK)
	await wait(1.6)
	await fade_out()
	for actor in _actors:
		if is_instance_valid(actor):
			actor.visible = false
	await fade_in()
	finish()

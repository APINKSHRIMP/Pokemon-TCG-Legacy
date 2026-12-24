class_name SilverMorningCutscene
extends PartyCutscene
## PORT SILVER, DAY 1. Outside the hotel everyone goes their own way (stage morning), then in the
## card mart Ellie shows off a new deck (mart), the owner gives the player one too (deck) and Ellie
## wants the first match with it (ellie).

const OWNER := "Card Mart Owner Cornelius"
const ELLIE_NPC := "Ellie At The Card Mart"
const ELLIE := "Ellie 12"
const DECK_KEY := "silver_starter"
const GIFT_KEY := "silver_gift_packs"

const DECKS := {
	"Neo Fire Fighting Deck": "starterdeck2_a",
	"Neo Water Shock Deck": "starterdeck2_b",
	"Neo Grass Psy Deck": "starterdeck2_c",
}
## What Ellie took, for each deck the player might pick.
const ELLIE_DECK := {
	"Neo Fire Fighting Deck": "Neo Grass Psy Deck",
	"Neo Water Shock Deck": "Neo Fire Fighting Deck",
	"Neo Grass Psy Deck": "Neo Water Shock Deck",
}
const GIFT_PACKS := ["neo1_a", "neo2_a", "neo3_a"]
const WALK_OFF := 260.0

const OUTSIDE := [
	["Olly", "Good [TIME]! Did you sleep? I slept like a Snorlax. That bed's ridiculous."],
	["Ellie", "I didn't sleep much. I kept thinking about our cards."],
	["Alexander", "Me neither, and I've still got mine. I kept looking at them and feeling guilty. But moping about in a hotel won't bring yours back."],
	["Olly", "At least they didn't get my fishing bait! I'm off to find those rock pools. If anybody needs me, no you don't."],
	["Alexander", "I'm going to have a walk down to the freight docks. I've never seen a crane up close. That's allowed to be interesting, isn't it?"],
	["Ellie", "That's the most relaxed thing I've ever heard you say."],
	["Ellie", "Well, I'm going straight to the card mart! Your mum and dad said the owner might help us out. Come and find me when you're ready, [NAME]!"],
]
const MART_HELLO := [
	["Ellie", "[NAME]! [!]"],
	["Ellie", "You'll never guess what! Your mum and dad must know the owner REALLY well, he's so lovely!"],
	["Ellie", "He's just given me a brand new deck. Completely free!!! And it's full of Pokémon I've never even seen before!"],
	["Ellie", "Go and talk to him! You should get one too!"],
]
const OWNER_HELLO := [
	[OWNER, "Ah, you must be [NAME]! I'd know that face anywhere, there's a photo of you behind the desk at the hotel. And one in the lift."],
	[OWNER, "Your parents rang me last night and told me what happened. Dreadful business. Well, I can't get your old cards back, but I can do something about new ones."],
	[OWNER, "These have only just come in. Three starter decks, all from the new Neo sets. Pick whichever one you like."],
]
const SURE_TEXT := "The %s? Good choice! Shall I wrap it up?"
const GOT_DECK_TEXT := "You got the %s!"
const OWNER_AFTER := [
	[OWNER, "Don't you dare reach for your pocket. I owe your mum and dad plenty, so this is nothing."],
	[OWNER, "And here, have a few packs as well. Why not! One from each of the new sets."],
]
const GOT_PACKS_TEXT := "You got a Neo Genesis, a Neo Discovery and a Neo Revelation pack!"
const OWNER_BYE := [
	[OWNER, "If you want any more then speak to Silas next to me. I look after the decks, and Silas looks after the packs."],
	["Ellie", "Okay, okay, now come here! You've got a new deck, I've got a new deck. You know what that means!"],
]
const ELLIE_AFTER := {
	"won": [
		["Ellie", "Even with a deck you've never played before! Okay, the Gym Challenge definitely wasn't luck."],
	],
	"lost": [
		["Ellie", "I beat the Gym Champion! I'm not going to mention that you'd never seen those cards before. I'm just going to say I beat the Gym Champion."],
	],
}
const ELLIE_BYE := [
	["Ellie", "They're so different though, aren't they? Darkness Pokémon, Metal Pokémon, baby Pokémon that you have to flip a coin to even attack..."],
	["Ellie", "It feels like when we first started again. I don't know what anything does and I love it!"],
	["Ellie", "I'm going to go and practise on some people outside. If you want a rematch then come and find me!"],
]


static func start(map_scene: Node2D) -> void:
	var cs := SilverMorningCutscene.new()
	cs.install(map_scene)
	match SilverStory.stage():
		"morning": cs.run_outside()
		"mart": cs.run_mart()
		"ellie": cs.run_ellie()


## The deck Ellie plays from here on (GameState.story_deck).
static func ellie_deck() -> String:
	return ELLIE_DECK.get(GameState.progress.get(DECK_KEY, ""), "Neo Grass Psy Deck")


## The owner has a deck to give away until the player has taken it.
static func hook_owner() -> void:
	if SilverStory.stage() == "deck":
		MapManager.npc_interact_overrides[OWNER] = func(_npc: Node) -> void:
			var cs := SilverMorningCutscene.new()
			cs.install(MapManager._player.get_parent())
			cs.run_owner()


func run_outside() -> void:
	var door := player.global_position
	player_face("down")
	await wait(0.8)
	await player_walk_to(door + Vector2(0, 40))
	var spots := {"Ellie": Vector2(0, 8), "Olly": Vector2(28, 16), "Alexander": Vector2(-28, 16)}
	for who in ["Olly", "Alexander", "Ellie"]:
		var actor := add_friend(who, door)
		actor.modulate.a = 0.0
		actor.create_tween().tween_property(actor, "modulate:a", 1.0, 0.2)
		actor.glide_path([door + spots[who]], PARTY_SPEED)
		await wait(0.45)
	player_face("up")
	await wait(0.4)
	await lines(OUTSIDE)
	close_box()
	send_away("Olly", marker("Rock_Pool_Olly"), PARTY_SPEED, WALK_OFF)
	await wait(0.6)
	send_away("Alexander", marker("Docks_Alexander"), PARTY_SPEED, WALK_OFF)
	await wait(0.6)
	await send_away("Ellie", _door_to(SilverStory.MART), PARTY_SPEED, WALK_OFF)
	SilverStory.set_stage("mart")
	MapManager.respawn_cast()
	finish()


func _door_to(map_name: String) -> Vector2:
	for door in map.get_node("Door Areas").get_children():
		if str(door.get_meta("target_scene", "")).get_file().get_basename() == map_name:
			return door.global_position
	return player.global_position


func run_mart() -> void:
	MapManager.set_people_visible([ELLIE_NPC], false)
	var ellie := add_friend("Ellie", marker("Ellie"), "up")
	await wait(1.0)
	await SpeechEmote.play(ellie, "!")
	ellie.face_position(player.global_position)
	var from := player.global_position
	await player_walk_path(MapPath.trimmed(from, MapPath.find(map, from, ellie.global_position), 30.0))
	player_face_position(ellie.global_position)
	ellie.face_position(player.global_position)
	await lines(MART_HELLO)
	close_box()
	SilverStory.set_stage("deck")
	hook_owner()
	MapManager.set_people_visible([ELLIE_NPC], true)
	finish()


func run_owner() -> void:
	_cast[OWNER] = _find(OWNER)
	_cast["Ellie"] = null
	if not GameState.progress.has(DECK_KEY):
		await lines(OWNER_HELLO)
		close_box()
		var deck := await _pick_deck()
		GameState.progress[DECK_KEY] = deck
		GameState.grant_starter_deck(deck)
		GameState.save_progress()
		MapManager.show_pack_reveal(GOT_DECK_TEXT % deck, "res://Image_Assets/Packs/%s.webp" % DECKS[deck],
				func(): line_advanced.emit())
		await line_advanced
		close_box()
	if not GameState.has_flag(GIFT_KEY):
		await lines(OWNER_AFTER)
		await say({}, GOT_PACKS_TEXT)
		close_box()
		PackOpeningManager.open_packs(GIFT_PACKS)
		await PackOpeningManager.all_packs_opened
		GameState.set_flag(GIFT_KEY)
	await lines(OWNER_BYE)
	close_box()
	SilverStory.set_stage("ellie")
	MapManager.npc_interact_overrides.erase(OWNER)
	MapManager.respawn_cast()
	finish()


func _pick_deck() -> String:
	var options: Array = []
	for deck: String in DECKS:
		options.append({"id": deck, "title": deck, "art": DECKS[deck], "cards": _showcase(deck)})
	var choice := IntroDeckChoice.show_on(map._ui_layer, options)
	while true:
		var deck: String = await choice.picked
		if await ask(speaker(OWNER), SURE_TEXT % deck):
			choice.queue_free()
			return deck
		choice.reoffer()
	return ""


## The four Pokémon with the most HP.
func _showcase(deck: String) -> Array:
	var ids: Array = []
	for row in JSON.parse_string(FileAccess.get_file_as_string(GameState.STARTER_DECKS_FOLDER + deck + ".json")):
		if str(GameDataManager.card(row["id"]).get("supertype", "")).begins_with("Pok"):
			ids.append(row["id"])
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(GameDataManager.card(a).get("hp", 0)) > int(GameDataManager.card(b).get("hp", 0)))
	return ids.slice(0, 4)


## Back from the match.
func run_ellie() -> void:
	MapManager.set_people_visible([ELLIE], false)
	var ellie := add_friend("Ellie", _spot_beside_player(), "down")
	ellie.face_position(player.global_position)
	player_face_position(ellie.global_position)
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	await lines(ELLIE_AFTER["won" if GameState.has_beaten_opponent(ELLIE) else "lost"])
	await lines(ELLIE_BYE)
	close_box()
	await send_away("Ellie", _door_to(SilverStory.CITY))
	SilverStory.set_stage("settled")
	MapManager.respawn_cast()
	finish()


func _spot_beside_player() -> Vector2:
	var npc := _find(ELLIE)
	return npc.global_position if npc != null else marker("Ellie")


func _find(who: String) -> Node2D:
	for child in MapManager._opponents_container.get_children():
		if who in [str(child.get("npc_name")), str(child.get("opponent_name"))]:
			return child
	return null

class_name ExCutscene
extends PartyCutscene
## What the scenes of the EX League and Holon have in common. A scene is run_<id>() for an entry of its class's SCENES
## (see ExDays) and ends with end(id).

const THEME_DECK := "res://NPC_and_Opponent_Data/Theme_Decks/%s/%s.json"
const BOX := "res://Image_Assets/Theme_Decks/%s_%s.png"


## Somebody of this map to act in the scene, from where they are standing; from `fallback` if they aren't out just now.
func call_on(who: String, fallback: Vector2 = Vector2.INF, facing: String = "down") -> CutsceneActor:
	var at := fallback
	for node in MapManager._opponents_container.get_children():
		if str(node.get("npc_name")) == who and node.visible:
			at = node.global_position
	take_over([who])
	return add_person(who, marker("Meet") if at == Vector2.INF else at, facing)


## The player comes over and they look at each other.
func go_to(who: String, distance: float = 34.0) -> void:
	var there := friend(who).global_position
	var way := MapPath.find(map, player.global_position, there)
	await player_walk_path(MapPath.trimmed(player.global_position, way, distance))
	player_face_position(there)
	friend(who).face_position(player.global_position)


## They walk over to the player.
func come_here(who: String, distance: float = 30.0, speed: float = PARTY_SPEED) -> void:
	var actor := friend(who)
	var way := MapPath.find(map, actor.global_position, player.global_position)
	await actor.glide_path(MapPath.trimmed(actor.global_position, way, distance), speed)
	actor.face_position(player.global_position)
	player_face_position(actor.global_position)


## [OTHER] in a line is the name of the player who came first.
func line(pair: Array) -> void:
	await super([pair[0], str(pair[1]).replace("[OTHER]", first_player())])


func talk(pairs: Array) -> void:
	await lines(pairs)
	close_box()


## Two theme decks (or more) in their boxes, one of which is the player's afterwards: {name: [folder, set]}.
func pick_deck(decks: Dictionary, asker: String, sure: String) -> String:
	var options: Array = []
	for deck: String in decks:
		options.append({"id": deck, "title": deck, "art": BOX % [decks[deck][1], deck], "cards": _showcase(THEME_DECK % [decks[deck][0], deck])})
	var choice := IntroDeckChoice.show_on(map._ui_layer, options)
	while true:
		var deck: String = await choice.picked
		if await ask(speaker(asker), sure % deck):
			choice.queue_free()
			close_box()
			return deck
		choice.reoffer()
	return ""


func give_deck(folder: String, deck: String) -> void:
	GameState.grant_deck_file(THEME_DECK % [folder, deck], deck)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice("You received the %s deck!" % deck)


## Cards for the player: {id: how many}, and what the notice calls them.
func give_cards(ids: Array, words: String) -> void:
	GameState.give_cards(",".join(ids))
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(words)


## The name of the player who came first.
static func first_player() -> String:
	return str(SecondPlayer.other().get("name", "the champion"))


func end(id: String) -> void:
	close_box()
	ExDays.done(id)
	MapManager.respawn_cast()
	finish()

class_name NeoChampionCutscene
extends PartyCutscene
## WINNING THE NEO GYM TOURNAMENT: Clair is beaten, the announcer calls it, the friends come running and
## the prizes are handed over. Then the hall shuts for good (SilverStory.blocked_text) and the VS set goes
## on sale at the card mart.

const WON_FLAG := "neo_tournament_complete"
const CHAMPION_SEEN_FLAG := "neo_champion_seen"
const CHAMPION_PACKS_FLAG := "neo_champion_packs"
const ANNOUNCER := "Neo Announcer"
const PRIZE_PACKS := ["vs1_a", "vs1_b", "vs1_c", "vs1_a", "vs1_b", "vs1_c", "vs1_a", "vs1_b", "vs1_c", "vs1_a"]
const RECEPTION := "res://Scenes/Map_Scenes/Neo_Tournament_Reception.tscn"
const GAP := 26.0
const RUN := PARTY_SPEED * 1.4
const STAGGER := 0.35

const CALL := [
	[ANNOUNCER, "IT'S OVER! IT'S ALL OVER! CLAIR IS OUT!!!"],
	[ANNOUNCER, "Eight of the best players in Johto sat down in this hall, and every single one of them has been beaten!"],
	[ANNOUNCER, "Your very first NEO GYM TOURNAMENT CHAMPION is... [NAME]!!!"],
]
const FRIENDS := [
	["Ellie", "YOU DID IT AGAIN!!! I've got no voice left! This is me shouting! This is all I've got!"],
	["Olly", "Two for two, mate! I lost to the bird one. I don't want to talk about the bird one."],
	["Alexander", "I got through three of them. Three! I've never enjoyed anything so much in my life. Congratulations, [NAME]. Really."],
]
const PRIZE := [
	[ANNOUNCER, "Now, the prize! This is a bit special. These have only ever been sold in Johto, and nobody in this room has seen one opened."],
	[ANNOUNCER, "Every Gym Leader, every one of their Pokémon, all in one set. TEN packs of the brand new VS series!"],
]
const NOTICE := "You received 10 VS packs!"
const AFTER := [
	[ANNOUNCER, "The card mart's getting them in from today as well, so blame [NAME] for the queue!"],
	["Ellie", "Can I just hold one? I won't open it. I might open it."],
	["Olly", "Come on, dinner's on your mum and dad. I've already told them. They've already said yes."],
	[ANNOUNCER, "That's all from us! Thank you, Port Silver, and mind the step on your way out!"],
]
const MORTY := "Neo Challenge Morty Defeated"
const MORTY_GIVES := [MORTY, "You dropped this, [NAME]. Or you're about to. I do get those two mixed up."]
const MIRROR_NOTICE := "You received a cracked hand mirror!"
const MORTY_AFTER := [
	["Olly", "Is it for doing your hair?"],
	[MORTY, "Take it for a walk, last thing at night. Somewhere with a lot of doors. Count them."],
	["Ellie", "That's not spooky AT ALL."],
	[MORTY, "You'll be fine. I've seen you there. Both of you."],
]


## Neo_Tournament_Hall.gd, once its cast and crowd are up.
static func setup_hall(map_scene: Node2D) -> void:
	if GameState.has_flag(WON_FLAG) and not GameState.has_flag(CHAMPION_SEEN_FLAG):
		var cs := NeoChampionCutscene.new()
		cs.install(map_scene)
		cs.run()


func run() -> void:
	for node in MapManager._opponents_container.get_children():
		if str(node.get("npc_name")) == ANNOUNCER:
			_cast[ANNOUNCER] = node
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	SoundManagerScript.stop_bgm()
	await lines(CALL)
	close_box()
	celebrate()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_VICTORY)
	await wait(CONFETTI_GAP * CONFETTI_BURSTS)
	var door: Vector2 = map.to_global(map.get_default_spawn())
	var here := player.global_position
	var places := {}
	var far := {}
	for i in ORDER.size():
		add_friend(ORDER[i], door, "up").modulate.a = 0.0
		places[ORDER[i]] = here + Vector2((i - 1) * GAP, GAP * 1.6)
		far[ORDER[i]] = MapPath.length(door, MapPath.find(map, door, places[ORDER[i]]))
	# They all come the same way, to the nearest of the three places and along the row from there: whoever has the
	# furthest to go is in front, so nobody has to pass anybody.
	var near: Vector2 = places[ORDER.reduce(func(a: String, b: String) -> String: return a if far[a] <= far[b] else b)]
	var way := MapPath.find(map, door, near)
	# No tiny last step round a corner: it slows the one in front and the others run into them.
	if way.size() > 1 and (way[-2] as Vector2).distance_to(near) < MapPath.CELL:
		way.remove_at(way.size() - 2)
	var running := ORDER.duplicate()
	running.sort_custom(func(a: String, b: String) -> bool: return near.distance_to(places[a]) > near.distance_to(places[b]))
	for who: String in running:
		_run_up(friend(who), way + [places[who]])
		await wait(STAGGER)
	await nobody_busy()
	await wait(BEAT)
	player_face("down")
	all_face(here)
	await lines(FRIENDS)
	player_face("up")
	await lines(PRIZE)
	close_box()
	if not GameState.has_flag(CHAMPION_PACKS_FLAG):
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
		await notice(NOTICE)
		GameState.set_flag(CHAMPION_PACKS_FLAG)
		PackOpeningManager.open_packs(PRIZE_PACKS)
		await PackOpeningManager.all_packs_opened
	await lines(AFTER)
	close_box()
	celebrate()
	await wait(CONFETTI_GAP)
	await _morty()
	GameState.set_flag(CHAMPION_SEEN_FLAG)
	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	var hall := map
	finish(true)
	hall.enter_scene(RECEPTION)


## Morty comes over with something that isn't yours yet.
func _morty() -> void:
	var from := marker("Morty")
	for node in MapManager._opponents_container.get_children():
		if MORTY.begins_with(str(node.get("npc_name") if node.get("npc_name") else node.get("opponent_name"))):
			node.queue_free()
	var here := player.global_position
	var morty := add_person(MORTY, from)
	await morty.glide_path(MapPath.find(map, from, here + Vector2(-GAP, 0)), PARTY_SPEED)
	morty.face_position(here)
	all_face(morty.global_position)
	await line(MORTY_GIVES)
	close_box()
	if not GameState.has_item(MirrorMatch.ITEM):
		GameState.add_item_to_collection(MirrorMatch.ITEM)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(MIRROR_NOTICE)
	await lines(MORTY_AFTER)
	close_box()


func _run_up(actor: CutsceneActor, path: Array) -> void:
	_busy += 1
	actor.create_tween().tween_property(actor, "modulate:a", 1.0, APPEAR_TIME)
	await actor.glide_path(path, RUN)
	_busy -= 1

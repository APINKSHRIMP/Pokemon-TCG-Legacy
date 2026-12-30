class_name GoldCupCutscene
extends PartyCutscene
## The e-Card Championship, played from the door to the trophy: the board, six matches one after the other with
## Retry or Quit after a loss, and the prizes.

const ANNOUNCER := "Arena Announcer"
const PRIZE_PACKS := ["ecard1_a", "ecard2_a", "ecard3_a", "ecard1_b", "ecard2_b", "ecard3_b",
	"ecard1_c", "ecard2_c", "ecard3_c", "ecard1_d", "ecard2_d", "ecard3_d"]
const PRIZE_CASH := 1000

const WELCOME := [
	[ANNOUNCER, "Players! Families! Man who came in to get out of the wind! Welcome to the first ever e-CARD CHAMPIONSHIP!"],
	[ANNOUNCER, "64 players! One qualifier, and then five rounds! The readers keep the score, so please don't shout at the referee. There isn't one."],
	["Olly", "If we get each other, no crying."],
	["Ellie", "I'm crying now. I'm just excited."],
	["Alexander", "Mum's here, [NAME]. YOUR mum. She's playing. She's brought a cushion."],
]
const BACK_AGAIN := [ANNOUNCER, "And they're BACK! It's all exactly as you left it. We've kept your chair warm. Somebody sat in it."]
const CALL := [
	[ANNOUNCER, "First, the qualifier! Win this one and you go up on the big board! [NAME] against %s! Shake hands! Not like that!"],
	[ANNOUNCER, "Round 1! 32 of you left. That's one coach and a small car. [NAME] against %s!"],
	[ANNOUNCER, "The last 16! And would you believe it, the man who BUILT the reader is about to be judged by it. [NAME] against... ALEXANDER!"],
	[ANNOUNCER, "It's the quarter-final! The lights are warm, and so is the audience. [NAME] against %s!"],
	[ANNOUNCER, "SEMI-FINAL! Two best friends, one table! [NAME] against %s!"],
	[ANNOUNCER, "This is it. The FINAL. 64 came in, and there are two left. [NAME] against %s! Somebody hold my hand!"],
]
const BEFORE := {
	2: [["Alexander", "I know everything that machine knows. It won't help. I'm so happy to be here."]],
	4: [["Olly", "I've left a crab in charge at work. This had better be good."], ["Olly", "I'm not going easy on you, mate. I wouldn't know how. This is all I've got."]],
	5: [["Ellie", "It's us. It's actually US. Remember that first deck? I didn't know which way up they went."],
		["Ellie", "I'm going to try SO hard. Is that alright? Good luck, [NAME]."]],
}
const NEWS := {
	1: [["", "The board fills in. \"ROCKET GRUNT: DISQUALIFIED. BROUGHT HIS OWN DICE.\""],
		[ANNOUNCER, "And Mum's through the qualifier! She thought that hers was a practice game!"]],
	2: [["", "The board fills in. \"MUM: OUT. SHE GAVE HIM A MINT AND SAID WELL DONE.\""],
		["Olly", "She's having the best day of anybody here."]],
	3: [["Alexander", "I'm out, and I don't mind one bit. Did you hear? They cheered for the MACHINE."],
		["Olly", "They were cheering for you, you muppet."]],
	4: [["Olly", "So that's me next. You and me. I've gone all wobbly. It might be the chips."]],
	5: [["Olly", "Well, I'm beaten, and I'm starving. Go and win it. Or lose it. It's Ellie. I can't pick."],
		["Alexander", "I made a sign for each of you. I'm holding both. My arms hurt."]],
}
const LOST := "That's it, then. The board's waiting. Do you want to play this round again?"
const QUIT_SURE := "If you quit, you start again from the qualifier, with any deck you like. Do you really want to quit?"
const QUIT_LINE := [ANNOUNCER, "No shame in that at all! See Xenia outside when you fancy another go. She'll put you back in."]
const WON := [
	[ANNOUNCER, "IT'S OVER! The reader's gone \"ping\"! The reader has gone \"PING\"!"],
	[ANNOUNCER, "Out of 64 players, there's ONE name left on that board! Your e-CARD CHAMPION is... [NAME]!!!"],
]
const AFTER := [
	["Ellie", "I LOST! I got to the FINAL and I LOST and it was the best one I've ever PLAYED! Come HERE!"],
	["Olly", "Group hug. Come on. You as well, mate."],
	["Alexander", "I'm in it. I've been in it the whole time."],
	["Mum", "That's my [NAME]! I've got no idea what happened, but everybody stood up!"],
	["Dad", "I turned the old banner round. It still says \"NEO\" if you hold it up to the light."],
	[ANNOUNCER, "And there's a PRIZE! Four packs of every e-Card set there is, and a cheque for $1,000. It's a very big cheque. You'll have to fold it."],
]
const NOTICE := "You received 12 e-Card packs and $1,000!"
const GOODBYE := [
	["Alexander", "Can we go up to the lookout, before we go home? All of us? I've got something I need to think about, and I think better up there."],
	["Olly", "Is there food at it?"],
	["Alexander", "There's a bench."],
	["Olly", "...I'll bring food to it."],
]


static func start(map_scene: Node2D) -> void:
	var cs := GoldCupCutscene.new()
	cs.install(map_scene)
	cs.run()


func run() -> void:
	var result := str(GameState.progress.get(GoldCup.RESULT_KEY, ""))
	var from_match := GoldCup.is_playing() and result != ""
	GoldCup.set_playing(false)
	GameState.progress.erase(GoldCup.RESULT_KEY)
	_set_the_scene()
	if from_match:
		player.global_position = marker("Waiting_Player")
		while MatchTransition.is_returning():
			await get_tree().process_frame
		await wait(BEAT * 2.0)
		if result != "won":
			if not await _again():
				await _leave()
				return
			await _play()
			return
		GoldCup.won_a_round()
		map.show_round()
		if GoldCup.round_now() >= GoldCup.ROUNDS:
			await _champion()
			return
		await _show_board()
		await lines(NEWS[GoldCup.round_now()])
		close_box()
	else:
		await player_walk_path(MapPath.find(map, player.global_position, marker("Waiting_Player")))
		all_face(marker("Announcer"))
		if GoldCup.round_now() == 0:
			await lines(WELCOME)
		else:
			await line(BACK_AGAIN)
		close_box()
		await _show_board()
	await _play()


func _set_the_scene() -> void:
	add_person(ANNOUNCER, marker("Announcer"))
	for who: String in ORDER:
		add_friend(who, marker("Waiting_" + who))
	add_person("Mum", marker("Mum"))
	add_person("Dad", marker("Dad"))
	all_face(marker("Announcer"))


func _show_board() -> void:
	if GoldCup.round_now() == 0:
		return
	await GoldCupBoard.show_on(get_tree(), GoldCup.round_now()).closed


func _again() -> bool:
	while true:
		if await ask(speaker(ANNOUNCER), LOST):
			close_box()
			return true
		if await ask(speaker(ANNOUNCER), QUIT_SURE):
			close_box()
			return false
	return true


func _leave() -> void:
	GoldCup.quit()
	await line(QUIT_LINE)
	close_box()
	await fade_out()
	var arena := map
	finish(true)
	arena.enter_scene("res://Scenes/Map_Scenes/%s.tscn" % Goldridge.RIDGE)


func _play() -> void:
	var r := GoldCup.round_now()
	var foe: String = GoldCup.opponents()[r]
	var text: String = CALL[r][1]
	all_face(marker("Announcer"))
	await line([ANNOUNCER, text % GoldCup.shown_name(foe) if text.contains("%s") else text])
	close_box()
	var there := marker("Table_Left")
	var across: CutsceneActor = null
	if GoldCup.FRIENDS.has(r):
		var who := GoldCup.shown_name(foe)
		across = friend(who)
		await across.glide_path(MapPath.find(map, across.global_position, there), PARTY_SPEED)
	else:
		across = spawn(foe, str(CharacterSchedule.merge_constants({}, "opponents", foe).get("sprite", "")), there)
	across.face("right")
	await player_walk_path(MapPath.find(map, player.global_position, marker("Table_Right")))
	player_face("left")
	if BEFORE.has(r):
		await lines(BEFORE[r])
		close_box()
	GoldCup.set_playing(true)
	GameState.save_current_location(map.get_scene_path(), player.position)
	MapManager.start_forced_battle(CharacterSchedule.merge_constants({"name": foe}, "opponents", foe), {
		"result_key": GoldCup.RESULT_KEY, "no_time_advance": true,
		"first_win_text": "The reader goes \"ping\". That's that, then. Well played!",
		"rematch_win_text": "The reader goes \"ping\". That's that, then. Well played!",
		"loss_text": "It went \"ping\" for me! I've never been so happy about a noise!"})


func _champion() -> void:
	SoundManagerScript.stop_bgm()
	await lines(WON)
	close_box()
	celebrate()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_VICTORY)
	await _show_board()
	await gather(marker("Announcer"))
	for who: String in ORDER:
		friend(who).face_position(player.global_position)
	await lines(AFTER)
	close_box()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	await notice(NOTICE)
	GameState.add_cash(PRIZE_CASH)
	GameState.set_flag(GoldCup.WON_FLAG)
	PackOpeningManager.open_packs(PRIZE_PACKS)
	await PackOpeningManager.all_packs_opened
	await lines(GOODBYE)
	close_box()
	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	var arena := map
	finish(true)
	arena.enter_scene("res://Scenes/Map_Scenes/%s.tscn" % Goldridge.RIDGE)

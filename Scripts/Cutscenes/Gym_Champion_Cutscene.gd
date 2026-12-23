class_name GymChampionCutscene
extends Cutscene

# ============================================================
# WINNING THE GYM CHALLENGE - the end of Chapter 1
# ============================================================
# One night and one morning, carried across maps, a match and a sleep by STAGE_KEY:
#
#   HALL          the Announcer calls it, the prizes are handed over, everyone is sent home.
#   ELLIE         that night, outside the player's front gate: one last match.
#   ELLIE_BATTLE  the match is on (or was quit part-way).
#   BED           the player is home; the front door will not let them back out.
#   PASS          the next morning: the credits have rolled and the travel pass is on the mat.
#   CALL          the pass is picked up; Ellie rings as soon as the player is outside.
#   DONE          the train and the Sea Gallop are open (TRAVEL_FLAG).
# ============================================================

const Bedroom := preload("res://Scripts/Map_Scripts/Player_House_Upstairs.gd")

const STAGE_KEY := "champion_stage"
const STAGE_HALL := "hall"
const STAGE_ELLIE := "ellie"
const STAGE_ELLIE_BATTLE := "ellie_battle"
const STAGE_BED := "bed"
const STAGE_PASS := "pass"
const STAGE_CALL := "call"
const STAGE_DONE := "done"

const RESULT_KEY := "champion_ellie_result"
const PRIZES_KEY := "champion_prizes_given"
const TRAVEL_FLAG := "travel_open"
const CALL_ID := "champion_call_ellie"
const TRAVEL_PASS_ITEM := Travel.PASS_ITEM
const TRAVEL_PASS_LABEL := "Unlimited Travel Pass"
const TRAVEL_PASS_ART := "res://Image_Assets/Assorted_Extras/Travel_Pass.png"

const PRIZE_CASH := 5000
const PRIZE_CARDS := ["base5-83", "base5-83"]

const HARBOUR_MAP := "Celeste_Harbour"
const HARBOUR_SCENE := "res://Scenes/Map_Scenes/Celeste_Harbour.tscn"
const HOUSE_SCENE := "res://Scenes/Map_Scenes/Player_House_Downstairs.tscn"

# ------------------------------------------------------------
# THE HALL
# ------------------------------------------------------------
const ANNOUNCER_NAME := "Announcer"
const GIOVANNI_NAME := "Gym Challenge Giovanni"
const AUDIENCE_PREFIX := "Spec_"
const CENTRE := Vector2(361.0, 268.0)
const AISLE_Y : float = 268.0
const WAY_OUT := Vector2(361.0, 478.0)
const HOP_HEIGHT : float = 5.0
const HOP_TIME : float = 0.16
const CONFETTI_BURSTS := 3
const CONFETTI_GAP : float = 1.1
const BEAT : float = 0.4

const HALL_CALL := [
	"LADIES AND GENTLEMEN!!! GIOVANNI IS OUT!!!",
	"Eight Gym Leaders. One challenger. And not a single one of them left standing!",
	"The winner of the Gym Challenge is... [NAME]!!!",
]
const GIOVANNI_LINE := "...Enjoy your prize. The people paying for it were always going to get what they wanted."
const HALL_COME_HERE := "Come on, get out here where everyone can see you, champion!"
const HALL_CASH := "First things first, the prize money. That's five thousand dollars, and it's all yours!"
const HALL_CARDS := "Next, not one but TWO copies of one of the rarest cards ever printed!"
const HALL_TRAVEL := [
	"And last of all, from our sponsors at Bakushin... UNLIMITED FREE TRAVEL!!!",
	"That's Bakushin Rail, that's the Sea Gallop, and that's for you, your family AND your friends!",
	"Your pass will be posted through your door first thing in the morning.",
]
const HALL_LAST_CHEER := "One last time everybody, make some noise for your GYM CHALLENGE CHAMPION!!!"
const HALL_OUT := [
	"Right, that's your lot! Everybody out please, we've got the cleaners coming in.",
	"That means you too, champion. Go home, get some sleep!",
]
const CASH_TEXT := "You received $%s!"
const CARDS_TEXT := "You received 2 Dark Raichu!"
const LATER_TEXT := "Later that night..."

# ------------------------------------------------------------
# ELLIE, OUTSIDE THE FRONT GATE
# ------------------------------------------------------------
const ELLIE_NAME := "Ellie 11"
const ELLIE_WAIT := Vector2(-905.0, 1560.0)
const PLAYER_ARRIVE := Vector2(-905.0, 1690.0)
const PLAYER_MEET := Vector2(-905.0, 1592.0)
const ELLIE_ASIDE := Vector2(-882.0, 1560.0)
const ELLIE_LEAVES := [Vector2(-882.0, 1660.0), Vector2(-620.0, 1660.0)]
const PLAYER_PATH := Vector2(-925.0, 1560.0)
const PLAYER_DOOR := Vector2(-925.0, 1476.0)
const ELLIE_WALK : float = 70.0
const ELLIE_RUN : float = 120.0

const ELLIE_LINES := [
	"THERE you are!!! I ran all the way back so I could beat you home!",
	"You actually won it. The whole thing! I screamed so loud the man in front of me dropped his drink.",
	"I went out to Lt. Surge in about four turns, and Alexander says he only lost because the lights were too bright.",
	"So I was thinking on the way back... you've beaten every single Gym Leader there is.",
	"Which means if I beat YOU, then technically I'm better than all of them!",
	"I've been saving this deck. It's the best one I've ever made. One last match before bed?",
]
const ELLIE_RESULT := {
	"won": "Ahhh I was SO close! Okay fine, you really are the champion. I'm so proud of you!",
	"lost": "I DID IT!!! I BEAT THE CHAMPION!!! Do I get the prize money now?!",
}
const ELLIE_AFTER := {
	"won": "I gave you everything I had and you still beat me. Nobody was ever going to stop you today.",
	"lost": "I'm telling EVERYONE about this. Olly is going to be so sick of hearing about it by lunchtime.",
}
const ELLIE_BYE := [
	"Right, you look like you're about to fall over. Go to bed!",
	"Night night, champion!",
]

const DOOR_TEXT := "I can barely keep my eyes open. I really need to go to bed..."
const PASS_TEXT := "My unlimited travel pass has arrived from winning the gym challenge tournament!"
const TRAVEL_TEXT := "You can now travel to Port Silver via the Celeste Harbour Train Station, or to Southern Island via the Sea Gallop on the east dock!"


# ============================================================
# STATIC -- what the maps ask
# ============================================================

static func stage() -> String:
	return str(GameState.progress.get(STAGE_KEY, ""))


static func set_stage(new_stage: String) -> void:
	GameState.progress[STAGE_KEY] = new_stage
	GameState.save_progress()


## Gym_Challenge_Hall.gd, once its cast and crowd are up.
static func setup_hall(map_scene: Node2D) -> void:
	if stage() == "" and GameState.has_flag(GameState.GYM_CHALLENGE_COMPLETE_FLAG):
		set_stage(STAGE_HALL)
	if stage() == STAGE_HALL:
		var cs := GymChampionCutscene.new()
		cs.install(map_scene)
		cs.run_hall()


## Celeste_Harbour.gd: Ellie is waiting, or her match has just been played or quit.
static func ellie_due() -> bool:
	return stage() in [STAGE_ELLIE, STAGE_ELLIE_BATTLE]


static func start_ellie(map_scene: Node2D) -> void:
	var cs := GymChampionCutscene.new()
	cs.install(map_scene)
	cs.run_ellie()


## Player_House_Downstairs.gd's front door.
static func too_tired_to_leave() -> bool:
	return stage() == STAGE_BED


static func pass_on_the_mat() -> bool:
	return stage() == STAGE_PASS


## Player_House_Upstairs.gd: the night after the win. The stage moves on first, so a quit during the
## credits wakes up to the morning rather than another night.
static func credits_due() -> bool:
	return stage() == STAGE_BED


## MapManager._try_story_reminder.
static func reminder_due() -> String:
	return CALL_ID if stage() == STAGE_CALL and MapManager._map_data == HARBOUR_MAP else ""


static func is_reminder(call_id: String) -> bool:
	return call_id == CALL_ID


static func reminder_played(_call_id: String) -> void:
	set_stage(STAGE_DONE)
	GameState.set_flag(TRAVEL_FLAG)


# ============================================================
# THE HALL
# ============================================================

func run_hall() -> void:
	var host := speaker_for(ANNOUNCER_NAME, "npcs")
	host["node"] = _find_actor(ANNOUNCER_NAME)
	var giovanni := speaker_for(GIOVANNI_NAME)
	player_face("up")
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	SoundManagerScript.stop_bgm()
	await say(host, HALL_CALL[0])
	await say(host, HALL_CALL[1])
	await say(host, HALL_CALL[2])
	close_box()
	_celebrate()
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_VICTORY)
	await wait(CONFETTI_GAP * CONFETTI_BURSTS)
	await say(giovanni, GIOVANNI_LINE)
	await say(host, HALL_COME_HERE)
	close_box()
	var c := MapManager._opponents_container
	var here := c.to_local(player.global_position)
	await player_walk_path([c.to_global(Vector2(here.x, AISLE_Y)), c.to_global(CENTRE)])
	player_face("up")
	await wait(BEAT)

	await say(host, HALL_CASH)
	var first_time: bool = not GameState.progress.get(PRIZES_KEY, false)
	if first_time:
		GameState.progress[PRIZES_KEY] = true
		GameState.give_cards(",".join(PRIZE_CARDS))
		GameState.add_cash(PRIZE_CASH)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
	MapManager.show_big_notice(CASH_TEXT % "5,000", func(): line_advanced.emit())
	await line_advanced
	await say(host, HALL_CARDS)
	MapManager.show_card_reveal(CARDS_TEXT, PRIZE_CARDS, func(): line_advanced.emit(), true)
	await line_advanced
	await say_all(host, HALL_TRAVEL)
	await say(host, HALL_LAST_CHEER)
	close_box()
	_celebrate()
	await wait(CONFETTI_GAP * CONFETTI_BURSTS)
	await say_all(host, HALL_OUT)
	close_box()
	await player_walk_to(c.to_global(WAY_OUT))

	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	await map.show_next_morning(_fade_layer, LATER_TEXT)
	_night_falls()
	set_stage(STAGE_ELLIE)
	GameState.save_menu_return_state(HARBOUR_SCENE, PLAYER_ARRIVE, "up")
	GameState.save_current_location(HARBOUR_SCENE, PLAYER_ARRIVE)
	MapManager.cutscene_active = false
	SceneCache.change_scene(HARBOUR_SCENE)


## Whatever time the last match finished, the rest of the day has gone by.
func _night_falls() -> void:
	if GameState.get_time() != "Bedtime":
		GameState.progress["time"] = "Night"
	GameState.progress["time_points"] = 0


## Applause, confetti from both sides and the whole crowd on its feet. Runs on its own.
func _celebrate() -> void:
	for burst in CONFETTI_BURSTS:
		if not is_inside_tree():
			return
		MapManager._juice_blue_celebrate()
		_crowd_hops()
		await get_tree().create_timer(CONFETTI_GAP).timeout


func _crowd_hops() -> void:
	for node in MapManager._opponents_container.get_children():
		if not str(node.get("npc_name")).begins_with(AUDIENCE_PREFIX):
			continue
		var art := node.get("animated_sprite") as Node2D
		if art == null:
			continue
		var rest: Vector2 = node.get_meta("hop_rest", art.position)
		node.set_meta("hop_rest", rest)
		var tween := node.create_tween()
		tween.tween_interval(randf() * 0.5)
		for hop in randi_range(1, 3):
			tween.tween_property(art, "position:y", rest.y - HOP_HEIGHT, HOP_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(art, "position:y", rest.y, HOP_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _find_actor(who: String) -> Node2D:
	for node in MapManager._opponents_container.get_children():
		if str(node.get("npc_name")) == who:
			return node as Node2D
	return null


# ============================================================
# ELLIE
# ============================================================

func run_ellie() -> void:
	var back := stage() == STAGE_ELLIE_BATTLE
	var result := str(GameState.progress.get(RESULT_KEY, ""))
	var ellie := speaker_for(ELLIE_NAME)
	var actor := spawn(ELLIE_NAME, str(ellie["sprite"]), ELLIE_WAIT, "down")
	ellie["node"] = actor
	player.global_position = PLAYER_MEET if back else PLAYER_ARRIVE
	player_face("up")
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BEAT * 2.0)
	if back and result == "":
		_ellie_battle()
		return
	if not back:
		await SpeechEmote.play(actor, "!")
		await player_walk_to(PLAYER_MEET)
		await say_all(ellie, ELLIE_LINES)
		_ellie_battle()
		return

	await say(ellie, ELLIE_AFTER.get(result, ELLIE_AFTER["won"]))
	await say_all(ellie, ELLIE_BYE)
	close_box()
	await actor.glide_path([ELLIE_ASIDE], ELLIE_WALK)
	actor.glide_path(ELLIE_LEAVES, ELLIE_RUN)
	await wait(BEAT)
	set_stage(STAGE_BED)
	await player_walk_path([Vector2(PLAYER_PATH.x, PLAYER_MEET.y), PLAYER_DOOR])
	var home := map
	finish(true)
	home.enter_scene(HOUSE_SCENE)


func _ellie_battle() -> void:
	close_box()
	var entry := CharacterSchedule.find_opponent(HARBOUR_MAP, ELLIE_NAME, GameState.get_date(),
		GameState.get_time(), MapManager.evaluate_condition)
	GameState.progress.erase(RESULT_KEY)
	set_stage(STAGE_ELLIE_BATTLE)
	GameState.save_current_location(map.get_scene_path(), player.position)
	MapManager.start_forced_battle(entry, {
		"result_key":       RESULT_KEY,
		"no_time_advance":  true,
		"first_win_text":   ELLIE_RESULT["won"],
		"rematch_win_text": ELLIE_RESULT["won"],
		"loss_text":        ELLIE_RESULT["lost"],
	})


# ============================================================
# THE TRAVEL PASS
# ============================================================

## Player_House_Downstairs.gd: walked onto it (or tried to leave without it).
static func pick_up_pass(on_done: Callable) -> void:
	GameState.add_item_to_collection(TRAVEL_PASS_ITEM)
	set_stage(STAGE_CALL)
	MapManager.show_item_reveal(PASS_TEXT, TRAVEL_PASS_ART, on_done)

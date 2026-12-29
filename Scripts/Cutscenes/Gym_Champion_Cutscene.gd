class_name GymChampionCutscene
extends Cutscene

# ============================================================
# WINNING THE GYM CHALLENGE - the end of Chapter 1
# ============================================================
# The rest of the day and the next morning, carried across maps, a match and a sleep by STAGE_KEY:
#
#   HALL          the Announcer calls it, the prizes are handed over, everyone is sent out.
#   ELLIE         right outside the hall: one last match.
#   ELLIE_BATTLE  the match is on (or was quit part-way).
#   BED           the player is free for the rest of the day; the credits wait for their bed.
#   PASS          the next morning: the credits have rolled, the travel pass is on the mat and the card club is open.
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
const PLAZA_MAP := "Gym_Plaza"
const PLAZA_SCENE := "res://Scenes/Map_Scenes/Gym_Plaza.tscn"

# ------------------------------------------------------------
# THE HALL
# ------------------------------------------------------------
const ANNOUNCER_NAME := "Announcer"
const GIOVANNI_NAME := "Gym Challenge Giovanni"
const CENTRE := Vector2(361.0, 268.0)
const AISLE_Y : float = 268.0
const WAY_OUT := Vector2(361.0, 478.0)
const BEAT : float = 0.4

const HALL_CALL := [
	"LADIES AND GENTLEMEN!!! GIOVANNI IS OUT!!!",
	"Eight Gym Leaders. One challenger. And not a single one of them left standing!",
	"The winner of the Gym Challenge is... [NAME]!!!",
]
const GIOVANNI_LINE := "...Well played. I haven't enjoyed losing that much in years. Don't tell anyone I enjoyed it."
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
	"Right, that's your lot! Mind the confetti on the way out, it's slippery.",
	"That means you too, champion. The cleaners want their floor back!",
]
const CASH_TEXT := "You received $%s!"
const CARDS_TEXT := "You received 2 Dark Raichu!"

# ------------------------------------------------------------
# ELLIE, OUTSIDE THE HALL
# ------------------------------------------------------------
const ELLIE_NAME := "Ellie 11"
const ELLIE_WAIT := Vector2(1757.0, 1352.0)
const PLAYER_ARRIVE := Vector2(1757.0, 1240.0)
const PLAYER_MEET := Vector2(1757.0, 1318.0)
const ELLIE_LEAVES := [Vector2(1757.0, 1800.0)]
const ELLIE_WALK : float = 90.0

const ELLIE_LINES := [
	"THERE you are!!! I've been stood out here for ages, they wouldn't let me back in!",
	"You actually won it. The whole thing! I screamed so loud the man in front of me dropped his drink.",
	"And guess who came SECOND? ME!!! I got past seven of them! I was down to my very last Prize card and I could practically SEE it!",
	"They gave me my own travel pass and everything! Alexander says he only lost because the lights were too bright.",
	"So I was thinking while I waited... you've beaten every single Gym Leader there is.",
	"Which means if I beat YOU, then technically I'm better than all of them!",
	"I've been saving this deck. It's the best one I've ever made. One last match, right here?",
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
	"Right, I'm going home. I've been shouting your name since this morning and I've got no voice left.",
	"Go and enjoy the rest of your day. You're the CHAMPION! You can do whatever you like!",
]

const BED_TEXT := "What a day! I can't believe after everything I finally won the gym challenge."
const BED_PROMPT := "My travel pass should arrive first thing tomorrow morning, who knows where I'll go next!"
const PASS_TEXT := "My unlimited travel pass has arrived from winning the Gym Challenge!"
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


## Gym_Plaza.gd: Ellie is waiting, or her match has just been played or quit.
static func ellie_due() -> bool:
	return stage() in [STAGE_ELLIE, STAGE_ELLIE_BATTLE]


static func start_ellie(map_scene: Node2D) -> void:
	var cs := GymChampionCutscene.new()
	cs.install(map_scene)
	cs.run_ellie()


static func pass_on_the_mat() -> bool:
	return stage() == STAGE_PASS


## The first night in bed since the win.
static func credits_due() -> bool:
	return stage() == STAGE_BED


## Player_House_Upstairs.gd: the stage moves on before the credits, so a quit during them wakes up to the
## morning rather than another night.
static func night_after() -> void:
	set_stage(STAGE_PASS)
	GameState.set_flag(GameState.TOWN_HALL_CLUB_OPEN_FLAG)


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
	celebrate()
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
	celebrate()
	await wait(CONFETTI_GAP * CONFETTI_BURSTS)
	await say_all(host, HALL_OUT)
	close_box()
	await player_walk_to(c.to_global(WAY_OUT))

	SoundManagerScript.fade_out_bgm(FADE_TIME)
	await fade_out()
	set_stage(STAGE_ELLIE)
	GameState.save_menu_return_state(PLAZA_SCENE, PLAYER_ARRIVE, "down")
	GameState.save_current_location(PLAZA_SCENE, PLAYER_ARRIVE)
	MapManager.cutscene_active = false
	SceneCache.change_scene(PLAZA_SCENE)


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
	var actor := spawn(ELLIE_NAME, str(ellie["sprite"]), ELLIE_WAIT, "up")
	ellie["node"] = actor
	player.global_position = PLAYER_MEET if back else PLAYER_ARRIVE
	player_face("down")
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
	set_stage(STAGE_BED)
	await actor.glide_path(ELLIE_LEAVES, ELLIE_WALK)
	finish()


func _ellie_battle() -> void:
	close_box()
	var entry := CharacterSchedule.find_opponent(PLAZA_MAP, ELLIE_NAME, GameState.get_date(),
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

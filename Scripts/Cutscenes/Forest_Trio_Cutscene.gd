class_name ForestTrioCutscene
extends Cutscene

# ============================================================
# VERDANT FOREST - ELLIE AND ALEXANDER AT THE CROSSROAD (morning 5)
# ============================================================
# The forest has just reopened (ForestReopening). Ellie and Alexander stand chatting at the
# first crossroad up from the Celeste Harbour gate.
#
#   1. The player walks up the path: once they are close, [!] over Ellie and the two of them
#      come down to meet the player halfway.
#   2. The chat (Alexander opens with a dig if he had to ring - ForestReopening.LATE_FLAG),
#      then a FORCED match with Ellie, then one with Alexander. Their win / loss lines are
#      the outro's (the result texts are overridden for these two matches).
#   3. Alexander strolls off east, Ellie runs off west: from then on they are the ordinary
#      "Ellie 5" / "Alexander 5" opponents in Verdant_Forest.json (FOREST_TRIO_DONE_FLAG), out for
#      the rest of the morning.
#
# STAGE_KEY carries the scene across the matches (the map is unloaded).
# ALL POSITIONS are in the OPPONENTS container's space - the same numbers as the character file.
# ============================================================

const MAP_NAME := "Verdant_Forest"
const ELLIE_NAME := "Ellie 5"
const ALEX_NAME  := "Alexander 5"

const STAGE_KEY          := "forest_trio_stage"
const STAGE_NONE         := ""
const STAGE_ELLIE_BATTLE := "ellie_battle"
const STAGE_ALEX_BATTLE  := "alex_battle"
const STAGE_DONE         := "done"
const ELLIE_RESULT_KEY   := "forest_trio_ellie_result"
const ALEX_RESULT_KEY    := "forest_trio_alex_result"
## Raised as they walk off: their roaming character-file entries take over.
const FOREST_TRIO_DONE_FLAG := "forest_trio_done"

# ------------------------------------------------------------
# ------------------------------------------------------------
const ELLIE_WAIT := Vector2(1745.0, 1588.0)   # facing Alexander
const ALEX_WAIT  := Vector2(1805.0, 1588.0)
const MEET_ELLIE := Vector2(1760.0, 1640.0)
const MEET_ALEX  := Vector2(1790.0, 1640.0)
const MEET_PLAYER := Vector2(1775.0, 1674.0)
## The player this close to the middle of the two sets the scene off.
const TRIGGER_RADIUS : float = 115.0
const WALK_SPEED : float = 55.0
const PLAYER_SPEED : float = 60.0
const ALEX_STROLL_SPEED : float = 55.0
const ELLIE_RUN_SPEED : float = 115.0
## Where they head off to: out along the crossroad's east / west arms (ROW_Y, under the
## bench), off camera. Each first steps out to its own side of the player.
const ALEX_OFF := Vector2(2260.0, 1668.0)
const ELLIE_OFF := Vector2(1300.0, 1668.0)
const ROW_Y : float = 1668.0
const ALEX_STEP_X : float = 1808.0
const ELLIE_STEP_X : float = 1742.0
const OFF_FADE : float = 0.35
const BEAT : float = 0.35
const EMOTE_PAUSE : float = 0.2

# ------------------------------------------------------------
# DIALOGUE
# ------------------------------------------------------------
const ALEX_LATE := "Wow, did you get lost? Did you forget that the forest is the thing with all the trees in it?"
const ELLIE_1 := [
	"It took them ages to reopen, it's been so boring being stuck at home basically all week.",
	"Although of course if a branch was going to fall out of a tree and kill someone it would only happen to me...",
]
const ALEX_WIND := "Don't be so dramatic, it was only a bit of wind."
const ELLIE_2 := [
	"I'm just glad that storm is finally over and gone, I can't remember the last time we had that happen.",
	"And for all of those Sharpedo to pass through, that was so scary!!!",
]
const ALEX_SWIM := "I was just about to start my cold water swimming career too..."
const ELLIE_DROP_KICK := "Surely if a Sharpedo tried to attack you, you'd just drop kick it out of the ocean?"
const ELLIE_MATCH := "Anyway, you know what time it is, what else would you have come here for!"

## The outro's lines after each match (from the player's side: won = the player won).
const ELLIE_RESULT := {
	"won":  "As expected! You're definitely going to be the one to win the Gym Challenge.",
	"lost": "I'm so much better than I was, I might actually win the Gym Challenge!",
}
const ALEX_RESULT := {
	"won":  "Well that'll be the only time I lose again. You just got lucky obviously.",
	"lost": "This is in the bag. Easy peasy. I don't even need any new cards.",
}

const ELLIE_CHEER := "If I don't win, I'll be cheering for you!"
const ELLIE_BOO   := "I'll be booing you!"
const ALEX_KNEW   := "I knew you would."
const ALEX_MATCH  := "Well, you can try and boo this then."

const ALEX_BYE  := "I'm gonna go find someone round here to play against. Not that I need the practice."
const ELLIE_BYE := [
	"I'm gonna go play some more too, we've seen loads of people walking about this morning.",
	"If you want a rematch then come find me. I don't mind playing again.",
	"You could always go find Alexander too and sort him out.",
	"Byee!",
]

# ------------------------------------------------------------
# STATE
# ------------------------------------------------------------
var _c: Node2D = null
var _ellie: CutsceneActor = null
var _alex: CutsceneActor = null
var _sp_ellie: Dictionary = {}
var _sp_alex: Dictionary = {}
var _waiting := false


# ============================================================
# STATIC -- what the map asks
# ============================================================

static func stage() -> String:
	return str(GameState.progress.get(STAGE_KEY, STAGE_NONE))


static func _set_stage(new_stage: String) -> void:
	GameState.progress[STAGE_KEY] = new_stage
	GameState.save_progress()


static func _result(key: String) -> String:
	return str(GameState.progress.get(key, ""))


## Morning 5 and the meeting is still to happen: the two of them wait at the crossroad.
static func is_waiting() -> bool:
	return GameState.get_date() == ForestReopening.DAY and GameState.get_time() == ForestReopening.MORNING \
		and stage() == STAGE_NONE and not GameState.has_flag(FOREST_TRIO_DONE_FLAG)


## Back from (or quit during) one of the two matches.
static func should_resume() -> bool:
	return stage() in [STAGE_ELLIE_BATTLE, STAGE_ALEX_BATTLE] and not GameState.has_flag(FOREST_TRIO_DONE_FLAG)


## Verdant_Forest.gd, once its cast is up.
static func setup(map_scene: Node2D) -> void:
	if should_resume():
		var cs := ForestTrioCutscene.new()
		cs.install(map_scene)
		cs.run_resume()
	elif is_waiting():
		var cs := ForestTrioCutscene.new()
		cs.wait_at_crossroad(map_scene)


# ============================================================
# ENTRY POINTS
# ============================================================

## The two of them stand chatting; the player is free until they come close (_process).
func wait_at_crossroad(map_scene: Node2D) -> void:
	map = map_scene
	player = map_scene.get_node_or_null("Player") as CharacterBody2D
	map_scene.add_child(self)
	_setup()
	_ellie = _spawn_as(ELLIE_NAME, ELLIE_WAIT, "right")
	_alex = _spawn_as(ALEX_NAME, ALEX_WAIT, "left")
	_waiting = true


func _process(_delta: float) -> void:
	if not _waiting or player == null or not is_instance_valid(player):
		return
	if MapManager.cutscene_active or not player.can_move:
		return
	if MapManager.message_panel != null and is_instance_valid(MapManager.message_panel) and MapManager.message_panel.visible:
		return
	var middle := _g((ELLIE_WAIT + ALEX_WAIT) * 0.5)
	if player.global_position.distance_to(middle) > TRIGGER_RADIUS:
		return
	_waiting = false
	reclaim_player()
	_meet()


## Back from a match: the three of them where they stood.
func run_resume() -> void:
	_setup()
	_ellie = _spawn_as(ELLIE_NAME, MEET_ELLIE, "down")
	_alex = _spawn_as(ALEX_NAME, MEET_ALEX, "down")
	player.global_position = _g(MEET_PLAYER)
	player_face("up")
	await wait(BEAT * 2.0)
	match stage():
		STAGE_ELLIE_BATTLE when _result(ELLIE_RESULT_KEY) != "":
			await _alex_match()
		STAGE_ALEX_BATTLE when _result(ALEX_RESULT_KEY) != "":
			await _goodbyes()
		STAGE_ALEX_BATTLE:
			_start_battle(ALEX_NAME, ALEX_RESULT_KEY, STAGE_ALEX_BATTLE, ALEX_RESULT)
		_:
			_start_battle(ELLIE_NAME, ELLIE_RESULT_KEY, STAGE_ELLIE_BATTLE, ELLIE_RESULT)


# ============================================================
# THE SCENE
# ============================================================

func _meet() -> void:
	_ellie.face_position(player.global_position)
	await SpeechEmote.play(_ellie, "!")
	await wait(EMOTE_PAUSE)
	var p_here := player.global_position
	await _together([
		func(): await _ellie.glide_path([_g(Vector2(MEET_ELLIE.x, ELLIE_WAIT.y)), _g(MEET_ELLIE)], WALK_SPEED),
		func(): await _alex.glide_path([_g(Vector2(MEET_ALEX.x, ALEX_WAIT.y)), _g(MEET_ALEX)], WALK_SPEED),
		func(): await player_walk_path([Vector2(_g(MEET_PLAYER).x, p_here.y), _g(MEET_PLAYER)], PLAYER_SPEED),
	])
	_face_player()
	await wait(BEAT)

	if GameState.has_flag(ForestReopening.LATE_FLAG):
		await say(_sp_alex, ALEX_LATE)
	await say_all(_sp_ellie, ELLIE_1)
	_alex.face_position(_ellie.global_position)
	await say(_sp_alex, ALEX_WIND)
	_alex.face_position(player.global_position)
	await say_all(_sp_ellie, ELLIE_2)
	await say(_sp_alex, ALEX_SWIM)
	_ellie.face_position(_alex.global_position)
	_alex.face_position(_ellie.global_position)
	await say(_sp_ellie, ELLIE_DROP_KICK)
	_face_player()
	await say(_sp_ellie, ELLIE_MATCH)
	_start_battle(ELLIE_NAME, ELLIE_RESULT_KEY, STAGE_ELLIE_BATTLE, ELLIE_RESULT)


## Ellie's cheer, the two of them at it, then Alexander's match.
func _alex_match() -> void:
	await say(_sp_ellie, ELLIE_CHEER)
	_ellie.face_position(_alex.global_position)
	_alex.face_position(_ellie.global_position)
	await say(_sp_ellie, ELLIE_BOO)
	await say(_sp_alex, ALEX_KNEW)
	_face_player()
	await say(_sp_alex, ALEX_MATCH)
	_start_battle(ALEX_NAME, ALEX_RESULT_KEY, STAGE_ALEX_BATTLE, ALEX_RESULT)


## Alexander strolls off east, Ellie says her bit and runs off west.
func _goodbyes() -> void:
	await say(_sp_alex, ALEX_BYE)
	close_box()
	_walk_off(_alex, [_g(Vector2(ALEX_STEP_X, MEET_ALEX.y)), _g(Vector2(ALEX_STEP_X, ROW_Y)), _g(ALEX_OFF)], ALEX_STROLL_SPEED)
	await wait(BEAT * 3.0)
	await say_all(_sp_ellie, ELLIE_BYE)
	close_box()
	await _walk_off(_ellie, [_g(Vector2(ELLIE_STEP_X, MEET_ELLIE.y)), _g(Vector2(ELLIE_STEP_X, ROW_Y)), _g(ELLIE_OFF)], ELLIE_RUN_SPEED)
	while is_instance_valid(_alex):
		await get_tree().process_frame
	_finish_scene()


func _finish_scene() -> void:
	GameState.set_flag(FOREST_TRIO_DONE_FLAG)
	_set_stage(STAGE_DONE)
	GameState.save_current_location(map.get_scene_path(), player.position)
	_spawn_roamers()
	finish()


## Their character-file entries for this morning, spawned now (they are out of sight).
func _spawn_roamers() -> void:
	var cast := CharacterSchedule.cast_for(MAP_NAME, GameState.get_date(), GameState.get_time(), MapManager.evaluate_condition)
	var mine: Array = []
	for entry: Dictionary in cast.get("opponents", []):
		if str(entry.get("name", "")) in [ELLIE_NAME, ALEX_NAME]:
			mine.append(entry)
	if not mine.is_empty():
		MapManager._load_and_spawn_opponents(mine)


# ============================================================
# THE MATCHES
# ============================================================

func _start_battle(who: String, result_key: String, battle_stage: String, lines: Dictionary) -> void:
	close_box()
	var entry := CharacterSchedule.find_opponent(MAP_NAME, who, GameState.get_date(),
		GameState.get_time(), MapManager.evaluate_condition)
	if entry.is_empty():
		push_error("ForestTrioCutscene: no '%s' entry in %s's character file" % [who, MAP_NAME])
		_finish_scene()
		return
	GameState.progress.erase(result_key)
	_set_stage(battle_stage)
	# Saved standing with the two of them, so a quit mid-match comes back here.
	GameState.save_current_location(map.get_scene_path(), player.position)
	MapManager.start_forced_battle(entry, {
		"retry_on_loss":    false,
		"result_key":       result_key,
		"first_win_text":   lines["won"],
		"rematch_win_text": lines["won"],
		"loss_text":        lines["lost"],
	})


# ============================================================
# HELPERS
# ============================================================

func _setup() -> void:
	_c = map.get_node_or_null("OPPONENTS") as Node2D
	if _c == null:
		_c = MapManager._opponents_container
	if _c == null or not is_instance_valid(_c):
		_c = map
	_sp_ellie = speaker_for(ELLIE_NAME)
	_sp_alex = speaker_for(ALEX_NAME)


func _spawn_as(npc_name: String, local_pos: Vector2, facing: String) -> CutsceneActor:
	var sp := speaker_for(npc_name)
	var a := spawn(npc_name, str(sp.get("sprite", "")), _g(local_pos), facing)
	if npc_name == ELLIE_NAME:
		_sp_ellie["node"] = a
	else:
		_sp_alex["node"] = a
	return a


func _g(local_pos: Vector2) -> Vector2:
	return _c.to_global(local_pos)


func _face_player() -> void:
	_ellie.face_position(player.global_position)
	_alex.face_position(player.global_position)
	player_face("up")


## Glide along `points`, then fade out and go.
func _walk_off(actor: CutsceneActor, points: Array, speed: float) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	await actor.glide_path(points, speed)
	var fade := actor.create_tween()
	fade.tween_property(actor, "modulate:a", 0.0, OFF_FADE)
	await fade.finished
	actor.queue_free()


## Runs every callable at once and returns when they have all finished.
func _together(jobs: Array) -> void:
	var left := [jobs.size()]
	for job: Callable in jobs:
		var run := func() -> void:
			await job.call()
			left[0] -= 1
		run.call()
	while left[0] > 0 and is_inside_tree():
		await get_tree().process_frame

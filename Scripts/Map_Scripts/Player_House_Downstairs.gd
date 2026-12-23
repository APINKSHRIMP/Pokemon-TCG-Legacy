extends BaseMapScene

const SCENE_PATH = "res://Scenes/Map_Scenes/Player_House_Downstairs.tscn"

# ── The arrival night: a note through the door — TWEAKABLE ──────────────────
const NOTE_FOUND_TEXT := "Huh, a note was put through the door"
const NOTE_AFTER_TEXT := "I'll call mum tomorrow, it's too late now, she'll be asleep already..."
const NOTE_LOOK_BACK_DELAY := 0.5   # after the fade in, before the player turns back to the door

# ── Morning 2: Ellie rings about breakfast at Café Mieux — TWEAKABLE ────────
# Only for saves that woke up on day 1 ("new" / "rules"; CafeBreakfastCutscene.call_due).
const CAFE_CALL_ID := "cafe_call_ellie"
const CAFE_CALL_TRIGGER_DISTANCE := 128.0
# ── Morning 3: Alexander rings from the Town Hall queue — TWEAKABLE ─────────
# World px walked, as above.
const REGISTRATION_CALL_TRIGGER_DISTANCE := 48.0
# ── The morning after the Gym Challenge: the travel pass on the mat ─────────
const WindmillTwinkle := preload("res://Scripts/Objects_And_Classes/Windmill_Twinkle.gd")
const PASS_SPOT := Vector2(200.0, 208.0)
const PASS_REACH := 18.0

var _pass_twinkle: Node2D = null

## The call armed for this visit ("" = none) and how far the player walks before it rings.
var _call_id: String = ""
var _call_distance: float = 0.0
var _cafe_call_from: Vector2 = Vector2.INF
var _cafe_call_walked: float = 0.0


func get_scene_path() -> String:      return SCENE_PATH
func get_bgm_path() -> String:        return SoundManagerScript.BGM_PLAYER_HOME_DAY
func get_evening_bgm_path() -> String: return SoundManagerScript.BGM_PLAYER_HOME_NIGHT

func _ready() -> void:
	super._ready()
	if GameState.progress.get("show_intro_house_message", false):
		GameState.progress.erase("show_intro_house_message")
		GameState.save_progress()
		_play_note_through_door()
	elif CafeBreakfastCutscene.call_due():
		_arm_call(CAFE_CALL_ID, CAFE_CALL_TRIGGER_DISTANCE)
	elif RegistrationReminders.first_call_due():
		_arm_call(RegistrationReminders.FIRST_CALL_ID, REGISTRATION_CALL_TRIGGER_DISTANCE)
	elif GymChampionCutscene.pass_on_the_mat():
		_pass_twinkle = WindmillTwinkle.new()
		_pass_twinkle.position = PASS_SPOT
		add_child(_pass_twinkle)


func _pick_up_pass() -> void:
	_pass_twinkle.queue_free()
	_pass_twinkle = null
	_player.lock_movement()
	GymChampionCutscene.pick_up_pass(func(): MapManager._on_ok_pressed())


func _arm_call(call_id: String, distance: float) -> void:
	_call_id = call_id
	_call_distance = distance
	_cafe_call_from = _player.global_position


func _process(_delta: float) -> void:
	if _pass_twinkle != null and _player.can_move and _player.position.distance_to(PASS_SPOT) < PASS_REACH:
		_pick_up_pass()
	if _cafe_call_from == Vector2.INF:
		return
	_cafe_call_walked += _player.global_position.distance_to(_cafe_call_from)
	_cafe_call_from = _player.global_position
	if _cafe_call_walked >= _call_distance:
		_cafe_call_from = Vector2.INF
		_play_cafe_call()


## Ellie's breakfast call (morning 2) or Alexander's queue call (morning 3).
func _play_cafe_call() -> void:
	_player.lock_movement()
	MapManager.cutscene_active = true   # keeps the menu shut for the call
	var call := PhoneCall.play_from_data(self, _call_id)
	if call != null and not call.is_finished():
		await call.finished
	if not is_inside_tree():
		return
	if _call_id == CAFE_CALL_ID:
		GameState.set_flag(CafeBreakfastCutscene.CALL_DONE_FLAG)
	else:
		RegistrationReminders.reminder_played(_call_id)
	MapManager.cutscene_active = false
	_player.unlock_movement()


## The taxi intro walks the player in through the front door.
func _play_note_through_door() -> void:
	_player.lock_movement()
	await get_tree().create_timer(NOTE_LOOK_BACK_DELAY).timeout
	if not is_inside_tree():
		return
	_player.set_direction("down")
	MapManager.show_message_then(NOTE_FOUND_TEXT, _read_note)


func _read_note() -> void:
	# MapManager's OK runs a pending callback INSTEAD of dismissing the panel, so the box
	# is closed by hand -- and that hands movement back, so it is taken away again.
	MapManager._hide_message()
	_player.lock_movement()
	_player.set_direction("up")
	var note := NoteOverlay.show_on(_ui_layer)
	await note.closed
	# Dismissing this hands movement back (MapManager._hide_message).
	MapManager._show_message_with_ok(NOTE_AFTER_TEXT)


func _scene_setup():
	_apply_moved_in_state()

# The scene still holds the old "Moving In" layer and its box collisions; the player
# lives here already, so only the furnished "Post Move In" set is ever shown.
func _apply_moved_in_state() -> void:
	var moving_in_layer := $DOWNSTAIRS.get_node_or_null("Moving In")
	if moving_in_layer != null:
		moving_in_layer.visible = false
	var post_move_in_visual := $DOWNSTAIRS.get_node_or_null("Post Move In")
	if post_move_in_visual != null:
		post_move_in_visual.visible = true

	var col := get_node_or_null("Collision Objects")
	if col != null:
		var col_moving := col.get_node_or_null("Moving In")
		if col_moving != null:
			col_moving.queue_free()

func _on_before_door_transition(_body: Node2D, target: String) -> bool:
	# The arrival night: the player has only just got home, and the bed is the way on.
	if not target.contains("Upstairs") and GameState.is_arrival_night():
		MapManager._show_message_with_ok(GameState.ARRIVAL_DOOR_TEXT)
		return false
	if not target.contains("Upstairs") and GymChampionCutscene.too_tired_to_leave():
		MapManager.show_player_thought(GymChampionCutscene.DOOR_TEXT)
		return false
	if not target.contains("Upstairs") and _pass_twinkle != null:
		_pick_up_pass()
		return false
	return true

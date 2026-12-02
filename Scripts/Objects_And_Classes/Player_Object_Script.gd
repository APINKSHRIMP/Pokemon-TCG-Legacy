extends CharacterBody2D

# ============================================================
# PLAYER CHARACTER
# ============================================================

signal interact_pressed(opponent)
signal npc_interact_pressed(npc)
signal pokemon_interact_pressed(pokemon)

# Groups the InteractionArea treats as something Space can talk to.
## "bed_spots_talkable": a bedroom bed space Space can change (PokemonBedSpot).
## "evo_item_pickups_talkable": an evolution item lying on the ground (EvoItemPickup).
const INTERACT_GROUPS := ["opponents", "npcs", "pokemon", "bed_spots_talkable", "evo_item_pickups_talkable"]

@export var move_speed: float = 160.0
# Speed/animation multiplier while Shift is held. The debug value is used instead while
# debug mode is on (Debug_Mode.gd) — 10x is a testing convenience for crossing the map
# quickly, not a play speed, so a release build gets the 2x the code has always described.
@export var run_multiplier: float = 2.0
## Walk speed while sneaking (Ctrl), as a fraction of the normal walk.
const SNEAK_MULTIPLIER := 0.45
## Walk speed with the BUG NET out (crouched, Space held), as a fraction of the CROUCH speed
## (user 2026-12-01: half again).
const NET_OUT_MULTIPLIER := 0.5
@export var debug_run_multiplier: float = 2.0   # was 10.0 (2026-11-05: back to the normal run speed)

var current_direction: String = "down"
var is_moving: bool = false
## False while the player is held still. Reading it ALSO says false while MapManager holds a
## hard input lock (a medal waiting to be shown, an evolution), whatever anyone last wrote:
## the message box sets it back to true when a line closes, and that must not let the player
## walk, talk or open a menu in the gap before the medal screen. Everything gated on can_move
## (movement, Space, click-to-walk, zoom, the debug keys, the phone map) is gated on that too.
var can_move: bool = true:
	get:
		return _can_move_raw and not MapManager.is_hard_locked()
	set(value):
		_can_move_raw = value
var _can_move_raw: bool = true
## Lets the mouse wheel keep zooming while the player is locked. Set by the fishing
## minigame, which freezes movement for a minute at a time and still wants the player to
## be able to pull the camera in on the bobber. Nothing else should set it.
var zoom_while_locked: bool = false

# All interactables currently overlapping the InteractionArea (opponents + npcs)
var _nearby_candidates: Array = []
# The currently prioritised candidate (closest) — the only one showing a bubble
var _active_candidate: Node = null

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_area: Area2D = $InteractionArea
@onready var camera: Camera2D = $Camera2D
## The camera's zoom as the scene sets it (2.5x) is the widest view the player ever
## gets: the wheel can zoom in from there, never out past it. Distances the user
## quotes "on screen" are at this zoom.
@onready var _widest_zoom: Vector2 = camera.zoom
## DEBUG MODE ONLY: how far out the wheel may go instead (the floor before the
## widest-view lock was added). Smaller = further out.
const DEBUG_WIDEST_ZOOM := Vector2(0.5, 0.5)

func lock_movement():
	can_move = false
	velocity = Vector2.ZERO
	# Settle the walk cycle HERE rather than leaving it to the next _physics_process.
	# That branch only runs `if is_moving`, and it forces idle_ and speed_scale 1.0 --
	# so locking the player mid-stride left a live is_moving flag that fired ONE FRAME
	# LATER and wiped out whatever animation had been set in between. A cutscene that
	# takes control of a running player and immediately walks them somewhere
	# (Cutscene.player_walk_to) had its walk animation killed on the very next frame,
	# and the player slid into position instead.
	if is_moving:
		is_moving = false
		if animated_sprite != null:
			animated_sprite.speed_scale = 1.0
			animated_sprite.play("idle_" + current_direction)

func unlock_movement():
	can_move = true

func get_current_direction() -> String:
	return current_direction

func set_direction(direction: String):
	current_direction = direction
	animated_sprite.play("idle_" + current_direction)

# ISSUE #58: turn the player to face a target position (an NPC/opponent) when interacting, mirroring
# the way the NPC turns to face the player. Uses the dominant axis of the offset.
# The target must be a GLOBAL position: actors are children of the map's NPCS/OPPONENTS container,
# which is not always at the origin (the two marts offset theirs by 121,59), so their local positions
# are not comparable with the player's.
func face_toward(target_position: Vector2):
	var diff = target_position - global_position
	if abs(diff.x) > abs(diff.y):
		set_direction("right" if diff.x > 0 else "left")
	else:
		set_direction("down" if diff.y > 0 else "up")

func _ready():
	add_to_group("player")

	var file = FileAccess.open(GameState.PLAYER_CURRENT_DATA_PATH, FileAccess.READ)
	var player_data = JSON.parse_string(file.get_as_text())
	file.close()

	var sprite_name = player_data["sprite"]
	animated_sprite.sprite_frames = SpriteSheetLoader.load_sprite_frames(sprite_name)
	animated_sprite.play("idle_down")
	animated_sprite.scale = Vector2(0.5, 0.5)
	animated_sprite.frame_changed.connect(_on_walk_frame)

	# ISSUE #82 FIX: these four steps used to be orphaned INSIDE refresh_sprite() (that function was
	# accidentally inserted mid-_ready(), so everything below it silently became part of it). With the
	# signals never connected, no interaction bubble appeared and spacebar did nothing.
	interaction_area.body_entered.connect(_on_interaction_area_body_entered)
	interaction_area.body_exited.connect(_on_interaction_area_body_exited)

	if GameState.returning_from_battle:
		position = GameState.player_position

	# Seed candidates from bodies already overlapping on spawn (battle return case)
	call_deferred("_seed_existing_overlaps")

# ============================================================
# FOOTSTEPS
# ============================================================
# A step sound each time a foot lands in the walk cycle (frames 1 and 3 of the four), so
# running steps come faster on their own. Silent until FOOTSTEP_SFX_PATH exists -- drop
# the chosen .ogg in there (and let the editor import it) and every walk picks it up.
## TWEAKABLE — the sound, and which walk frames are footfalls.
const FOOTSTEP_SFX_PATH := "res://Audio/SFX/Footsteps/footstep.ogg"
const FOOTSTEP_FRAMES := [1, 3]
## A little random pitch per step so a walk doesn't sound like one sample on repeat.
const FOOTSTEP_PITCH_MIN := 0.92
const FOOTSTEP_PITCH_MAX := 1.08
static var _footstep_stream: AudioStream = null
static var _footstep_checked: bool = false

func _on_walk_frame() -> void:
	if not animated_sprite.animation.begins_with("walk_") or not (animated_sprite.frame in FOOTSTEP_FRAMES):
		return
	if not _footstep_checked:
		_footstep_checked = true
		if ResourceLoader.exists(FOOTSTEP_SFX_PATH):
			_footstep_stream = load(FOOTSTEP_SFX_PATH)
	if _footstep_stream != null:
		SoundManagerScript.play_sfx(_footstep_stream, randf_range(FOOTSTEP_PITCH_MIN, FOOTSTEP_PITCH_MAX))

# ISSUE #53: the overworld map is no longer reloaded when a sub-menu closes, so a costume change made
# in the Costume menu has to be pushed onto the live player node instead of arriving via _ready().
func refresh_sprite() -> void:
	var file := FileAccess.open(GameState.PLAYER_CURRENT_DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var player_data = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(player_data) != TYPE_DICTIONARY or not player_data.has("sprite"):
		return
	var new_frames = SpriteSheetLoader.load_sprite_frames(player_data["sprite"])
	if new_frames == null:
		return
	animated_sprite.sprite_frames = new_frames
	animated_sprite.play("idle_" + current_direction)

func _seed_existing_overlaps():
	if not is_instance_valid(interaction_area):
		return
	for body in interaction_area.get_overlapping_bodies():
		if _is_interactable_body(body):
			if not _nearby_candidates.has(body):
				_nearby_candidates.append(body)
	_update_active_candidate()

func _physics_process(_delta):
	_update_net()
	if not can_move:
		velocity = Vector2.ZERO
		if is_moving:
			animated_sprite.speed_scale = 1.0
			animated_sprite.play("idle_" + current_direction)
			is_moving = false
		# Still reconcile bubbles while frozen (e.g. during messagebox)
		_update_active_candidate()
		return

	var input_direction = Vector2.ZERO
	_touch_update()

	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		input_direction.y -= 1
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		input_direction.y += 1
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		input_direction.x -= 1
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		input_direction.x += 1

	input_direction = input_direction.normalized()
	# TOUCH / MOUSE DRAG: the finger's direction wins over nothing pressed.
	if input_direction == Vector2.ZERO and _touch_dir != Vector2.ZERO:
		input_direction = _touch_dir

	# Hold Shift to run: doubles movement speed and the walk animation cycle (debug mode used to be 10x; it is 2x too now)
	var is_running: bool = UIInput.is_run_held()   # Shift or pad L1 - the zoom button everywhere else
	# ...or a double tap and drag.
	is_running = is_running or (_touch_dir != Vector2.ZERO and _touch_run)
	var active_run_multiplier: float = debug_run_multiplier if DebugMode.is_enabled() else run_multiplier
	var speed_scale: float = active_run_multiplier if is_running else 1.0
	# FOLLOWING POKÉMON: hold Ctrl to sneak -- slow, and skittish Pokémon let you get close
	# (Pokemon_Skittish.SNEAK_SCARE_DISTANCE). Running wins if both are held.
	if not is_running and is_sneaking():
		speed_scale = SNEAK_MULTIPLIER
		if _net != null and is_instance_valid(_net) and _net.is_raised():
			speed_scale *= NET_OUT_MULTIPLIER
	# ISSUE #35: the global overworld walking-speed multiplier scales both walk and run (Options: slow
	# 0.8, standard 1.0, fast 1.2).
	var walk_mult: float = GameState.overworld_walking_speed

	if input_direction != Vector2.ZERO:
		velocity = input_direction * move_speed * speed_scale * walk_mult
		is_moving = true
		_update_direction(input_direction)
		animated_sprite.speed_scale = speed_scale * walk_mult
		animated_sprite.play("walk_" + current_direction)
	else:
		velocity = Vector2.ZERO
		if is_moving:
			animated_sprite.speed_scale = 1.0
			animated_sprite.play("idle_" + current_direction)
			is_moving = false

	move_and_slide()

	# Recompute closest candidate each frame so priority follows player movement
	_update_active_candidate()

# ============================================================
# TOUCH / MOUSE DRAG MOVEMENT
# ============================================================
# For playing by finger (a phone streaming the game) - works with a mouse too.
#   PRESS AND DRAG on the map: walk toward where the finger has moved from where it landed,
#     like a floating thumbstick. Keep holding to keep walking; slide round to change
#     direction (past TOUCH_RADIUS the anchor follows the finger, so reversing is quick).
#     Lift to stop.
#   DOUBLE TAP, THEN DRAG: run.
#   SINGLE TAP: Space - talk / interact. Sent TOUCH_DOUBLE_TAP seconds after the tap, so a tap
#     that turns out to be the first half of a double tap never starts a conversation.
# Release is POLLED (Input.is_mouse_button_pressed), not waited for as an event: a release
# over a menu or swallowed by a gesture would otherwise leave the player walking forever.
# TWEAKABLE:
const TOUCH_DEADZONE := 22.0       # px the finger must move before walking starts
const TOUCH_RADIUS := 110.0        # px the anchor trails behind the finger at most
const TOUCH_TAP_TIME := 0.25       # a press shorter than this that didn't move is a tap
const TOUCH_DOUBLE_TAP := 0.28     # seconds between taps that make a double tap
const TOUCH_DOUBLE_TAP_PX := 70.0  # ...and how close together they must land

var _touch_on := false
var _touch_origin := Vector2.ZERO
var _touch_press_ms := 0
var _touch_moved := false
var _touch_run := false
var _touch_dir := Vector2.ZERO
var _touch_last_tap_ms := -100000
var _touch_last_tap_pos := Vector2.ZERO
var _touch_pending_tap_ms := -1
var _touch_pos := Vector2.ZERO     # the finger, from the input events (see _input)


func _touch_begin(pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	_touch_on = true
	_touch_origin = pos
	_touch_pos = pos
	_touch_press_ms = now
	_touch_moved = false
	_touch_dir = Vector2.ZERO
	# The second press of a double tap: this drag runs, and the first tap was not an interact.
	_touch_run = now - _touch_last_tap_ms <= int(TOUCH_DOUBLE_TAP * 1000.0) \
		and pos.distance_to(_touch_last_tap_pos) <= TOUCH_DOUBLE_TAP_PX
	_touch_pending_tap_ms = -1


func _touch_update() -> void:
	var now := Time.get_ticks_msec()
	# A tap that was not followed by a second one: interact (Space).
	if _touch_pending_tap_ms >= 0 and now - _touch_pending_tap_ms > int(TOUCH_DOUBLE_TAP * 1000.0):
		_touch_pending_tap_ms = -1
		if can_move:
			var down := InputEventAction.new()
			down.action = "ui_accept"
			down.pressed = true
			Input.parse_input_event(down)
			var up := InputEventAction.new()
			up.action = "ui_accept"
			up.pressed = false
			Input.parse_input_event(up)
	if not _touch_on:
		return
	if not can_move:
		_touch_on = false
		_touch_dir = Vector2.ZERO
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Lifted. A short press that never moved is a tap.
		if not _touch_moved and now - _touch_press_ms <= int(TOUCH_TAP_TIME * 1000.0):
			_touch_last_tap_ms = now
			_touch_last_tap_pos = _touch_origin
			_touch_pending_tap_ms = now
		_touch_on = false
		_touch_dir = Vector2.ZERO
		return
	var v: Vector2 = _touch_pos - _touch_origin
	if v.length() < TOUCH_DEADZONE:
		_touch_dir = Vector2.ZERO
		return
	_touch_moved = true
	_touch_dir = v.normalized()
	if v.length() > TOUCH_RADIUS:
		_touch_origin = _touch_pos - _touch_dir * TOUCH_RADIUS


## The finger is followed through the input events themselves (not the OS cursor, which a
## stream or touch screen need not move). _input, not _unhandled_input, so a HUD control the
## finger slides over cannot hide the motion.
func _input(event: InputEvent) -> void:
	if _touch_on and event is InputEventMouseMotion:
		_touch_pos = (event as InputEventMouseMotion).position


func _update_direction(direction: Vector2):
	if abs(direction.x) > abs(direction.y):
		current_direction = "right" if direction.x > 0 else "left"
	else:
		current_direction = "down" if direction.y > 0 else "up"

func _unhandled_input(event):
	if event.is_action_pressed("ui_accept"):
		# Space/Enter forward to MapManager whenever a dialog owns the screen —
		# the message box itself, the deck-validation popup, or a gift reveal
		# still animating. Accept answers YES on a Yes/No question.
		if MapManager.wants_message_input():
			# ISSUE #52 FIX: consume the input BEFORE handling. Answering "yes"
			# (e.g. opening the shop) triggers a scene change that frees this
			# player node, after which get_viewport() returns null and
			# set_input_as_handled() crashes. Grab the viewport first and guard.
			var vp = get_viewport()
			if vp != null:
				# Consume so dismissing a dialog can't re-trigger an interactable
				# the player happens to be standing on this same frame.
				vp.set_input_as_handled()
			MapManager.handle_message_accept()
			return

		# ISSUE #82 FIX: gate the interact emit on can_move, for the same reason the mouse-wheel zoom
		# below is gated. Since ISSUE #53 the map stays loaded underneath menu/sub-menu overlays and the
		# player is merely lock_movement()'d, so an unconsumed Space/Enter inside the deck builder fell
		# through to here and could start a battle with whoever the player happened to be standing next
		# to. The message-panel branch above stays ungated — dialogue is handled while frozen by design.
		if not can_move:
			return
		# BUG NET: Space while crouched is the net (_update_net), never a talk.
		if UIInput.is_sneak_held():
			get_viewport().set_input_as_handled()
			return

		# DEBUG SUPER FOOD: standing on any Pokémon (flyers, bugs, burrowers... too) offers to
		# make it your follower, ahead of whoever else is in talk range.
		if FollowingPokemon.has_super_food():
			var super_target := FollowingPokemon.super_food_target(self)
			if super_target != null:
				var vp_sf = get_viewport()
				if vp_sf != null:
					vp_sf.set_input_as_handled()
				MapManager.offer_super_food(super_target)
				return

		if _active_candidate != null and is_instance_valid(_active_candidate):
			if _active_candidate.is_in_group("opponents"):
				interact_pressed.emit(_active_candidate)
			elif _active_candidate.is_in_group("npcs"):
				npc_interact_pressed.emit(_active_candidate)
			elif _active_candidate.is_in_group("pokemon"):
				pokemon_interact_pressed.emit(_active_candidate)
			elif _active_candidate is PokemonBedSpot:
				(_active_candidate as PokemonBedSpot).interact()
			elif _active_candidate is EvoItemPickup:
				(_active_candidate as EvoItemPickup).interact()

	if event is InputEventMouseButton:
		# TOUCH / MOUSE DRAG: a left press on the open map (nothing on screen took it) starts the
		# drag-to-walk / tap-to-interact gesture - see _touch_update().
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and can_move \
				and not MapManager.overworld_paused \
				and not (MapManager.message_panel != null and MapManager.message_panel.visible):
			_touch_begin(event.position)
		if event.pressed:
			if MapManager.message_panel != null and MapManager.message_panel.visible:
				# ISSUE #137 FIX: a wheel notch is an InputEventMouseButton with pressed == true, so
				# scrolling anywhere on the map used to dismiss the message the player was reading.
				# Swallow the scroll instead (it must not fall through to the camera zoom below either,
				# which would silently zoom the map behind the box).
				if UIInput.is_scroll(event):
					return
				MapManager.handle_message_click()
				return
			# ISSUE #82: don't let the mouse wheel zoom the overworld camera while the player is locked
			# — i.e. while a menu/sub-menu overlay (deck/card/coin/sleeves) is open on top of the still-
			# loaded map. Scroll events fall THROUGH those sub-menu Controls to this _unhandled_input, so
			# without this guard scrolling a card/deck list zoomed the map underneath, only visible on
			# return. Movement keys were already gated on can_move; the zoom was not.
			if not can_move and not zoom_while_locked:
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom + Vector2(0.05, 0.05)).clamp(_zoom_floor(), Vector2(10, 10))
				_apply_camera_room()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom - Vector2(0.05, 0.05)).clamp(_zoom_floor(), Vector2(10, 10))
				_apply_camera_room()

## ISSUE #297: true while Space/Enter would talk to someone (an NPC, opponent or
## Pokemon). The FishingZone asks this first - talking always beats casting.
## `skip_follower`: your own following Pokémon doesn't count (it is ALWAYS in range, so a
## fishing spot asking without it never cast while you had a follower - user 2026-12-01).
func has_interact_candidate(skip_follower: bool = false) -> bool:
	if _active_candidate == null or not is_instance_valid(_active_candidate):
		return false
	if skip_follower and (_active_candidate is PokemonFollower or _active_candidate.is_in_group("follower")):
		return false
	return true

# ── Camera room (interiors) ─────────────────────────────────────────────────
# An interior keeps the camera inside the room (BaseMapScene._apply_camera_room() hands
# the rect over). On an axis where the view is WIDER than the room the camera is pinned
# to the room's middle rather than to its left/top edge, which is what Camera2D does by
# itself when the limits are narrower than the screen. Re-run on every zoom, since
# zooming in is what lets the camera move about a small room at all.
var _camera_room: Rect2 = Rect2()
## TWEAKABLE -- on an axis where the room is SMALLER than the view, the camera is not pinned
## dead centre: it may drift up to this many world px either way to follow the player, so
## walking about a small room still feels like the camera is with you. The room stays all
## (or nearly all) on screen.
const CAMERA_ROOM_SLACK := 28.0


## `room` in world px; an empty rect turns the limits off (the outdoor maps).
func set_camera_room(room: Rect2) -> void:
	_camera_room = room
	_apply_camera_room()


func _apply_camera_room() -> void:
	if camera == null:
		return
	if _camera_room.size == Vector2.ZERO:
		camera.limit_enabled = false
		return
	var view: Vector2 = get_viewport().get_visible_rect().size / camera.zoom
	var lo: Vector2 = _camera_room.position
	var hi: Vector2 = _camera_room.end
	for axis in 2:
		if hi[axis] - lo[axis] < view[axis]:
			var mid: float = (lo[axis] + hi[axis]) * 0.5
			lo[axis] = mid - view[axis] * 0.5 - CAMERA_ROOM_SLACK
			hi[axis] = mid + view[axis] * 0.5 + CAMERA_ROOM_SLACK
	camera.limit_left = int(floor(lo.x))
	camera.limit_top = int(floor(lo.y))
	camera.limit_right = int(ceil(hi.x))
	camera.limit_bottom = int(ceil(hi.y))
	camera.limit_enabled = true


## The widest zoom the wheel allows: the scene's own view normally, much wider in debug mode.
func _zoom_floor() -> Vector2:
	return DEBUG_WIDEST_ZOOM if DebugMode.is_enabled() else _widest_zoom

## Ctrl (pad RB) held on the open map: creeping up on a skittish Pokémon (see the sneak note
## in _physics_process) with the BUG NET raised. Ctrl+F / Ctrl+N stay the placement tool's.
func is_sneaking() -> bool:
	return can_move and UIInput.is_sneak_held()

# ============================================================
# BUG NET (2026-11-29, reworked 2026-12-01) -- see Bug_Net.gd
# ============================================================
# Hold Ctrl / pad RB: CROUCH -- slow, and skittish Pokémon let you get close. No net yet.
# While crouched, PRESS and hold Space / pad A: the net comes out in your right hand (and
# you creep at half the crouch speed). Let go of Space: swing it. Let go of Ctrl first:
# the net goes away again, no swing. Space only counts when it is pressed AFTER the crouch
# began (holding Space and then pressing Ctrl does nothing). The player is held still for
# the swing; a catch hands over to MapManager.net_caught (messages, the food roll), which
# puts the net away at the end. Anything that takes control away mid-hold (a message, a
# menu, a cutscene) just lowers the net -- no swing.
var _net: BugNet = null
## Space / A was held last frame (the net needs a fresh PRESS while crouched).
var _accept_was_held: bool = false

func _update_net() -> void:
	var accept_held := UIInput.is_accept_held()
	var pressed_now := accept_held and not _accept_was_held
	_accept_was_held = accept_held
	if _net != null and _net.is_busy():
		return
	var crouched: bool = can_move and UIInput.is_sneak_held()
	var raised: bool = _net != null and is_instance_valid(_net) and _net.is_raised()
	if not raised:
		if crouched and pressed_now:
			if _net == null or not is_instance_valid(_net):
				_net = BugNet.make_for(self)
			_net.raise(current_direction)
		return
	if not crouched:
		_net.put_away()          # Ctrl let go (or control taken away): no swing
	elif not accept_held:
		_swing_net()             # Space let go while still crouched: swing
	else:
		_net.set_pose(current_direction)


func _swing_net() -> void:
	lock_movement()
	_net.swing(current_direction)
	var caught = await _net.swing_done
	if not is_instance_valid(self):
		return
	if caught != null and is_instance_valid(caught):
		MapManager.net_caught(caught, _net)
	else:
		unlock_movement()


## BUG NET: wild Pokémon are caught with the net, not talked to, so Space skips them (and
## they show no bubble). Your follower and the Pokémon at home still answer Space.
func _is_wild_pokemon(body: Node) -> bool:
	if not (body is OverworldPokemon) or not body.is_in_group("pokemon"):
		return false
	if body is PokemonFollower or body is PokemonHomeWanderer or body.is_in_group("follower"):
		return false
	return str((body as OverworldPokemon).pokemon_id) == ""

func _is_interactable_body(body: Node) -> bool:
	if _is_wild_pokemon(body):
		return false
	for group in INTERACT_GROUPS:
		if body.is_in_group(group):
			return true
	return false

func _on_interaction_area_body_entered(body: Node2D):
	if _is_interactable_body(body):
		if not _nearby_candidates.has(body):
			_nearby_candidates.append(body)
		_update_active_candidate()

func _on_interaction_area_body_exited(body: Node2D):
	_nearby_candidates.erase(body)
	if body.has_method("hide_bubble"):
		body.hide_bubble()
	if body == _active_candidate:
		_active_candidate = null
	_update_active_candidate()

# ------------------------------------------------------------
# Priority: closest candidate wins — only it shows a bubble
# ------------------------------------------------------------
func _update_active_candidate():
	# Purge invalid refs
	# The group check drops a Pokémon that stopped being talkable while still in
	# range -- a skittish Pokémon leaves the "pokemon" group the moment it bolts.
	_nearby_candidates = _nearby_candidates.filter(func(n): return is_instance_valid(n) and _is_interactable_body(n))

	if _nearby_candidates.is_empty():
		_active_candidate = null
		return

	var closest: Node = null
	var closest_dist_sq: float = INF
	for n in _nearby_candidates:
		var d_sq: float = global_position.distance_squared_to(n.global_position)
		# Your own following Pokémon is always next to you: anyone else in range wins.
		if n.is_in_group("follower"):
			d_sq += 1.0e8
		if d_sq < closest_dist_sq:
			closest_dist_sq = d_sq
			closest = n

	# Hide bubbles on everyone except the closest
	for n in _nearby_candidates:
		if n == closest:
			continue
		if n.has_method("hide_bubble"):
			n.hide_bubble()

	# Always show on the active one (handles re-entry after battle + re-prioritisation)
	if closest != null and closest.has_method("show_bubble"):
		closest.show_bubble()

	_active_candidate = closest

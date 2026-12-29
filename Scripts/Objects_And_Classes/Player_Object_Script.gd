extends CharacterBody2D

# ============================================================
# PLAYER CHARACTER
# ============================================================

signal interact_pressed(opponent)
signal npc_interact_pressed(npc)
signal pokemon_interact_pressed(pokemon)

# Groups the InteractionArea treats as something Space can talk to.
## "bed_spots_talkable": a bedroom bed space Space can change (PokemonBedSpot).
const INTERACT_GROUPS := ["opponents", "npcs", "pokemon", "bed_spots_talkable", "evo_item_pickups_talkable",
	HouseDoll.GROUP]

@export var move_speed: float = 160.0
# Speed/animation multiplier while Shift is held.
@export var run_multiplier: float = 2.0
## Walk speed while sneaking (Ctrl), as a fraction of the normal walk.
const SNEAK_MULTIPLIER := 0.45
const NET_OUT_MULTIPLIER := 0.5
@export var debug_run_multiplier: float = 2.0

var current_direction: String = "down"
var is_moving: bool = false
## False while the player is held still. Reading it ALSO says false while MapManager holds a
## hard input lock (a medal waiting to be shown, an evolution), whatever anyone last wrote: the
## message box sets it back to true when a line closes, and that must not let the player walk,
## talk or open a menu in the gap before the medal screen.
var can_move: bool = true:
	get:
		return _can_move_raw and not MapManager.is_hard_locked()
	set(value):
		_can_move_raw = value
var _can_move_raw: bool = true

# All interactables currently overlapping the InteractionArea (opponents + npcs)
var _nearby_candidates: Array = []
# The currently prioritised candidate (closest) — the only one showing a bubble
var _active_candidate: Node = null

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_area: Area2D = $InteractionArea
@onready var camera: Camera2D = $Camera2D
## DEBUG MODE ONLY: how far out the wheel may go instead (the floor before the
## widest-view lock was added).
const DEBUG_WIDEST_ZOOM := Vector2(0.5, 0.5)

func lock_movement():
	can_move = false
	velocity = Vector2.ZERO
	# Settle the walk cycle HERE rather than leaving it to the next _physics_process.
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

# Uses the dominant axis of the offset.
func face_toward(target_position: Vector2):
	var diff = target_position - global_position
	if abs(diff.x) > abs(diff.y):
		set_direction("right" if diff.x > 0 else "left")
	else:
		set_direction("down" if diff.y > 0 else "up")

func _ready():
	add_to_group("player")

	var sprite_name := String(GameState.current_data().get("sprite", ""))
	animated_sprite.sprite_frames = SpriteSheetLoader.load_sprite_frames(sprite_name)
	animated_sprite.play("idle_down")
	animated_sprite.scale = Vector2(0.5, 0.5)
	animated_sprite.frame_changed.connect(_on_walk_frame)

	# With the signals never connected, no interaction bubble appeared and spacebar did nothing.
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
# running steps come faster on their own.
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

func refresh_sprite() -> void:
	var player_data := GameState.current_data()
	if not player_data.has("sprite"):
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

	var is_running: bool = UIInput.is_run_held()   # Shift or pad L1 - the zoom button everywhere else
	# ...or a double tap and drag.
	is_running = is_running or (_touch_dir != Vector2.ZERO and _touch_run)
	var active_run_multiplier: float = debug_run_multiplier if DebugMode.is_enabled() else run_multiplier
	var speed_scale: float = active_run_multiplier if is_running else 1.0
	# FOLLOWING POKÉMON: hold Ctrl to sneak -- slow, and skittish Pokémon let you get close
	# (Pokemon_Skittish.SNEAK_SCARE_DISTANCE).
	if not is_running and is_sneaking():
		speed_scale = SNEAK_MULTIPLIER
		if _net != null and is_instance_valid(_net) and _net.is_raised():
			speed_scale *= NET_OUT_MULTIPLIER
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
		# Lifted.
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
		# still animating.
		if MapManager.wants_message_input():
			# Answering "yes" (e.g. opening the shop) triggers a scene change
			# that frees this player node, after which get_viewport() returns
			# null and set_input_as_handled() crashes.
			var vp = get_viewport()
			if vp != null:
				# Consume so dismissing a dialog can't re-trigger an interactable
				# the player happens to be standing on this same frame.
				vp.set_input_as_handled()
			MapManager.handle_message_accept()
			return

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
			# A fisher mid-catch (NpcFishCatch) can't be talked to.
			if _active_candidate.get("fish_catch_busy") == true:
				return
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
			elif _active_candidate is HouseDoll:
				(_active_candidate as HouseDoll).interact()

	if event is InputEventMouseButton:
		# TOUCH / MOUSE DRAG: a left press on the open map (nothing on screen took it) starts the
		# drag-to-walk / tap-to-interact gesture - see _touch_update().
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT and can_move \
				and not MapManager.overworld_paused \
				and not (MapManager.message_panel != null and MapManager.message_panel.visible):
			_touch_begin(event.position)
		if event.pressed:
			if MapManager.message_panel != null and MapManager.message_panel.visible:
				# Swallow the scroll instead (it must not fall through to the camera zoom below either,
				# which would silently zoom the map behind the box).
				if UIInput.is_scroll(event):
					return
				MapManager.handle_message_click()
				return
			# Developer-only: a player zooms with the phone's camera.
			if not can_move or not DebugMode.is_enabled():
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom + Vector2(0.05, 0.05)).clamp(DEBUG_WIDEST_ZOOM, Vector2(10, 10))
				_apply_camera_room()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom - Vector2(0.05, 0.05)).clamp(DEBUG_WIDEST_ZOOM, Vector2(10, 10))
				_apply_camera_room()

## The signs ask this first: looking straight at somebody talks to them, not to the wall behind.
func faces_a_person() -> bool:
	if not has_interact_candidate() or not (_active_candidate.is_in_group("npcs") or _active_candidate.is_in_group("opponents")):
		return false
	var ahead: Vector2 = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}[current_direction]
	return ahead.dot(global_position.direction_to((_active_candidate as Node2D).global_position)) > 0.7


## The FishingZone asks this first - talking always beats casting.
func has_interact_candidate(skip_follower: bool = false) -> bool:
	if _active_candidate == null or not is_instance_valid(_active_candidate):
		return false
	if skip_follower and (_active_candidate is PokemonFollower or _active_candidate.is_in_group("follower")):
		return false
	return true

# ── Camera room (interiors) ─────────────────────────────────────────────────
# An interior keeps the camera inside the room (BaseMapScene._apply_camera_room() hands
# the rect over).
var _camera_room: Rect2 = Rect2()
## The room stays all (or nearly all) on screen.
const CAMERA_ROOM_SLACK := 28.0


## Where the camera's middle ends up when it looks at `at`. Its limits hold it; an offset (a cutscene, fishing, the
## phone's camera) doesn't know them, so offsets are worked out between two of these.
func camera_middle(at: Vector2) -> Vector2:
	if not camera.limit_enabled:
		return at
	var half: Vector2 = get_viewport().get_visible_rect().size / camera.zoom * 0.5
	return at.clamp(Vector2(camera.limit_left, camera.limit_top) + half,
		Vector2(camera.limit_right, camera.limit_bottom) - half)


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



## Ctrl (pad RB) held on the open map: creeping up on a skittish Pokémon (see the sneak note
## in _physics_process) with the BUG NET raised.
func is_sneaking() -> bool:
	return can_move and UIInput.is_sneak_held()

# ============================================================
# ============================================================
# Hold Ctrl / pad RB: CROUCH -- slow, and skittish Pokémon let you get close.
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
		if crouched and pressed_now and not SecondPlayer.can_catch():
			MapManager.show_interactable_message(SecondPlayer.no_catching("no_net"))
		elif crouched and pressed_now:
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
## they show no bubble).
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

	# Nobody can be talked to while a scene plays.
	if MapManager.cutscene_active:
		for n in _nearby_candidates:
			if n.has_method("hide_bubble"):
				n.hide_bubble()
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

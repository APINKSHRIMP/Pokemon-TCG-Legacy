class_name WorldObjectBase
extends CharacterBody2D

# ============================================================
# WORLD OBJECT BASE
# ============================================================
# Shared movement and bubble logic for all in-world entities:
# NPCs, Opponents, and Shopkeepers.
#
# Supported movement patterns:
#   "idle_random"         - stands still, looks random directions
#   "idle_cycle"          - cycles walk frames (e.g. swimmers)
#   "idle_down/up/left/right" - locked facing direction
#   "idle_down/up/left/right_random" - primary dir with occasional glances
#   "route"               - walks a drawn route of points, with pauses and idle
#                           patterns between them (see ROUTE below)
#   "random_wander"       - short walks in random directions within a radius
# ============================================================

## npc_types that open the cosmetic shop screen with their shop_id's stock.
const SHELF_SELLER_TYPES := ["sleeve_seller", "costume_seller", "food_seller", "bed_seller",
	"theme_deck_seller", "doll_seller"]

var sprite: String = ""

# Movement config — set by MapManager before add_child
var movement_pattern: String = "idle_random"
## Walking speed (px/s) for routes and wanderers.
var patrol_speed: float = 60.0
var wander_radius: float = 200.0
## Half the width / height of a wanderer's BOX, centred on its home; ZERO = it wanders
## in the circle of wander_radius instead.
var wander_box: Vector2 = Vector2.ZERO
## The route's steps, as authored in the character file's `move.steps` (offsets from
## the character's `at`).
var route_steps: Array = []
## "loop" (after the last point, walk back to the start and go again) or
## "pingpong" (walk the points back in reverse, then forwards again) or
## "random" (after each point, walk straight to any other point of the route).
var route_mode: String = "loop"

# Internal movement state
var current_facing: String = "down"
var _restore_timer: SceneTreeTimer = null
var _glance_timer: SceneTreeTimer = null

var lock_facing: bool = false

# Optional per-actor override for the direction the PLAYER turns to when interacting with this actor
# ("up"/"down"/"left"/"right").
var interact_facing: String = ""

## Lines said one box each before the usual text (the character file's `lead_in`): an NPC's
## before its meet text, an opponent's before its Yes/No greeting.
var lead_in: Array = []
## A line in brackets that nobody says, once an NPC is done talking.
var after_note := ""

var _wander_origin: Vector2 = Vector2.ZERO
var _wander_target: Vector2 = Vector2.ZERO
var _is_wandering: bool = false
# Escape direction parked here after a collision aborts a wander attempt;
# the next _pick_wander_target consumes it so the entity steps away from
# whatever it just walked into instead of grinding in place.
var _blocked_dir: Vector2 = Vector2.ZERO

# Bubble
var _bubble_sprite: Sprite2D = null
const BUBBLE_Y_OFFSET: float = -19.0
const BUBBLE_Z_INDEX: int = 100

# Distance at which a nearby player halts movement.
var player_block_distance: float = 30.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var direction_timer: Timer = $DirectionTimer

const DIRECTIONS   = ["up", "down", "left", "right"]
const DIR_VECTORS  = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const WANDER_PROXIMITY_BUFFER: float = 30.0
const WANDER_MIN_STEP: float = 4.0
const FIXED_FACING_PATTERNS = ["idle_cycle", "idle_left", "idle_right", "idle_up", "idle_down"]

func _ready():
	animated_sprite.sprite_frames = SpriteSheetLoader.load_sprite_frames(sprite)
	animated_sprite.scale = Vector2(0.5, 0.5)
	animated_sprite.play("idle_down")
	_setup_bubble()
	_init_movement()
	# _init_movement resets the patrol leg to zero and re-anchors a wanderer's home
	# to wherever it happens to be standing.
	if has_meta("restore_movement"):
		apply_movement_state(get_meta("restore_movement"))
		remove_meta("restore_movement")
	if has_meta("restore_facing"):
		var rf := str(get_meta("restore_facing"))
		remove_meta("restore_facing")
		# never let a captured facing override a pattern that fixes the facing by design.
		var from_battle: bool = has_meta("face_player_on_spawn")
		if from_battle:
			remove_meta("face_player_on_spawn")
		if movement_pattern in FIXED_FACING_PATTERNS and not from_battle:
			pass   # keep the pattern's own facing
		elif rf != "" and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("idle_" + rf):
			current_facing = rf
			animated_sprite.play("idle_" + rf)
	set_process(false)
	_setup_fishing_rod()
	# / #483: the opponent just battled comes back held on the spot it was fought on, facing the player
	# (MapManager._face_battled_opponent turns it), and only goes back to its wander / patrol once the
	# player has stepped out of its interaction range - and never sooner than BATTLE_HOLD_MIN.
	if has_meta("battle_hold"):
		remove_meta("battle_hold")
		_start_battle_hold()


# ── held after a battle ───────────────────────────────────
const BATTLE_HOLD_MIN := 0.5
var _battle_hold: bool = false
var _battle_hold_t: float = 0.0

func _start_battle_hold() -> void:
	_set_fishing_paused(true)
	_battle_hold = true
	_battle_hold_t = 0.0
	velocity = Vector2.ZERO
	_is_wandering = false
	set_physics_process(false)
	if direction_timer != null:
		direction_timer.stop()
	set_process(true)


func _process(delta: float) -> void:
	if not _battle_hold:
		set_process(false)
		return
	_battle_hold_t += delta
	if _battle_hold_t < BATTLE_HOLD_MIN:
		return
	# Still in the player's interaction range (their InteractionArea lists us) = keep holding.
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty() and "_nearby_candidates" in players[0] and self in players[0]._nearby_candidates:
		return
	# Talking to us again (a message is up) = keep holding; resume_movement() runs when it closes.
	if MapManager.message_panel != null and MapManager.message_panel.visible:
		return
	_battle_hold = false
	set_process(false)
	resume_movement()


# ── Fishing characters ───────────────────────────────────────────────────────
# A character with `"fishing": true` in its data holds a rod in the same pose the
# player's rod rests in while waiting for a bite. Only while they face the way their
# idle_<dir> pattern pins them, and never while somebody is talking to them: talking
# (pause_and_face), freezing and the post-battle hold all put it away, and it comes
# back when they turn back to the water (_on_restore_facing, ~1 s after the talk ends).
var fishing: bool = false
var _fishing_rod: Sprite2D = null
var _fishing_paused: bool = false
## Now and then a fisher lands one of their own (NpcFishCatch). Nobody can talk to them
## while it plays.
var fish_catch_busy: bool = false
var _catch_timer: Timer = null

## The direction this character fishes or sits in -- the one its pattern pins.
func pinned_dir() -> String:
	match movement_pattern:
		"idle_down", "idle_down_random":   return "down"
		"idle_up", "idle_up_random":       return "up"
		"idle_left", "idle_left_random":   return "left"
		"idle_right", "idle_right_random": return "right"
	return ""


## Builds the rod exactly as Fishing_Minigame._build_rod / _apply_rod place the
## player's, at its rest (cast-out) angle.
func _setup_fishing_rod() -> void:
	var dir := pinned_dir()
	if not fishing:
		return
	if dir == "":
		push_warning("%s has fishing: true but pattern \"%s\" has no fishing direction -- no rod shown"
				% [name, movement_pattern])
		return
	_fishing_rod = make_rod(dir)
	add_child(_fishing_rod)
	_refresh_fishing_rod()
	_arm_fish_catch(NpcFishCatch.next_wait())


## A rod at its rest angle, for the hands of somebody facing `dir`.
static func make_rod(dir: String) -> Sprite2D:
	var vertical := dir == "up" or dir == "down"
	var rod := Sprite2D.new()
	rod.texture = FishingArt.rod_texture(vertical)
	rod.centered = false
	rod.offset = -FishingArt.rod_pivot(vertical)
	rod.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rod.z_as_relative = false
	rod.z_index = FishingMinigame.ROD_Z
	rod.position = FishingMinigame.HAND_OFFSET.get(dir, Vector2.ZERO)
	var s: float = FishingMinigame.ROD_SCALE
	rod.scale = Vector2(-s if dir == "left" else s, s)
	rod.rotation_degrees = float(FishingMinigame.ROD_REST_ANGLE.get(dir, 0.0))
	return rod


## Rod in hand and facing the water.
func rod_out() -> bool:
	return _fishing_rod != null and is_instance_valid(_fishing_rod) and _fishing_rod.visible


func _arm_fish_catch(wait: float) -> void:
	if _catch_timer == null:
		_catch_timer = Timer.new()
		_catch_timer.one_shot = true
		_catch_timer.timeout.connect(_on_catch_timer)
		add_child(_catch_timer)
	_catch_timer.start(wait)


func _on_catch_timer() -> void:
	if not NpcFishCatch.can_start(self):
		_arm_fish_catch(NpcFishCatch.retry_wait())
	elif not NpcFishCatch.play(self):
		_arm_fish_catch(NpcFishCatch.next_wait())


## NpcFishCatch takes over: frozen, no talk bubble, its own rod in their hands.
func begin_fish_catch() -> void:
	fish_catch_busy = true
	if _catch_timer != null:
		_catch_timer.stop()
	hide_bubble()
	freeze()


## Back to fishing, talkable again.
func end_fish_catch() -> void:
	fish_catch_busy = false
	resume_movement()
	if _restore_timer != null and is_instance_valid(_restore_timer) \
			and _restore_timer.timeout.is_connected(_on_restore_facing):
		_restore_timer.timeout.disconnect(_on_restore_facing)
		_on_restore_facing()
	_arm_fish_catch(NpcFishCatch.next_wait())
	for p in get_tree().get_nodes_in_group("player"):
		if p.has_method("_update_active_candidate"):
			p._update_active_candidate()


func _set_fishing_paused(paused: bool) -> void:
	_fishing_paused = paused
	_refresh_fishing_rod()


func _refresh_fishing_rod() -> void:
	if _fishing_rod == null or not is_instance_valid(_fishing_rod):
		return
	_fishing_rod.visible = not _fishing_paused and current_facing == pinned_dir()


# ── Sitting characters ───────────────────────────────────────────────────────
# A character with `"sitting": true` in its data is on a chair, bench or sunbed: they
# never turn to face backwards out of the seat. Someone behind them gets a look over the
# shoulder instead -- 90 degrees, to whichever side that person is further towards.
var sitting: bool = false

## The way to turn to look at a GLOBAL position.
func facing_toward(target_position: Vector2) -> String:
	var diff := target_position - global_position
	var horizontal := "right" if diff.x > 0 else "left"
	var vertical := "down" if diff.y > 0 else "up"
	var facing := horizontal if absf(diff.x) > absf(diff.y) else vertical
	var seat_dir := pinned_dir() if sitting else ""
	if seat_dir == "" or DIR_VECTORS[facing] != -DIR_VECTORS[seat_dir]:
		return facing
	return vertical if facing == horizontal else horizontal

# ============================================================
# MOVEMENT HELPERS
# ============================================================

func _primary_dir_for_pattern() -> String:
	match movement_pattern:
		"idle_down_random":  return "down"
		"idle_up_random":    return "up"
		"idle_left_random":  return "left"
		"idle_right_random": return "right"
	return "down"

func _glance_dirs_for_pattern() -> Array:
	match movement_pattern:
		"idle_down_random", "idle_up_random":    return ["left", "right"]
		"idle_left_random", "idle_right_random": return ["up", "down"]
	return ["left", "right"]

func _is_player_blocking() -> bool:
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return false
	return global_position.distance_to(players[0].global_position) < player_block_distance

# Returns the cardinal direction AWAY from the nearest entity within the
# proximity buffer, or Vector2.ZERO when there is nothing to avoid.
func _wander_proximity_escape() -> Vector2:
	var nearest_blocker: Node = null
	var nearest_d: float = WANDER_PROXIMITY_BUFFER
	for group_name in ["npcs", "opponents"]:
		for other in get_tree().get_nodes_in_group(group_name):
			if other == self or not is_instance_valid(other):
				continue
			var d: float = position.distance_to(other.position)
			if d < nearest_d:
				nearest_d = d
				nearest_blocker = other
	if nearest_blocker == null:
		return Vector2.ZERO
	var away: Vector2 = position - nearest_blocker.position
	if away.length() < 0.001:
		return Vector2.ZERO
	if abs(away.x) > abs(away.y):
		return Vector2(sign(away.x), 0.0)
	return Vector2(0.0, sign(away.y))

## How far through its patrol leg this actor is, and where its wander home sits.
func capture_movement_state() -> Dictionary:
	var state := {"wander_origin": _wander_origin}
	state.merge(_route.capture())
	return state


func apply_movement_state(state: Dictionary) -> void:
	if state.has("wander_origin"):
		_wander_origin = state["wander_origin"]
	if movement_pattern == "route" and state.has("route_anchor"):
		_route.apply(state)
		_show_route_frame()


func _connect_direction_timer() -> void:
	if not direction_timer.timeout.is_connected(_on_direction_timer_timeout):
		direction_timer.timeout.connect(_on_direction_timer_timeout)


func _init_movement():
	match movement_pattern:
		"idle_random":
			direction_timer.wait_time = randf_range(1.0, 4.0)
			_connect_direction_timer()
			direction_timer.start()
		"idle_cycle":
			current_facing = "down"
			animated_sprite.play("walk_down")
		# these four locked patterns played the right animation but never updated current_facing, so
		# it stayed at its "down" default.
		"idle_left":   current_facing = "left";  animated_sprite.play("idle_left")
		"idle_right":  current_facing = "right"; animated_sprite.play("idle_right")
		"idle_up":     current_facing = "up";    animated_sprite.play("idle_up")
		"idle_down":   current_facing = "down";  animated_sprite.play("idle_down")
		"idle_down_random", "idle_up_random", "idle_left_random", "idle_right_random":
			var primary := _primary_dir_for_pattern()
			current_facing = primary
			animated_sprite.play("idle_" + primary)
			direction_timer.wait_time = randf_range(2.0, 15.0)
			_connect_direction_timer()
			direction_timer.start()
		"route":
			route_anchor = position
			_restart_route()
		"random_wander":
			_wander_origin = position
			direction_timer.wait_time = randf_range(1.0, 4.0)
			_connect_direction_timer()
			direction_timer.start()

# ============================================================
# BUBBLE
# ============================================================

func _setup_bubble():
	_bubble_sprite = Sprite2D.new()
	_bubble_sprite.position = Vector2(0, BUBBLE_Y_OFFSET)
	_bubble_sprite.z_index = BUBBLE_Z_INDEX
	_bubble_sprite.visible = false
	_bubble_sprite.add_to_group("no_time_grade")  # UI-like: keeps its own colours at night
	add_child(_bubble_sprite)

func _get_bubble_texture() -> Texture2D:
	return load("res://Image_Assets/Icons/Message_Icons/new_talk.png")

func show_bubble():
	if _bubble_sprite == null or fish_catch_busy:
		return
	_bubble_sprite.texture = _get_bubble_texture()
	_bubble_sprite.visible = true

func hide_bubble():
	if _bubble_sprite == null:
		return
	_bubble_sprite.visible = false

func refresh_bubble():
	if _bubble_sprite != null and _bubble_sprite.visible:
		_bubble_sprite.texture = _get_bubble_texture()

# ============================================================
# MOVEMENT — PHYSICS
# ============================================================

func _physics_process(delta):
	match movement_pattern:
		"route":
			# false = standing (a pause, or held by the player being in the way).
			if not _process_route(delta):
				return
		"random_wander":
			if _is_player_blocking():
				velocity = Vector2.ZERO
				animated_sprite.play("idle_" + current_facing)
				return
			# Personal-space rule: only abort if our current heading is taking
			# us TOWARD the nearby entity.
			if _is_wandering:
				var entity_escape: Vector2 = _wander_proximity_escape()
				if entity_escape != Vector2.ZERO:
					var to_target: Vector2 = _wander_target - position
					var heading_into_blocker: bool = (
						to_target.length() > 0.001
						and to_target.normalized().dot(entity_escape) < 0.0
					)
					if heading_into_blocker:
						_blocked_dir = entity_escape
						_is_wandering = false
						velocity = Vector2.ZERO
						animated_sprite.play("idle_" + current_facing)
						return
			_process_random_wander(delta)
		_:
			velocity = Vector2.ZERO
			return
	move_and_slide()
	# A blocked wander step would otherwise keep velocity pushing into the
	# obstacle and the walk animation locked on.
	if movement_pattern == "random_wander" and _is_wandering \
			and get_slide_collision_count() > 0 \
			and get_real_velocity().length() < patrol_speed * 0.3:
		_abort_blocked_wander()
	# A route leg that has stopped making progress (walked into a wall or another
	# character) gives up on that point after RouteRunner.STUCK_TIME rather than walking
	# on the spot forever.
	if movement_pattern == "route":
		var target: int = _route.i
		if _route.check_stuck(delta, get_real_velocity().length(), patrol_speed):
			# The character's own name: the node is an unnamed "@CharacterBody2D@203".
			var who: String = str(get("npc_name") if get("npc_name") != null else "")
			if who == "":
				who = str(get("opponent_name") if get("opponent_name") != null else name)
			push_warning("%s: route point %d is blocked from where it was walking -- skipped it. Redraw that leg."
					% [who, target])

# ============================================================
# ROUTE
# ============================================================
# `move: {"pattern": "route", "speed": 60, "mode": "loop", "steps": [...]}` The walking
# itself lives in Route_Runner.gd, shared with the walker Pokémon template, so a route
# is walked the same way by both.

const RouteRunner := preload("res://Scripts/Objects_And_Classes/Route_Runner.gd")
const ROUTE_IDLES := RouteRunner.IDLES

var _route = RouteRunner.new()

## The route's start point (the character's `at`), in the container's space.
var route_anchor: Vector2:
	get: return _route.anchor
	set(value): _route.anchor = value

## Points the route stops at, for the debug overlay and the placement tool.
var _route_nodes: Array:
	get: return _route.nodes


## Where node `i` is, in the container's space.
func route_node_position(i: int) -> Vector2:
	return _route.node_position(i)


## Index of the node this character is walking to or pausing at (for the debug overlay).
func route_current_node() -> int:
	return _route.i


func _restart_route() -> void:
	_route.setup(route_steps, route_mode, _route.anchor)
	_show_route_frame()


## One physics step of the route.
func _process_route(delta: float) -> bool:
	velocity = _route.tick(delta, position, _is_player_blocking(), patrol_speed)
	if _route.snap_to is Vector2:
		position = _route.snap_to
	_show_route_frame()
	return velocity != Vector2.ZERO


func _show_route_frame() -> void:
	current_facing = _route.facing
	animated_sprite.play(("walk_" if _route.walk_anim else "idle_") + current_facing)


# ============================================================
# LIVE EDITING (the F placement tool)
# ============================================================

## Switch to another movement pattern on the spot, as if it had spawned with it.
func apply_pattern(pattern: String) -> void:
	var home := home_position()
	_stop_movement_timers()
	_is_wandering = false
	velocity = Vector2.ZERO
	position = home
	movement_pattern = pattern
	animated_sprite.play("idle_" + current_facing)
	_init_movement()
	set_physics_process(true)


## Replace the route and carry on along it.
func set_route(steps: Array, mode: String) -> void:
	route_steps = steps.duplicate(true)
	route_mode = mode
	if movement_pattern != "route":
		return
	_route.set_steps(route_steps, route_mode)
	_show_route_frame()


## Where the character "lives": the start of its route, the centre of its wander,
## or simply where it stands.
func home_position() -> Vector2:
	match movement_pattern:
		"route":         return route_anchor
		"random_wander": return _wander_origin
	return position


## Move the character's home (and with it a whole route or wander circle) to `pos`.
func set_home(pos: Vector2) -> void:
	position = pos
	route_anchor = pos
	_wander_origin = pos
	if movement_pattern == "route":
		_restart_route()


func wander_origin() -> Vector2:
	return _wander_origin


## The `move` value a save writes for this character's current movement.
func get_move_value() -> Variant:
	match movement_pattern:
		"route":
			var move := {"pattern": "route", "speed": patrol_speed, "mode": route_mode,
					"steps": route_steps.duplicate(true)}
			return move
		"random_wander":
			if wander_box != Vector2.ZERO:
				return {"pattern": "random_wander", "box": [roundi(wander_box.x * 2.0), roundi(wander_box.y * 2.0)],
						"speed": patrol_speed}
			return {"pattern": "random_wander", "radius": wander_radius, "speed": patrol_speed}
	return movement_pattern


## The spawn-entry fields that describe this character's movement as it is now, so a
## respawn (after the character editor) keeps live, unsaved movement edits.
func movement_entry_fields() -> Dictionary:
	return {
		"pattern": movement_pattern, "patrol_speed": patrol_speed,
		"wander_radius": wander_radius, "wander_box": [wander_box.x * 2.0, wander_box.y * 2.0],
		"route_steps": route_steps.duplicate(true), "route_mode": route_mode,
	}


## Is `p` inside the area this wanderer may walk in: its box when it has one, else its circle.
func in_wander_area(p: Vector2) -> bool:
	if wander_box != Vector2.ZERO:
		var d := (p - _wander_origin).abs()
		return d.x <= wander_box.x and d.y <= wander_box.y
	return p.distance_to(_wander_origin) <= wander_radius


## The wander box as a whole width / height, read from data ([w, h]); [0, 0] = a circle.
static func box_half_extents(value: Variant) -> Vector2:
	if value is Array and value.size() >= 2:
		return Vector2(absf(float(value[0])), absf(float(value[1]))) * 0.5
	return Vector2.ZERO


func _stop_movement_timers() -> void:
	if direction_timer != null and is_instance_valid(direction_timer):
		direction_timer.stop()
	if _glance_timer != null and is_instance_valid(_glance_timer) \
			and _glance_timer.timeout.is_connected(_on_glance_end):
		_glance_timer.timeout.disconnect(_on_glance_end)
	_glance_timer = null
	if _restore_timer != null and is_instance_valid(_restore_timer) \
			and _restore_timer.timeout.is_connected(_on_restore_facing):
		_restore_timer.timeout.disconnect(_on_restore_facing)
	_restore_timer = null

func _process_random_wander(delta):
	if not _is_wandering:
		velocity = Vector2.ZERO
		return
	var to_target = _wander_target - position
	if to_target.length() < 2.0:
		position = _wander_target
		velocity = Vector2.ZERO
		_is_wandering = false
		animated_sprite.play("idle_" + current_facing)
		return
	var move_dir = to_target.normalized()
	velocity = move_dir * patrol_speed
	if abs(move_dir.x) > abs(move_dir.y):
		current_facing = "right" if move_dir.x > 0 else "left"
	else:
		current_facing = "down" if move_dir.y > 0 else "up"
	animated_sprite.play("walk_" + current_facing)

func _abort_blocked_wander() -> void:
	# Cardinal opposite of the heading we just tried — used as a hint by the
	# next _pick_wander_target so the entity steps away from the obstacle.
	var attempted: Vector2 = _wander_target - position
	if attempted.length() < 0.001:
		_blocked_dir = Vector2.ZERO
	elif abs(attempted.x) > abs(attempted.y):
		_blocked_dir = Vector2(-sign(attempted.x), 0.0)
	else:
		_blocked_dir = Vector2(0.0, -sign(attempted.y))
	_is_wandering = false
	velocity = Vector2.ZERO
	animated_sprite.play("idle_" + current_facing)

func _pick_wander_target():
	var step = randf_range(30.0, 80.0)
	# Consume any pending escape hint from a previous blocked attempt first.
	if _blocked_dir != Vector2.ZERO:
		var escape: Vector2 = _blocked_dir
		_blocked_dir = Vector2.ZERO
		var escape_candidate: Vector2 = position + escape * step
		if in_wander_area(escape_candidate):
			_wander_target = escape_candidate
			_is_wandering = true
			return
	var dirs = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
	dirs.shuffle()
	for dir in dirs:
		# A step that would leave the area is shortened to fit, so a small circle or a
		# thin box still gets walked in rather than standing still.
		var fit: float = step
		var candidate = position + dir * fit
		for _try in 4:
			if in_wander_area(candidate):
				break
			fit *= 0.5
			candidate = position + dir * fit
		if fit >= WANDER_MIN_STEP and in_wander_area(candidate):
			_wander_target = candidate
			_is_wandering = true
			return
	var to_origin = _wander_origin - position
	_wander_target = position + (to_origin.normalized() if to_origin.length() > 1.0 else Vector2.ZERO) * step
	_is_wandering = true

func _on_direction_timer_timeout():
	var auto_restart := true
	match movement_pattern:
		"idle_random":
			var new_dir = DIRECTIONS[randi() % DIRECTIONS.size()]
			current_facing = new_dir
			animated_sprite.play("idle_" + new_dir)
		"random_wander":
			if not _is_wandering:
				_pick_wander_target()
		"idle_down_random", "idle_up_random", "idle_left_random", "idle_right_random":
			var dirs := _glance_dirs_for_pattern()
			var glance_dir: String = dirs[randi() % 2]
			current_facing = glance_dir
			animated_sprite.play("idle_" + glance_dir)
			_refresh_fishing_rod()
			if _glance_timer != null and is_instance_valid(_glance_timer) \
					and _glance_timer.timeout.is_connected(_on_glance_end):
				_glance_timer.timeout.disconnect(_on_glance_end)
			_glance_timer = get_tree().create_timer(randf_range(0.6, 1.8))
			_glance_timer.timeout.connect(_on_glance_end)
			auto_restart = false
	if auto_restart:
		direction_timer.wait_time = randf_range(2.0, 5.0)
		direction_timer.start()

func _on_glance_end():
	_glance_timer = null
	if not is_instance_valid(self):
		return
	var primary := _primary_dir_for_pattern()
	current_facing = primary
	animated_sprite.play("idle_" + primary)
	_refresh_fishing_rod()
	direction_timer.wait_time = randf_range(2.0, 15.0)
	direction_timer.start()

# `target_position` must be a GLOBAL position — this actor lives under the map's NPCS/OPPONENTS
# container, which is offset from the origin in some scenes, so local positions are not comparable.
func pause_and_face(target_position: Vector2):
	_set_fishing_paused(true)
	velocity = Vector2.ZERO
	set_physics_process(false)
	direction_timer.stop()
	_is_wandering = false
	if _restore_timer != null and is_instance_valid(_restore_timer):
		_restore_timer.timeout.disconnect(_on_restore_facing)
		_restore_timer = null
	if _glance_timer != null and is_instance_valid(_glance_timer) \
			and _glance_timer.timeout.is_connected(_on_glance_end):
		_glance_timer.timeout.disconnect(_on_glance_end)
		_glance_timer = null
	if lock_facing:
		return
	current_facing = facing_toward(target_position)
	animated_sprite.play("idle_" + current_facing)

# Mirrors pause_and_face's freezing without turning the sprite.
func freeze():
	_set_fishing_paused(true)
	velocity = Vector2.ZERO
	set_physics_process(false)
	_is_wandering = false
	if direction_timer != null and is_instance_valid(direction_timer):
		direction_timer.stop()
	if _restore_timer != null and is_instance_valid(_restore_timer) \
			and _restore_timer.timeout.is_connected(_on_restore_facing):
		_restore_timer.timeout.disconnect(_on_restore_facing)
		_restore_timer = null
	if _glance_timer != null and is_instance_valid(_glance_timer) \
			and _glance_timer.timeout.is_connected(_on_glance_end):
		_glance_timer.timeout.disconnect(_on_glance_end)
		_glance_timer = null
	animated_sprite.play("idle_" + current_facing)

func resume_movement():
	if _battle_hold:
		return
	set_physics_process(true)
	match movement_pattern:
		"idle_random":
			direction_timer.wait_time = randf_range(2.0, 5.0)
			direction_timer.start()
		"idle_cycle":
			animated_sprite.play("walk_down")
		"route":
			# Mid-pause: turn back to the pause's own facing (talking turned them).
			var face: String = _route.pause_facing()
			if face != "":
				_route.facing = face
			_show_route_frame()
		"random_wander":
			direction_timer.wait_time = randf_range(2.0, 5.0)
			direction_timer.start()
		"idle_down", "idle_up", "idle_left", "idle_right":
			_restore_timer = get_tree().create_timer(1.0)
			_restore_timer.timeout.connect(_on_restore_facing)
		"idle_down_random", "idle_up_random", "idle_left_random", "idle_right_random":
			var primary := _primary_dir_for_pattern()
			current_facing = primary
			animated_sprite.play("idle_" + primary)
			_set_fishing_paused(false)
			direction_timer.wait_time = randf_range(2.0, 15.0)
			direction_timer.start()

func _on_restore_facing():
	_restore_timer = null
	if not is_instance_valid(self):
		return
	match movement_pattern:
		"idle_down":  animated_sprite.play("idle_down");  current_facing = "down"
		"idle_up":    animated_sprite.play("idle_up");    current_facing = "up"
		"idle_left":  animated_sprite.play("idle_left");  current_facing = "left"
		"idle_right": animated_sprite.play("idle_right"); current_facing = "right"
	# Back to the water: the rod comes back out.
	_set_fishing_paused(false)

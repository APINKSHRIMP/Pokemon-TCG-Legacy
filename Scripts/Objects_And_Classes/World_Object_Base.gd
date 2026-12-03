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

var sprite: String = ""

# Movement config — set by MapManager before add_child
var movement_pattern: String = "idle_random"
## Walking speed (px/s) for routes and wanderers. A route leg may override it.
var patrol_speed: float = 60.0
var wander_radius: float = 200.0
## Half the width / height of a wanderer's BOX, centred on its home; ZERO = it wanders
## in the circle of wander_radius instead. Data writes the whole size: `box: [w, h]`.
var wander_box: Vector2 = Vector2.ZERO
## The route's steps, as authored in the character file's `move.steps` (offsets from
## the character's `at`). See ROUTE below.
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
# ("up"/"down"/"left"/"right"). Set from the `interact_facing` field in the NPC/opponent data entry.
# Empty (the default) means the direction is derived from the geometry, which is what almost every
# actor wants. Needed for shop counters, where the counter forces the player into a spot that is not
# square-on to the shopkeeper, so the geometry would point them sideways along the counter.
var interact_facing: String = ""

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

# Distance at which a nearby player halts movement. Shopkeeper overrides
# to 70.0 (behind a counter) before calling super._ready().
var player_block_distance: float = 30.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var direction_timer: Timer = $DirectionTimer

const DIRECTIONS   = ["up", "down", "left", "right"]
const DIR_VECTORS  = {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
const WANDER_PROXIMITY_BUFFER: float = 30.0
## TWEAKABLE: the shortest wander step worth taking (world px) when a step is cut to fit.
const WANDER_MIN_STEP: float = 4.0
# ISSUE #82: patterns whose facing is dictated by the pattern itself, so a captured facing must never
# override them on respawn.
const FIXED_FACING_PATTERNS = ["idle_cycle", "idle_left", "idle_right", "idle_up", "idle_down"]

func _ready():
	animated_sprite.sprite_frames = SpriteSheetLoader.load_sprite_frames(sprite)
	# ISSUE #104: a sprite name that doesn't match a file in Overworld_Sprites/ returns null here, and
	# the actor then spawns completely invisible with no other symptom — name it in the console so a
	# renamed/missing sheet is obvious rather than looking like a spawn-condition bug.
	animated_sprite.scale = Vector2(0.5, 0.5)
	animated_sprite.play("idle_down")
	_setup_bubble()
	_init_movement()
	# _init_movement resets the patrol leg to zero and re-anchors a wanderer's home
	# to wherever it happens to be standing. On its own that made an actor restored
	# mid-leg walk a full patrol_distance from the restored spot instead of
	# finishing the leg -- so it marched further across the map after every battle,
	# and wander homes drifted. Reapply the captured state on top.
	if has_meta("restore_movement"):
		apply_movement_state(get_meta("restore_movement"))
		remove_meta("restore_movement")
	# ISSUE #57 (retest): if MapManager captured a facing from before a battle/menu, restore it now
	# (after _init_movement's pattern default) so the actor resumes facing the same way — e.g. an
	# opponent that turned to face the player stays facing the player instead of snapping back.
	if has_meta("restore_facing"):
		var rf := str(get_meta("restore_facing"))
		remove_meta("restore_facing")
		# ISSUE #82 FIX: never let a captured facing override a pattern that fixes the facing by design.
		# The locked idle_* patterns exist precisely to pin a direction, and idle_cycle must keep playing
		# its walk animation (an idle_ animation would freeze it, since _physics_process never replays it).
		# The one exception is walking back out of a battle: the actor was talking to
		# the player a moment ago, so turning its back on them reads as a glitch. A
		# battle return outranks the pattern's pinned direction.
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
	# ISSUE #474 / #483: the opponent just battled comes back held on the spot it was fought on, facing
	# the player (MapManager._face_battled_opponent turns it), and only goes back to its wander / patrol
	# once the player has stepped out of its interaction range - and never sooner than BATTLE_HOLD_MIN.
	if has_meta("battle_hold"):
		remove_meta("battle_hold")
		_start_battle_hold()


# ── ISSUE #474 / #483: held after a battle ───────────────────────────────────
## TWEAKABLE: the shortest time (s) a just-battled opponent stays put facing the player.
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
	print("ISSUE #474 FIX ACTIVE: ", name, " held facing the player after the battle")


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
	print("ISSUE #483 FIX ACTIVE: ", name, " released from the post-battle hold after ", snappedf(_battle_hold_t, 0.1), "s")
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

## The direction this character fishes in -- the one its pattern pins. "" = a pattern
## with no home direction, which never shows a rod.
func _fishing_dir() -> String:
	match movement_pattern:
		"idle_down", "idle_down_random":   return "down"
		"idle_up", "idle_up_random":       return "up"
		"idle_left", "idle_left_random":   return "left"
		"idle_right", "idle_right_random": return "right"
	return ""


## Builds the rod exactly as Fishing_Minigame._build_rod / _apply_rod place the
## player's, at its rest (cast-out) angle. The rod's z is absolute, as the player's is,
## so it clears the harbour railings a fisher stands behind.
func _setup_fishing_rod() -> void:
	var dir := _fishing_dir()
	if not fishing:
		return
	if dir == "":
		push_warning("%s has fishing: true but pattern \"%s\" has no fishing direction -- no rod shown"
				% [name, movement_pattern])
		return
	var vertical := dir == "up" or dir == "down"
	_fishing_rod = Sprite2D.new()
	_fishing_rod.texture = FishingArt.rod_texture(vertical)
	_fishing_rod.centered = false
	_fishing_rod.offset = -FishingArt.rod_pivot(vertical)
	_fishing_rod.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fishing_rod.z_as_relative = false
	_fishing_rod.z_index = FishingMinigame.ROD_Z
	_fishing_rod.position = FishingMinigame.HAND_OFFSET.get(dir, Vector2.ZERO)
	var s: float = FishingMinigame.ROD_SCALE
	_fishing_rod.scale = Vector2(-s if dir == "left" else s, s)
	_fishing_rod.rotation_degrees = float(FishingMinigame.ROD_REST_ANGLE.get(dir, 0.0))
	add_child(_fishing_rod)
	_refresh_fishing_rod()


func _set_fishing_paused(paused: bool) -> void:
	_fishing_paused = paused
	_refresh_fishing_rod()


func _refresh_fishing_rod() -> void:
	if _fishing_rod == null or not is_instance_valid(_fishing_rod):
		return
	_fishing_rod.visible = not _fishing_paused and current_facing == _fishing_dir()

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
## MapManager snapshots this next to the position so a restored actor carries on
## from where it stopped instead of restarting the leg from its new spot.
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
		# ISSUE #82 FIX: these four locked patterns played the right animation but never updated
		# current_facing, so it stayed at its "down" default. MapManager.capture_actor_positions()
		# then snapshotted "down" and restore_facing (ISSUE #57) forced them to face down on the next
		# spawn — which is why NPCs that should face left/right/up were looking downwards.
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
	if _bubble_sprite == null:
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
			# us TOWARD the nearby entity. If we're already heading away (or
			# tangentially past them) the check would re-fire every frame and
			# trap us in place even though we are correctly escaping.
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
	# obstacle and the walk animation locked on. Cancel the attempt so the
	# next direction-timer tick can pick a fresh path AWAY from the obstacle.
	if movement_pattern == "random_wander" and _is_wandering \
			and get_slide_collision_count() > 0 \
			and get_real_velocity().length() < patrol_speed * 0.3:
		_abort_blocked_wander()
	# A route leg that has stopped making progress (walked into a wall or another
	# character) gives up on that point after RouteRunner.STUCK_TIME rather than walking
	# on the spot forever. It warns once per point so the route can be redrawn.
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
# `move: {"pattern": "route", "speed": 60, "mode": "loop", "steps": [...]}`
# The walking itself lives in Route_Runner.gd, shared with the walker Pokémon template,
# so a route is walked the same way by both. See that file for the step format.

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


## One physics step of the route. Returns true when the character is walking and the
## caller should move_and_slide().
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
## The character's home (route start / wander centre / where it stands) is kept.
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


## Replace the route and carry on along it. The node it was heading for is kept where
## it still exists, so an edit doesn't snap the character back to the start.
func set_route(steps: Array, mode: String) -> void:
	route_steps = steps.duplicate(true)
	route_mode = mode
	if movement_pattern != "route":
		return
	_route.set_steps(route_steps, route_mode)
	_show_route_frame()


## Where the character "lives": the start of its route, the centre of its wander,
## or simply where it stands. This is what a save writes as `at`.
func home_position() -> Vector2:
	match movement_pattern:
		"route":         return route_anchor
		"random_wander": return _wander_origin
	return position


## Move the character's home (and with it a whole route or wander circle) to `pos`.
## A route starts over from its first point.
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
	var diff = target_position - global_position
	if abs(diff.x) > abs(diff.y):
		current_facing = "right" if diff.x > 0 else "left"
	else:
		current_facing = "down" if diff.y > 0 else "up"
	animated_sprite.play("idle_" + current_facing)

# ISSUE #56: hard-stop this actor in place (no re-facing) so it can't keep wandering during the
# fade-out after a battle is accepted. Mirrors pause_and_face's freezing without turning the sprite.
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
	# ISSUE #474 / #483: a post-battle hold outlives a conversation closing - _process releases it.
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

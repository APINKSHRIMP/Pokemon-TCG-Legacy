class_name CutsceneActor
extends WorldObjectBase

# ============================================================
# CUTSCENE ACTOR
# ============================================================
# A character that exists only for the duration of a cutscene.
#
# It reuses WorldObjectBase for sprite loading, facing and the standard collision
# body, and adds the one thing a cutscene needs that an NPC never does: walking a
# scripted path.
#
# TWO WAYS TO MOVE, and they are not interchangeable:
#
# walk_path()   physics movement.
#
# Both are awaitable:  await actor.walk_path([...], 180.0)
# ============================================================

signal path_finished

# The walk animation is authored for roughly this speed.
const ANIM_REFERENCE_SPEED: float = 80.0
const ANIM_SCALE_RANGE := Vector2(0.5, 3.0)

# ------------------------------------------------------------
# NO SLIDING — the short-move rule
# ------------------------------------------------------------
# A scripted move of a few pixels finishes in a fraction of a frame cycle, so the
# sprite holds one pose and the character appears to slide rather than walk.
#
# Use step_timing() for any new scripted movement rather than dividing distance by
# speed yourself -- that is the whole point of it being static and shared.
const WALK_MIN_FRAMES  : float = 3.0
const WALK_MIN_DURATION: float = 0.35
# The boost is capped well below ANIM_SCALE_RANGE's ceiling: a very short move
# spun up to 3x reads as a twitch, which is the opposite of the problem being fixed.
const WALK_BOOST_CAP   : float = 2.5


## Duration and animation rate for one staged move.
static func step_timing(sprite: AnimatedSprite2D, anim: String, distance: float,
		speed: float, reference_speed: float = ANIM_REFERENCE_SPEED) -> Dictionary:
	var duration: float = maxf(distance / maxf(speed, 0.01), WALK_MIN_DURATION)
	var natural: float = speed / maxf(reference_speed, 0.01)

	var fps: float = 6.0
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim):
		fps = maxf(sprite.sprite_frames.get_animation_speed(anim), 0.01)
	# What the rate would have to be for WALK_MIN_FRAMES poses to fit in `duration`.
	var needed: float = WALK_MIN_FRAMES / (duration * fps)

	return {
		"duration": duration,
		"scale": clampf(maxf(natural, needed), ANIM_SCALE_RANGE.x, WALK_BOOST_CAP),
	}

# How hard the actor pushes a player standing in its way, in px/sec.
const SHOVE_SPEED: float = 170.0

# Below this, the player is considered to be dead in front of the actor rather
# than off to one side, so a side is picked and committed to.
const SHOVE_LATERAL_DEADZONE: float = 1.5

# ANTI-SOFT-LOCK.
const STUCK_GRACE: float = 1.2
# What counts as "making progress", as a fraction of the speed it asked for.
const STUCK_SPEED_FRACTION: float = 0.15
# How long shoving a player counts as progress before it is treated as a jam.
const SHOVE_GRACE: float = 1.0

## When true, a player caught in this actor's way is pushed aside instead of
## blocking it.
var shove_player: bool = false

var _path: Array = []
var _path_index: int = 0
var _path_speed: float = 0.0
var _walking: bool = false
# Which way the current shove is going.
var _shove_side: float = 0.0
# How long we have been going nowhere.
var _stuck_time: float = 0.0
# How long we have been pushing at a player who is not getting out of the way.
var _shove_time: float = 0.0


func _ready() -> void:
	# "cutscene" matches no branch in WorldObjectBase's pattern handling, which is
	# exactly what is wanted: no patrol, no wander, no direction timer.
	movement_pattern = "cutscene"
	super._ready()
	hide_bubble()


# ============================================================
# PATH WALKING
# ============================================================

## Walk the given GLOBAL points in order, using physics.
func walk_path(points: Array, speed: float) -> void:
	if points.is_empty():
		return
	_path = points.duplicate()
	_path_index = 0
	_path_speed = speed
	_walking = true
	_stuck_time = 0.0
	set_physics_process(true)
	await path_finished


## Change speed mid-walk without interrupting the path -- the "slow right down as
## she reaches the end of the pier" beat.
func set_walk_speed(speed: float) -> void:
	_path_speed = speed


func is_walking() -> bool:
	return _walking


## The corners of the current path not yet reached.
func remaining_path() -> Array:
	if not _walking:
		return []
	return _path.slice(_path_index)


func _physics_process(delta: float) -> void:
	if movement_pattern != "cutscene":
		super._physics_process(delta)
		return
	if not _walking:
		velocity = Vector2.ZERO
		return

	var target: Vector2 = _path[_path_index]
	var to_target: Vector2 = target - global_position

	# Arrive.
	if to_target.length() <= maxf(2.0, _path_speed * delta):
		global_position = target
		_stuck_time = 0.0
		_path_index += 1
		if _path_index >= _path.size():
			_walking = false
			velocity = Vector2.ZERO
			animated_sprite.speed_scale = 1.0
			animated_sprite.play("idle_" + current_facing)
			path_finished.emit()
			return
		to_target = _path[_path_index] - global_position

	var heading: Vector2 = to_target.normalized()
	velocity = heading * _path_speed
	face_along(heading)
	animated_sprite.speed_scale = clampf(
		_path_speed / ANIM_REFERENCE_SPEED, ANIM_SCALE_RANGE.x, ANIM_SCALE_RANGE.y)
	animated_sprite.play("walk_" + current_facing)

	# Something solid is in the way for good: straight through it, or the scene never ends.
	if _stuck_time > STUCK_GRACE:
		global_position += heading * _path_speed * delta
		return
	move_and_slide()

	var shoving: bool = false
	if shove_player:
		shoving = _shove_blocking_player(heading)
	_shove_time = _shove_time + delta if shoving else 0.0

	# Being briefly stopped by the player mid-shove is progress, not a jam -- but
	# only briefly.
	if get_real_velocity().length() > _path_speed * STUCK_SPEED_FRACTION \
			or (shoving and _shove_time < SHOVE_GRACE):
		_stuck_time = 0.0
	else:
		_stuck_time += delta


# ============================================================
# GLIDING — tween movement, no collision
# ============================================================

## Tween through the given GLOBAL points.
func glide_path(points: Array, speed: float, facing: String = "", animate: bool = true) -> void:
	for point in points:
		await glide_to(point, speed, facing, animate)


func glide_to(target: Vector2, speed: float, facing: String = "", animate: bool = true) -> void:
	var offset: Vector2 = target - global_position
	var distance: float = offset.length()
	if distance < 0.01:
		return
	if animate and facing == "" and get_tree().current_scene is Node2D:
		var corner := MapPath.corner_of(get_tree().current_scene, global_position, target)
		if corner != target:
			await glide_to(corner, speed)
			await glide_to(target, speed)
			return

	if facing != "":
		current_facing = facing
	else:
		face_along(offset.normalized())

	# Duration and rate together, so even a ten-pixel lean plays visible steps.
	var timing := step_timing(animated_sprite, "walk_" + current_facing, distance, speed)

	if animate:
		animated_sprite.speed_scale = timing["scale"]
		animated_sprite.play("walk_" + current_facing)
	else:
		animated_sprite.play("idle_" + current_facing)

	var tween := create_tween()
	tween.tween_property(self, "global_position", target, timing["duration"])
	await tween.finished

	animated_sprite.speed_scale = 1.0
	animated_sprite.play("idle_" + current_facing)


# ============================================================
# FACING
# ============================================================

## Face along a direction vector, dominant axis wins.
func face_along(direction: Vector2) -> void:
	if abs(direction.x) > abs(direction.y):
		current_facing = "right" if direction.x > 0.0 else "left"
	else:
		current_facing = "down" if direction.y > 0.0 else "up"


## Face a GLOBAL position and stand still.
func face_position(target: Vector2) -> void:
	face_along(target - global_position)
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("idle_" + current_facing)


func face(direction: String) -> void:
	current_facing = direction
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("idle_" + direction)


# ============================================================
# THE SHOVE
# ============================================================
# The ordinary NPC rule is the opposite of this one: an NPC stops dead rather than
# walk into the player (_is_player_blocking in WorldObjectBase).
#
# The push is SIDEWAYS, along whichever side of the actor's heading the player is
# already on, so it reads as being barged past rather than dragged along.

## Returns true when a player was actually in the way and got pushed.
func _shove_blocking_player(heading: Vector2) -> bool:
	var shoved: bool = false
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var other = collision.get_collider()
		if other == null or not (other is Node2D) or not other.is_in_group("player"):
			continue
		shoved = true

		var offset: Vector2 = other.global_position - global_position
		# The component of the offset at right angles to where we are heading.
		var lateral: Vector2 = offset - heading * offset.dot(heading)

		if lateral.length() < SHOVE_LATERAL_DEADZONE:
			# Dead-on.
			if _shove_side == 0.0:
				_shove_side = 1.0 if randf() < 0.5 else -1.0
			lateral = Vector2(-heading.y, heading.x) * _shove_side
		else:
			_shove_side = 0.0

		# move_and_collide, not a position write: the player must still be stopped
		# by walls and railings while being shoved along them.
		other.move_and_collide(lateral.normalized() * SHOVE_SPEED * get_physics_process_delta_time())
	return shoved

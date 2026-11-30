class_name PokemonFlockBird
extends OverworldPokemon

## BIRD FLOCK template -- Pidgey, Spearow, Starly, Pidove... One member of a flock of the
## same species standing about on the ground round its spawn point. The spawner puts the
## whole flock out at once (OverworldPokemonData.flock_size) and hands every member the
## same `flock` array, so they can keep out of each other's way.
##
## Each bird, on its own timers:
##   * every few seconds, hops up and down on the spot once or twice (a peck about)
##   * every few seconds, hops a short way in a random direction -- never further than
##     `roam_radius` from the flock's centre, and never onto a flockmate
##   * glances in a new direction now and then
## No collision. Any template not in FollowingPokemon.UNCAPTURABLE_TEMPLATES can be
## caught with the bug net, and this one is not in it.
##
## The hop lifts SPRITE.OFFSET, never the node or sprite.position: _apply_region() resets
## sprite.position on every frame change (the same reason PokemonAffection.hop uses offset).

# ---- tweakables -------------------------------------------------------------
## On the ground with the skittish Pokémon: above ground tiles, below every tree layer.
const Z := 0
## Hopping on the spot: seconds between bouts, then 1..PECK_HOPS_MAX hops of PECK_HEIGHT
## world px (x2.5 on screen), each PECK_TIME long with PECK_GAP between them.
const PECK_EVERY_MIN := 2.0
const PECK_EVERY_MAX := 5.0
const PECK_HOPS_MAX := 2
const PECK_HEIGHT := 1.5
const PECK_TIME := 0.16
const PECK_GAP := 0.08
## Hopping somewhere new: seconds between hops, how far one goes (world px), how high it
## arcs and how long it takes.
const MOVE_EVERY_MIN := 3.0
const MOVE_EVERY_MAX := 7.0
const MOVE_DISTANCE_MIN := 5.0
const MOVE_DISTANCE_MAX := 12.0
const MOVE_HEIGHT := 3.0
const MOVE_TIME := 0.3
## Walk-cycle speed while a hop to a new spot is in the air (a flap).
const MOVE_ANIM_SPEED := 2.5
## Seconds between glances in a new random direction.
const LOOK_MIN := 1.5
const LOOK_MAX := 4.0
## Random directions tried for a hop before giving up and hopping back towards the centre.
const MOVE_ATTEMPTS := 8
## A hop never lands closer than this to a flockmate (world px).
const MIN_SEPARATION := 15.0
# -----------------------------------------------------------------------------

## Every member of this flock, this one included. Shared, set by the spawner.
var flock: Array = []
## The flock's centre (the spawn point) and how far from it a hop may land, in world px.
var home: Vector2 = Vector2.ZERO
var roam_radius: float = 30.0

var _peck_timer: float = 0.0
var _move_timer: float = 0.0
var _look_timer: float = 0.0
## Hops still to do in the current bout on the spot, and the pause before the next one.
var _pecks_left: int = 0
var _peck_gap: float = 0.0
## The hop in the air: < 0 when on the ground.
var _hop_t: float = -1.0
var _hop_time: float = 0.0
var _hop_height: float = 0.0
var _hop_from: Vector2 = Vector2.ZERO
var _hop_to: Vector2 = Vector2.ZERO


func _template_ready() -> void:
	z_as_relative = false
	z_index = Z
	animating = false
	if home == Vector2.ZERO:
		home = global_position
	set_facing(DIRECTIONS[randi() % DIRECTIONS.size()])
	# Random first timers, so a flock never hops in step.
	_peck_timer = randf_range(0.3, PECK_EVERY_MAX)
	_move_timer = randf_range(1.0, MOVE_EVERY_MAX)
	_look_timer = randf_range(LOOK_MIN, LOOK_MAX)


func _template_process(delta: float) -> void:
	if sprite == null:
		return
	if _hop_t >= 0.0:
		_process_hop(delta)
		return
	if _pecks_left > 0:
		_peck_gap -= delta
		if _peck_gap <= 0.0:
			_start_hop(global_position, PECK_HEIGHT, PECK_TIME)
		return

	_look_timer -= delta
	if _look_timer <= 0.0:
		_look_timer = randf_range(LOOK_MIN, LOOK_MAX)
		set_facing(DIRECTIONS[randi() % DIRECTIONS.size()])

	_move_timer -= delta
	if _move_timer <= 0.0:
		_move_timer = randf_range(MOVE_EVERY_MIN, MOVE_EVERY_MAX)
		var target := _pick_hop_target()
		face_vector(target - global_position)
		animating = true
		anim_speed = MOVE_ANIM_SPEED
		_start_hop(target, MOVE_HEIGHT, MOVE_TIME)
		return

	_peck_timer -= delta
	if _peck_timer <= 0.0:
		_peck_timer = randf_range(PECK_EVERY_MIN, PECK_EVERY_MAX)
		_pecks_left = randi_range(1, PECK_HOPS_MAX)
		_start_hop(global_position, PECK_HEIGHT, PECK_TIME)


func _start_hop(to: Vector2, height: float, time: float) -> void:
	_hop_from = global_position
	_hop_to = to
	_hop_height = height
	_hop_time = time
	_hop_t = 0.0


func _process_hop(delta: float) -> void:
	_hop_t += delta
	var t := minf(_hop_t / _hop_time, 1.0)
	global_position = _hop_from.lerp(_hop_to, t)
	# Offset is in the sprite's own (sheet) pixels, so the world height is divided by the
	# draw scale -- and rounded, so the art moves a whole pixel at a time.
	sprite.offset.y = -roundf(sin(PI * t) * _hop_height / draw_scale())
	if t < 1.0:
		return
	_hop_t = -1.0
	sprite.offset.y = 0.0
	global_position = _hop_to
	if _hop_from.distance_to(_hop_to) > 0.01:
		# Landed from a hop somewhere new: back to standing still on the first frame.
		animating = false
		anim_speed = 1.0
		_frame = 0
		_apply_region()
	elif _pecks_left > 0:
		_pecks_left -= 1
		_peck_gap = PECK_GAP


## Somewhere a short hop away that is inside the flock's area and not on a flockmate.
## Out of tries (a crowded flock, or one at the edge), it hops back towards the centre.
func _pick_hop_target() -> Vector2:
	for attempt in MOVE_ATTEMPTS:
		var angle := randf() * TAU
		var candidate := global_position + Vector2.from_angle(angle) * randf_range(MOVE_DISTANCE_MIN, MOVE_DISTANCE_MAX)
		if candidate.distance_to(home) > roam_radius:
			continue
		if _near_flockmate(candidate):
			continue
		return candidate
	return global_position.move_toward(home, randf_range(MOVE_DISTANCE_MIN, MOVE_DISTANCE_MAX))


func _near_flockmate(spot: Vector2) -> bool:
	for other in flock:
		if other == self or not is_instance_valid(other) or other._is_gone:
			continue
		# Where a flockmate in mid-hop is going to land is what counts. (Untyped on purpose:
		# no cast to this script's own class_name -- the class-cache trap.)
		var where: Vector2 = other._hop_to if float(other._hop_t) >= 0.0 else other.global_position
		if where.distance_to(spot) < MIN_SEPARATION:
			return true
	return false

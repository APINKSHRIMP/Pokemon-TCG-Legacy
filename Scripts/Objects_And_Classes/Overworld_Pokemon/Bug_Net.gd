class_name BugNet
extends Node2D

## BUG NET (2026-11-29). Hold Ctrl (pad RB) to crouch, then hold Space (pad A) to take the
## net out in your RIGHT hand; let go of Space to swing it, of Ctrl to put it away (2026-12-01). A wild Pokémon in reach, on the side you face, is caught: it ends
## up in the netting and MapManager.net_caught() takes over (the message, the food roll).
## A miss plays a little "oh dear" and a sweat drop by the player's head.
##
## This node is the PIVOT: it sits on the player's hand and rotates; the net art is a child
## Sprite2D offset so the grip is on the pivot. It is a child of the player, and is moved
## before or after the player's AnimatedSprite2D in the tree to draw behind or in front.
## Made and driven by the player (Player_Object_Script: _update_net).
##
## Art: Image_Assets/Bug_Net/Bug_Net_{Front,Side,Back}.png, 1 texture px = 1 world px (the
## player's own art pixel). Side art has the bag trailing LEFT, i.e. drawn for facing right.

signal swing_done(caught: OverworldPokemon)   ## null = a miss

const TEXTURES := {
	"front": "res://Image_Assets/Bug_Net/Bug_Net_Front.png",
	"side": "res://Image_Assets/Bug_Net/Bug_Net_Side.png",
	"back": "res://Image_Assets/Bug_Net/Bug_Net_Back.png",
}
const SWING_SFX := "res://Audio/SFX/NetSwing.wav"
const MISS_SFX := "res://Audio/SFX/NetMiss.wav"
const SWEAT_DROP := "res://Image_Assets/Icons/Message_Icons/sweat_drop.png"

# ---- tweakables -------------------------------------------------------------
## Per facing: which art, mirrored?, where the HAND is (world px from the player's centre),
## the angle the net rests at while held (degrees, clockwise, 0 = straight up) and whether
## it draws over the player.
const POSES := {
	"down":  {"tex": "front", "flip": false, "hand": Vector2(-8, 8), "hold": -8.0,  "front": true},
	"left":  {"tex": "side",  "flip": true,  "hand": Vector2(3, 7),  "hold": 25.0,  "front": false},
	"right": {"tex": "side",  "flip": false, "hand": Vector2(-1, 8), "hold": -25.0, "front": true},
	"up":    {"tex": "back",  "flip": false, "hand": Vector2(8, 8),  "hold": 20.0,  "front": false},
}
## The texture pixel held in the hand (on the taped grip), per art. Mirrored for flip.
const GRIP := {"front": Vector2(8, 25), "side": Vector2(14, 25), "back": Vector2(8, 25)}
## The middle of the netting in each art: where a caught Pokémon is drawn.
const HOOP_CENTRE := {"front": Vector2(8, 8), "side": Vector2(7, 9), "back": Vector2(8, 8)}

## The swing, as [angle (degrees, clockwise), seconds] steps from the hold angle.
##   left/right: a small wind-up, a 120-degree slam down in front, a beat, back up.
##   up: counter-clockwise to 11 o'clock, back to 2 o'clock, settle.
##   down: one full turn ANTI-clockwise (user 2026-12-01).
## These are the designed times; every one is divided by ANIM_SPEED.
const SWINGS := {
	"right": [[-45.0, 0.06], [95.0, 0.12], [95.0, 0.06], [-25.0, 0.22]],
	"left":  [[45.0, 0.06], [-95.0, 0.12], [-95.0, 0.06], [25.0, 0.22]],
	"up":    [[-30.0, 0.15], [60.0, 0.18], [20.0, 0.14]],
	"down":  [[-188.0, 0.2], [-368.0, 0.22]],
}
## How much faster than the times written here every net animation plays: the swing, the
## miss sweat drop and the catch's wriggle (user 2026-12-01: double speed).
const ANIM_SPEED := 2.0
## The step at whose END the net "contacts" (the catch is tested there).
const CONTACT_STEP := {"right": 1, "left": 1, "up": 0, "down": 0}
## Draw over the player DURING the swing? (Facing left the net is held behind, but the
## slam comes round in front.)
const SWING_IN_FRONT := {"right": true, "left": true, "up": false, "down": true}

## Reach of a swing, world px: past the player's body box in the facing direction, and
## out to each side of it. A Pokémon's drawn art must touch that box.
const REACH := 22.0
const SIDE_REACH := 8.0
## A Pokémon whose middle is more than this many px BEHIND the player's centre (against the
## facing) is never caught, even if its art touches the box: you must face it.
const BEHIND_TOLERANCE := 4.0

## A caught Pokémon is shrunk (never grown) so its art is at most this tall, world px.
const CATCH_FIT := 16.0
## Its wriggle in the net: frames per second of its walk cycle.
const CATCH_WRIGGLE_FPS := 8.0

## The miss sweat drop: offset from the player's centre per facing, how far it slides
## down, and its timings.
const DROP_OFFSET := {"down": Vector2(7, -9), "left": Vector2(-8, -8), "right": Vector2(8, -8), "up": Vector2(7, -9)}
const DROP_SLIDE := 3.0
const DROP_POP_TIME := 0.08
const DROP_HOLD_TIME := 0.55
const DROP_FADE_TIME := 0.2
const MISS_SFX_PITCH := 1.0
# -----------------------------------------------------------------------------

enum State { HIDDEN, HOLDING, SWINGING, CAUGHT }

var state: int = State.HIDDEN
var facing: String = "down"
var player: Node2D = null
var _art: Sprite2D = null
var _caught: OverworldPokemon = null
var _copy: Sprite2D = null
var _copy_time: float = 0.0
var _tween: Tween = null
static var _tex_cache: Dictionary = {}


static func make_for(player_node: Node2D) -> BugNet:
	var net := BugNet.new()
	net.name = "BugNet"
	net.player = player_node
	player_node.add_child(net)
	return net


func _ready() -> void:
	_art = Sprite2D.new()
	_art.centered = false
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_art)
	visible = false


## Swinging, or holding a catch: the player leaves it alone until put_away().
func is_busy() -> bool:
	return state == State.SWINGING or state == State.CAUGHT


func is_raised() -> bool:
	return state != State.HIDDEN


## Ctrl pressed: the net up in the hand, at rest for `dir`.
func raise(dir: String) -> void:
	state = State.HOLDING
	visible = true
	set_pose(dir)


## The rest pose for `dir` (called every frame while held, so it follows the player round).
func set_pose(dir: String) -> void:
	if not POSES.has(dir):
		return
	facing = dir
	_apply_art(dir)
	rotation_degrees = POSES[dir]["hold"]
	_set_in_front(POSES[dir]["front"])


## Down, out of sight, any caught Pokémon copy gone.
func put_away() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_clear_copy()
	_caught = null
	state = State.HIDDEN
	visible = false


## Let go of Ctrl: swing for `dir`. swing_done fires when the net is back where it started.
func swing(dir: String) -> void:
	if not SWINGS.has(dir):
		dir = "down"
	if state == State.HIDDEN:
		raise(dir)
	set_pose(dir)
	state = State.SWINGING
	_caught = null
	_set_in_front(SWING_IN_FRONT[dir])
	_tween = create_tween()
	var steps: Array = SWINGS[dir]
	var contact: int = CONTACT_STEP[dir]
	for i in steps.size():
		var step: Array = steps[i]
		if i == contact:
			_tween.tween_callback(_play_sfx.bind(SWING_SFX, randf_range(0.95, 1.08)))
		var t := _tween.tween_property(self, "rotation_degrees", float(step[0]), float(step[1]) / ANIM_SPEED)
		# the stroke that hits is a slam (speeds up); the rest ease in and out
		if i == contact:
			t.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		else:
			t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if i == contact:
			_tween.tween_callback(_on_contact)
	_tween.finished.connect(_on_swing_finished, CONNECT_ONE_SHOT)


func _on_contact() -> void:
	if player == null or not is_instance_valid(player):
		return
	var target := find_target(player, facing)
	if target == null:
		return
	_caught = target
	# It stays exactly where the net came down on it, frozen, until the net is back up.
	target.process_mode = Node.PROCESS_MODE_DISABLED
	target.hide_bubble()
	SoundManagerScript.play_cry(target.species, SoundManagerScript.INTERACT_CRY_PITCH, true)
	# Facing down the net is ALREADY the front art: it goes in now and swings round with it.
	if facing == "down":
		_put_catch_in_net()


func _on_swing_finished() -> void:
	_tween = null
	var caught := _caught
	if caught != null and not is_instance_valid(caught):
		caught = null
		_caught = null
	if caught == null:
		state = State.HIDDEN
		visible = false
		play_miss()
		swing_done.emit(null)
		return
	# The catch: the player turns to face you, holding the net up with it inside.
	if player.has_method("set_direction"):
		player.set_direction("down")
	set_pose("down")
	if _copy == null:
		_put_catch_in_net()
	state = State.CAUGHT
	swing_done.emit(caught)


## The caught Pokémon's global position (in the netting); the player's if none.
func catch_global_position() -> Vector2:
	if _copy != null and is_instance_valid(_copy):
		return _copy.global_position
	return player.global_position if player != null else global_position


# ---- hit test ---------------------------------------------------------------

## The box a swing facing `dir` covers: the player's body, stretched REACH px forward and
## SIDE_REACH px to each side.
static func catch_rect(player_node: Node2D, dir: String) -> Rect2:
	var body := FollowingPokemon.player_rect(player_node)
	match dir:
		"up":
			return body.grow_individual(SIDE_REACH, REACH, SIDE_REACH, 0.0)
		"left":
			return body.grow_individual(REACH, SIDE_REACH, 0.0, SIDE_REACH)
		"right":
			return body.grow_individual(0.0, SIDE_REACH, REACH, SIDE_REACH)
	return body.grow_individual(SIDE_REACH, 0.0, SIDE_REACH, REACH)


## The wild Pokémon a swing facing `dir` would catch (nearest first), null for none. Any
## FollowingPokemon.capturable() one - never your follower, a home Pokémon or a tank fish.
static func find_target(player_node: Node2D, dir: String) -> OverworldPokemon:
	var box := catch_rect(player_node, dir)
	var ahead: Vector2 = OverworldPokemon.DIR_VECTORS.get(dir, Vector2.DOWN)
	var best: OverworldPokemon = null
	var best_d := INF
	for node in player_node.get_tree().get_nodes_in_group(OverworldPokemon.ALL_GROUP):
		if not FollowingPokemon.capturable(node):
			continue
		var p := node as OverworldPokemon
		var art := FollowingPokemon.art_rect(p)
		if not box.intersects(art):
			continue
		var to_it := art.get_center() - player_node.global_position
		if to_it.dot(ahead) < -BEHIND_TOLERANCE:
			continue
		var d := to_it.length_squared()
		if d < best_d:
			best_d = d
			best = p
	return best


# ---- drawing ----------------------------------------------------------------

func _apply_art(dir: String) -> void:
	var pose: Dictionary = POSES[dir]
	var key: String = pose["tex"]
	var tex := _texture(key)
	_art.texture = tex
	_art.flip_h = pose["flip"]
	_art.offset = -_art_point(GRIP[key], tex, pose["flip"])
	position = pose["hand"]


func _art_point(p: Vector2, tex: Texture2D, flip: bool) -> Vector2:
	if flip and tex != null:
		return Vector2(tex.get_width() - p.x, p.y)
	return p


static func _texture(key: String) -> Texture2D:
	if not _tex_cache.has(key):
		var path: String = TEXTURES[key]
		_tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[key]


## Before the player's sprite in the tree = drawn behind it; after = in front.
func _set_in_front(in_front: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var body := parent.get_node_or_null("AnimatedSprite2D")
	if body == null:
		return
	var mine := get_index()
	var theirs := body.get_index()
	if in_front and mine < theirs:
		parent.move_child(self, theirs)
	elif not in_front and mine > theirs:
		parent.move_child(self, theirs)


## A copy of the caught Pokémon (its down-facing frames) in the middle of the netting,
## over the net, wriggling. The real one is hidden and stays frozen until MapManager is done.
func _put_catch_in_net() -> void:
	var p := _caught
	if p == null or not is_instance_valid(p) or p.sprite == null:
		return
	_clear_copy()
	_copy = Sprite2D.new()
	_copy.texture = p.sprite.texture
	_copy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_copy.region_enabled = true
	_copy.region_filter_clip_enabled = true
	_copy.region_rect = Rect2(Vector2.ZERO, p.cell)
	var art_h := float(p.art_height()) * p.draw_scale()
	var s := p.draw_scale() * minf(1.0, CATCH_FIT / maxf(art_h, 1.0))
	_copy.scale = Vector2(s, s)
	# centre the ART (not the whole cell) on the netting
	_copy.offset = Vector2(0.0, p.cell.y * 0.5 - (p.art_top + p.art_bottom + 1) * 0.5)
	var key: String = POSES[facing]["tex"]
	_copy.position = _art.offset + _art_point(HOOP_CENTRE[key], _art.texture, _art.flip_h)
	_art.add_child(_copy)
	_copy_time = 0.0
	p.visible = false


func _clear_copy() -> void:
	if _copy != null and is_instance_valid(_copy):
		_copy.queue_free()
	_copy = null


func _process(delta: float) -> void:
	if _copy == null or not is_instance_valid(_copy) or _caught == null or not is_instance_valid(_caught):
		return
	_copy_time += delta * CATCH_WRIGGLE_FPS * ANIM_SPEED
	var col := int(_copy_time) % 4
	_copy.region_rect = Rect2(Vector2(col * _caught.cell.x, 0.0), _caught.cell)


# ---- miss -------------------------------------------------------------------

## The little "oh dear": a falling two-note sound and a sweat drop by the player's head.
func play_miss() -> void:
	_play_sfx(MISS_SFX, MISS_SFX_PITCH)
	if player == null or not is_instance_valid(player) or not ResourceLoader.exists(SWEAT_DROP):
		return
	var drop := Sprite2D.new()
	drop.texture = load(SWEAT_DROP)
	drop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drop.add_to_group("no_time_grade")
	var at: Vector2 = DROP_OFFSET.get(facing, DROP_OFFSET["down"])
	drop.position = at
	drop.scale = Vector2.ZERO
	drop.z_index = 1
	player.add_child(drop)
	var tw := drop.create_tween()
	tw.tween_property(drop, "scale", Vector2.ONE, DROP_POP_TIME / ANIM_SPEED).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(drop, "position:y", at.y + DROP_SLIDE, DROP_HOLD_TIME / ANIM_SPEED).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(drop, "modulate:a", 0.0, DROP_FADE_TIME / ANIM_SPEED)
	tw.tween_callback(drop.queue_free)


func _play_sfx(path: String, pitch: float) -> void:
	if ResourceLoader.exists(path):
		SoundManagerScript.play_sfx_from_path(path, pitch)

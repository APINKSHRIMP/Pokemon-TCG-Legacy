class_name Cutscene
extends Node

# ============================================================
# CUTSCENE — shared engine
# ============================================================
# The reusable half of a cutscene: locking the player, spawning throwaway actors,
# walking the player about, and running dialogue one line at a time.
#
# WRITING A NEW CUTSCENE
# ----------------------
#   1. class MyCutscene extends Cutscene, in Scripts/Cutscenes/.
#   2. Give it an async run() that reads top-to-bottom as the scene plays:
#
#        func run() -> void:
#            var rival := spawn("Ellie", "1Ellie_Dress", Vector2(120, 400))
#            await rival.walk_path([Vector2(-40, 400)], 180.0)
#            await player_face("left")
#            await say_all(speaker_for("Ellie"), ["Hey!!!", "Long time no see."])
#            finish()
#
# 3.
#
#        var cs := MyCutscene.new()
#        cs.install(self)
#        cs.run()
#
# Everything that takes time is awaitable, so the sequence is the code.
#
# INPUT is blocked from install() until finish().
#
# CROSSING A SCENE BOUNDARY (a forced battle) ends the object -- the map is
# unloaded.
# ============================================================

const ACTOR_SCENE := preload("res://Scenes/Objects/Cutscene_Actor_Scene.tscn")

# WALK is an ordinary stroll; SLOW is the deliberate, "we're being cinematic
# now" pace used for walking into position.
const PLAYER_WALK_SPEED: float = 80.0

# The player sprite's walk animation is authored for its own move_speed; a
# scripted walk at a different speed scales it to match, as CutsceneActor does.
const PLAYER_ANIM_REFERENCE_SPEED: float = 160.0

signal line_advanced

## A hall full of people (names starting AUDIENCE_PREFIX) on their feet: celebrate().
const AUDIENCE_PREFIX := "Spec_"
const CROWD_HOP_HEIGHT : float = 5.0
const CROWD_HOP_TIME : float = 0.16
const APPLAUSE := "res://Audio/SFX/Applause_Short.ogg"
const CONFETTI_BURSTS := 3
const CONFETTI_GAP : float = 1.1

var map: Node2D = null
var player: CharacterBody2D = null

var _actors: Array = []


# ============================================================
# LIFECYCLE
# ============================================================

## Attach to a map scene and take control.
func install(map_scene: Node2D) -> void:
	map = map_scene
	player = map_scene.get_node_or_null("Player") as CharacterBody2D
	if not is_inside_tree():
		map_scene.add_child(self)
	reclaim_player()


## Take control again mid-cutscene.
func reclaim_player() -> void:
	MapManager.cutscene_active = true
	if player != null and is_instance_valid(player):
		player.lock_movement()


## End the cutscene: control returns, spawned actors are removed, this frees itself.
func finish(keep_actors: bool = false) -> void:
	MapManager.cutscene_active = false
	MapManager.cutscene_speaker = {}
	if player != null and is_instance_valid(player):
		player.unlock_movement()
	if not keep_actors:
		for actor in _actors:
			if is_instance_valid(actor):
				actor.queue_free()
	_actors.clear()
	queue_free()


# ============================================================
# ACTORS
# ============================================================

## Spawn a cutscene-only character.
func spawn(actor_name: String, sprite: String, at: Vector2,
		facing: String = "down") -> CutsceneActor:
	var actor := ACTOR_SCENE.instantiate() as CutsceneActor
	actor.name = actor_name.replace(" ", "_")
	actor.sprite = sprite
	# Into the same container the map's own actors live in, so this character sits
	# in the same draw layer as everyone else rather than under the scenery.
	var parent: Node = map.get_node_or_null("OPPONENTS")
	# Interiors keep their cast in a nested container (the Town Hall's Tile_Maps/NPCS).
	if parent == null and MapManager._opponents_container != null \
			and is_instance_valid(MapManager._opponents_container) and map.is_ancestor_of(MapManager._opponents_container):
		parent = MapManager._opponents_container
	if parent == null:
		parent = map
	parent.add_child(actor)
	actor.global_position = at
	actor.face(facing)
	_actors.append(actor)
	return actor


## The speaker block a message box needs, read from All_NPC_Constant_Data.json so
## a cutscene never restates a character's colour or sprite.
func speaker_for(character_name: String, section: String = "opponents") -> Dictionary:
	var entry := CharacterSchedule.merge_constants({}, section, character_name)
	# A numbered story opponent ("Ellie 3") carries a friendly_name so the pill reads "ELLIE".
	return {
		"name":   str(entry.get("friendly_name", character_name)),
		"sprite": str(entry.get("sprite", "")),
		"colour": str(entry.get("message_colour", "")),
	}


# ============================================================
# DIALOGUE
# ============================================================

## One line, spoken by `speaker`.
func say(speaker: Dictionary, text: String) -> void:
	if _skipped:
		await _never
	MapManager.show_cutscene_message(text, speaker, func(): line_advanced.emit())
	await line_advanced


## A whole run of lines from one speaker.
func say_all(speaker: Dictionary, lines: Array) -> void:
	for line in lines:
		await say(speaker, str(line))


## A Yes/No question from `speaker`.
func ask(speaker: Dictionary, text: String) -> bool:
	var answer := [false]
	var on_yes := func() -> void:
		answer[0] = true
		line_advanced.emit()
	var on_no := func() -> void:
		line_advanced.emit()
	MapManager.show_cutscene_choice(text, speaker, on_yes, on_no)
	await line_advanced
	return answer[0]


## Take the box down.
func close_box() -> void:
	MapManager.end_cutscene_message()


# ============================================================
# THE PLAYER
# ============================================================

func player_face(direction: String) -> void:
	if player != null and is_instance_valid(player):
		player.set_direction(direction)


## Turn the player toward a GLOBAL position.
func player_face_position(target: Vector2) -> void:
	if player != null and is_instance_valid(player):
		player.face_toward(target)


## Walk the player to a GLOBAL position.
func player_walk_to(target: Vector2, speed: float = PLAYER_WALK_SPEED,
		facing: String = "") -> void:
	if player == null or not is_instance_valid(player):
		return
	var offset: Vector2 = target - player.global_position
	var distance: float = offset.length()
	if distance < 0.01:
		return
	var corner := MapPath.corner_of(map, player.global_position, target) if facing == "" else target
	if corner != target:
		await player_walk_to(corner, speed)
		await player_walk_to(target, speed)
		return

	var direction: String = facing
	if direction == "":
		if abs(offset.x) > abs(offset.y):
			direction = "right" if offset.x > 0.0 else "left"
		else:
			direction = "down" if offset.y > 0.0 else "up"

	# Same no-sliding rule the cutscene actors use: a forced walk of a few pixels
	# still plays a step or two rather than gliding the sprite into place.
	var timing := CutsceneActor.step_timing(player.animated_sprite, "walk_" + direction,
		distance, speed, PLAYER_ANIM_REFERENCE_SPEED)

	player.current_direction = direction
	player.animated_sprite.speed_scale = timing["scale"]
	player.animated_sprite.play("walk_" + direction)

	var tween := create_tween()
	tween.tween_property(player, "global_position", target, timing["duration"])

	# Re-assert the animation every frame rather than trusting one play() call to
	# stick.
	#
	# The completion flag is set from the signal and polled, rather than looping on the
	# tween and THEN awaiting `finished`: that ordering deadlocks, because the loop only
	# exits once the tween has already emitted, so the await that follows waits for a
	# signal that has been and gone. is_valid() is the second way out, for a tween
	# killed by a scene change before it ever finishes.
	var walk_done := false
	tween.finished.connect(func(): walk_done = true)
	while not walk_done and tween.is_valid():
		if not is_inside_tree() or not is_instance_valid(player):
			return
		player.animated_sprite.speed_scale = timing["scale"]
		player.animated_sprite.play("walk_" + direction)
		await get_tree().process_frame

	if not is_instance_valid(player):
		return
	player.animated_sprite.speed_scale = 1.0
	player.animated_sprite.play("idle_" + player.current_direction)


## Walk a series of GLOBAL points.
func player_walk_path(points: Array, speed: float = PLAYER_WALK_SPEED) -> void:
	for point in points:
		await player_walk_to(point, speed)


# ============================================================
# TIMING
# ============================================================

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if _skipped:
		await _never


# ============================================================
# SKIPPING
# ============================================================
# A small scene can be skipped with Escape / B: allow_skip() once it has begun, with whatever has to be
# true afterwards in `at_the_end`. The scene stops where it is behind a black sheet and ends.

const SKIP_FADE := 0.25
const SKIP_LAYER := 80
const SKIP_EDGE := 28.0

signal _never

var _skipped := false
var _at_the_end := Callable()
var _skip_hint: CanvasLayer = null


func allow_skip(at_the_end: Callable = func() -> void: pass) -> void:
	_at_the_end = at_the_end
	_skip_hint = CanvasLayer.new()
	_skip_hint.layer = SKIP_LAYER
	add_child(_skip_hint)
	var words := Label.new()
	words.text = "B  Skip" if InputDevice.using_pad() else "Esc  Skip"
	words.add_theme_font_override("font", UITheme.font("name"))
	words.add_theme_font_size_override("font_size", 22)
	words.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	words.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	words.add_theme_constant_override("outline_size", 6)
	words.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(SKIP_EDGE))
	_skip_hint.add_child(words)


func _input(event: InputEvent) -> void:
	if _skip_hint == null or _skipped or not UIInput.is_cancel(event):
		return
	get_viewport().set_input_as_handled()
	_skip()


func _skip() -> void:
	_skipped = true
	_skip_hint.queue_free()
	await fade_out(SKIP_FADE)
	close_box()
	_at_the_end.call()
	if player != null and is_instance_valid(player):
		player.camera.offset = Vector2.ZERO
	await fade_in(SKIP_FADE)
	finish()


# ============================================================
# FADE TO BLACK
# ============================================================
# A black sheet over the whole map, its lights and the map's UILAYER (layer 1) --
# so close_box() first.

const FADE_TIME: float = 0.45
const FADE_LAYER: int = 90

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null


## Applause, confetti from both sides and the whole crowd on its feet. Runs on its own.
func celebrate() -> void:
	for burst in CONFETTI_BURSTS:
		if not is_inside_tree():
			return
		MapManager._juice_blue_celebrate()
		_crowd_hops()
		await get_tree().create_timer(CONFETTI_GAP).timeout


## A short round of applause from whoever is watching.
func applause() -> void:
	SoundManagerScript.play_sfx_from_path(APPLAUSE)
	_crowd_hops()


func _crowd_hops() -> void:
	for node in MapManager._opponents_container.get_children():
		if not str(node.get("npc_name")).begins_with(AUDIENCE_PREFIX):
			continue
		var art := node.get("animated_sprite") as Node2D
		if art == null:
			continue
		var rest: Vector2 = node.get_meta("hop_rest", art.position)
		node.set_meta("hop_rest", rest)
		var tween := node.create_tween()
		tween.tween_interval(randf() * 0.5)
		for hop in randi_range(1, 3):
			tween.tween_property(art, "position:y", rest.y - CROWD_HOP_HEIGHT, CROWD_HOP_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(art, "position:y", rest.y, CROWD_HOP_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func fade_out(seconds: float = FADE_TIME) -> void:
	_ensure_fade_sheet()
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 1.0, seconds)
	await tween.finished


func fade_in(seconds: float = FADE_TIME) -> void:
	if _fade_rect == null:
		return
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 0.0, seconds)
	await tween.finished


## White words on the black of a fade_out(), on their own for a few seconds.
func title_card(text: String, font_size: int, seconds: float = 3.5) -> void:
	_ensure_fade_sheet()
	var title := Label.new()
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UITheme.font("name"))
	title.add_theme_font_size_override("font_size", font_size)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.set_anchors_preset(Control.PRESET_FULL_RECT)
	title.modulate.a = 0.0
	_fade_layer.add_child(title)
	var tween := title.create_tween()
	tween.tween_property(title, "modulate:a", 1.0, 0.9)
	tween.tween_interval(seconds)
	tween.tween_property(title, "modulate:a", 0.0, 0.9)
	await tween.finished
	title.queue_free()


func _ensure_fade_sheet() -> void:
	if _fade_rect != null:
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = FADE_LAYER
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0, 0, 0, 0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)


## The view slides over to a GLOBAL point; the player's own position brings it back.
func look_at_point(point: Vector2, seconds: float = 1.0) -> void:
	var view: Camera2D = player.camera
	view.create_tween().set_trans(Tween.TRANS_SINE).tween_property(view, "offset",
		player.camera_middle(point) - player.camera_middle(player.global_position), seconds)


## The view goes home to the player.
func look_back(seconds: float = 1.0) -> void:
	player.camera.create_tween().set_trans(Tween.TRANS_SINE).tween_property(player.camera, "offset", Vector2.ZERO, seconds)


# ============================================================
# TRIGGER ZONES
# ============================================================
# A cutscene trigger is a RECTANGLE, tested against a point, not an Area2D
# subscription.
#
# The rect is read from a node in the map scene when one exists, so the zone can be
# dragged around in the editor; `fallback` is used when it doesn't.

func zone_rect(node_name: String, fallback: Rect2) -> Rect2:
	if map == null:
		return fallback
	var node := map.find_child(node_name, true, false)
	if node == null:
		return fallback

	var shape_node: CollisionShape2D = node as CollisionShape2D
	if node is Area2D:
		for child in node.get_children():
			if child is CollisionShape2D:
				shape_node = child
				break

	if shape_node != null and shape_node.shape is RectangleShape2D:
		var size: Vector2 = (shape_node.shape as RectangleShape2D).size
		return Rect2(shape_node.global_position - size * 0.5, size)

	if node is Node2D:
		return Rect2((node as Node2D).global_position - fallback.size * 0.5, fallback.size)

	return fallback


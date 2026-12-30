class_name SmallScene
extends PartyCutscene
## THE SMALL SCENES of everyday life: a few lines, somebody walking about, sometimes a present. They are data, not code:
## NPC_and_Opponent_Data/Small_Scenes.json, a list of
##
##   id, title   the title is for the debug menu
##   map, at     where it plays: its people stand there until the player comes within `near` px of `at`
##   region      Travel's region (default harbour); days ("2-6"), times ("M,A") and requires as in the Characters files
##   player      1 or 2: only for the first or the second player
##   cast        name -> [sprite, x, y, facing, message colour]; the three friends only need [x, y, facing].
##               Somebody whose facing is "away" can't be seen until a step brings them in
##   steps       one after another:
##                 ["say", who, text]           who "" = a plain line      ["wait", seconds]
##                 ["walk", who, x, y]          ["run", who, x, y]         ["leave", who, x, y]    walks off and is gone
##                 ["enter", who, x, y]         comes into sight where they stand and walks there
##                 ["come", who]                over to the player         ["go", who]             the player over to them
##                 ["face", who, other]         other: a direction, somebody's name or "player"; who may be "player"
##                 ["hop", who]                 ["emote", who, "!"]        ["sfx", "GiftReceived"]
##                 ["look", x, y]  ["back"]     the camera                 ["together", [step, step ...]]
##                 ["give", "base1-1, base1-1", words]
##
## At most one of them in a time of day, each only once. Escape skips one; its presents are given all the same.

const FILE := "res://NPC_and_Opponent_Data/Small_Scenes.json"
const SOUND := "res://Audio/SFX/%s.ogg"
const SEEN := "small_%s"
const SLOT_KEY := "small_scene_slot"
const NEAR := 85.0
const RUN_SPEED := 130.0
const AWAY := "away"
const HOP := 6.0
const HOP_TIME := 0.13
const FRIENDLY := 26.0
const PLAYER := "player"
const OUT_OF_SIGHT := 460.0

static var _all: Array = []

var _scene: Dictionary = {}
var _started := false
var _given := 0


static func scenes() -> Array:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


static func seen(id: String) -> bool:
	return GameState.has_flag(SEEN % id)


static func is_due(scene: Dictionary) -> bool:
	if Travel.region() != scene.get("region", Travel.HARBOUR) or seen(scene["id"]) or GameState.progress.get(SLOT_KEY, "") == _slot():
		return false
	var second := SecondPlayer.is_active()
	if scene.has("player") and int(scene["player"]) != (2 if second else 1) or not second and not GameState.has_flag(GameState.INTRO_DONE_FLAG):
		return false
	return CharacterSchedule.days_match(scene.get("days"), GameState.get_date()) \
			and CharacterSchedule.times_match(scene.get("times"), GameState.get_time()) \
			and MapManager.evaluate_condition(CharacterSchedule.to_condition(scene.get("requires")))


static func _slot() -> String:
	return "%s %d %s" % [Travel.region(), GameState.get_date(), GameState.get_time()]


## Puts the people of the first scene that can happen here in their places.
static func wait_on(map_scene: BaseMapScene) -> void:
	for scene: Dictionary in scenes():
		if scene["map"] == map_scene.get_map_data_name() and is_due(scene):
			var small := SmallScene.new()
			small._scene = scene
			small.map = map_scene
			map_scene.add_child(small)
			small._take_places()
			return


func _take_places() -> void:
	take_over(_scene["cast"].keys())
	for who: String in _scene["cast"]:
		var about: Array = _scene["cast"][who]
		var friendly := LOOKS.has(who)
		var where := Vector2(about[0], about[1]) if friendly else Vector2(about[1], about[2])
		var facing: String = about[2 if friendly else 3]
		var shown := "down" if facing == AWAY else facing
		var actor := add_friend(who, where, shown) if friendly else spawn(who, about[0], where, shown)
		_cast[who] = actor
		if facing == AWAY:
			actor.modulate.a = 0.0


func speaker(who: String) -> Dictionary:
	if LOOKS.has(who) or not _scene["cast"].has(who):
		return super(who)
	var about: Array = _scene["cast"][who]
	return {"name": who, "sprite": about[0], "colour": about[4], "node": _cast[who]}


func _process(_delta: float) -> void:
	if _started or MapManager.cutscene_active:
		return
	if not is_due(_scene):
		_pack_up()
		return
	var walker := map.get_node("Player") as CharacterBody2D
	var at: Array = _scene["at"]
	if walker.can_move and walker.global_position.distance_to(Vector2(at[0], at[1])) < float(_scene.get("near", NEAR)):
		_started = true
		_play()


## Its time is over and nobody came.
func _pack_up() -> void:
	set_process(false)
	for actor: Node in _cast.values():
		actor.queue_free()
	MapManager.respawn_cast()
	queue_free()


func _play() -> void:
	install(map)
	allow_skip(_leave_it_done)
	await _run(_scene["steps"])
	close_box()
	_leave_it_done()
	_stay()


func _leave_it_done() -> void:
	var gifts: Array = _scene["steps"].filter(func(step: Array) -> bool: return step[0] == "give")
	for gift: Array in gifts.slice(_given):
		GameState.give_cards(gift[1])
	GameState.progress[SLOT_KEY] = _slot()
	GameState.set_flag(SEEN % _scene["id"])
	MapManager.respawn_cast()


## Nobody vanishes: strangers can still be talked to where they stand, and friends are there until the player has gone.
func _stay() -> void:
	var last_words := {}
	for step: Array in _scene["steps"]:
		if step[0] == "say":
			last_words[step[1]] = step[2]
	for who: String in _cast:
		var actor := friend(who)
		if actor.visible and actor.modulate.a > 0.0 and not LOOKS.has(who):
			MapManager.spawn_npc_entry({"name": who, "sprite": actor.sprite, "message_colour": _scene["cast"][who][4],
					"position": {"x": actor.position.x, "y": actor.position.y}, "pattern": "idle_" + actor.current_facing,
					"meet_text": last_words.get(who, ""), "repeat_text": last_words.get(who, "")})
			actor.queue_free()
	var friends: Array = _cast.keys().filter(func(who: String) -> bool: return LOOKS.has(who))
	if friends.is_empty():
		finish()
		return
	take_over(friends)
	MapManager.cutscene_active = false
	player.unlock_movement()
	_skip_hint.queue_free()
	_skip_hint = null
	while player.global_position.distance_to(friend(friends[0]).global_position) < OUT_OF_SIGHT:
		await get_tree().create_timer(0.5).timeout
	MapManager.set_people_visible(friends, true)
	for who: String in friends:
		friend(who).queue_free()
	queue_free()


func _run(steps: Array) -> void:
	for step: Array in steps:
		if step[0] != "say":
			close_box()
		await _do(step)
		if _skipped:
			await _never


func _do(step: Array) -> void:
	match step[0]:
		"say":
			await line([step[1], step[2]])
		"wait":
			await wait(step[1])
		"walk":
			await _walk(step[1], Vector2(step[2], step[3]), PARTY_SPEED)
		"run":
			await _walk(step[1], Vector2(step[2], step[3]), RUN_SPEED)
		"leave":
			await send_away(step[1], Vector2(step[2], step[3]))
		"enter":
			friend(step[1]).create_tween().tween_property(friend(step[1]), "modulate:a", 1.0, APPEAR_TIME)
			await _walk(step[1], Vector2(step[2], step[3]), PARTY_SPEED)
		"come":
			var way := MapPath.find(map, friend(step[1]).global_position, player.global_position)
			await friend(step[1]).glide_path(MapPath.trimmed(friend(step[1]).global_position, way, FRIENDLY), PARTY_SPEED)
			_turn(step[1], PLAYER)
			_turn(PLAYER, step[1])
		"go":
			var there := friend(step[1]).global_position
			await player_walk_path(MapPath.trimmed(player.global_position, MapPath.find(map, player.global_position, there), FRIENDLY))
			_turn(PLAYER, step[1])
			_turn(step[1], PLAYER)
		"face":
			_turn(step[1], step[2])
		"hop":
			await _hop(_who(step[1]))
		"emote":
			await SpeechEmote.play(_who(step[1]), step[2])
		"sfx":
			SoundManagerScript.play_sfx_from_path(SOUND % step[1])
		"look":
			await look_at_point(Vector2(step[1], step[2]))
		"back":
			await look_back()
		"together":
			await _together(step[1])
		"give":
			_given += 1
			GameState.give_cards(step[1])
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)
			await notice(step[2])
		_:
			push_error("SmallScene %s: no step called %s" % [_scene["id"], step[0]])


func _together(steps: Array) -> void:
	var left := [steps.size()]
	for step: Array in steps:
		_one_of(step, left)
	while left[0] > 0:
		await get_tree().process_frame


func _one_of(step: Array, left: Array) -> void:
	await _do(step)
	left[0] -= 1


func _who(who: String) -> Node2D:
	return player if who == PLAYER else friend(who)


func _walk(who: String, to: Vector2, speed: float) -> void:
	if who == PLAYER:
		await player_walk_path(MapPath.find(map, player.global_position, to), speed)
	else:
		await walk_person(who, to, speed)


func _turn(who: String, other: String) -> void:
	var actor := _who(who)
	if other in ["up", "down", "left", "right"]:
		if who == PLAYER:
			player_face(other)
		else:
			actor.face(other)
	elif who == PLAYER:
		player_face_position(_who(other).global_position)
	else:
		actor.face_position(_who(other).global_position)


func _hop(who: Node2D) -> void:
	var sprite: Node2D = who.get("animated_sprite")
	var rest := sprite.position.y
	var tween := who.create_tween()
	tween.tween_property(sprite, "position:y", rest - HOP, HOP_TIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "position:y", rest, HOP_TIME).set_ease(Tween.EASE_IN)
	await tween.finished

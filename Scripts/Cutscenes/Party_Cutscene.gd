class_name PartyCutscene
extends Cutscene
## A cutscene with Ellie, Olly and Alexander in it: who they are, their lines as [who, text] pairs,
## and walking about together with the player in front.

const LOOKS := {"Ellie": "1Ellie_Hoodie", "Olly": "1Olly_Jeans_Bag", "Alexander": "1Alexander"}
const COLOURS := {"Ellie": "light_pink", "Olly": "aqua", "Alexander": "yellow"}
const ORDER := ["Ellie", "Olly", "Alexander"]
const PARTY_SPEED := 80.0
const PARTY_GAP := 24.0
const BEAT := 0.35

var _cast: Dictionary = {}


## A map's Marker2D, or `fallback` until the map has one.
func marker(marker_name: String, fallback: Vector2 = Vector2.INF) -> Vector2:
	var node := map.get_node_or_null(marker_name) as Node2D
	if node != null:
		return node.global_position
	return player.global_position if fallback == Vector2.INF else fallback


func add_friend(who: String, at: Vector2, facing: String = "down") -> CutsceneActor:
	var actor := spawn(who, LOOKS[who], at, facing)
	_cast[who] = actor
	return actor


## Somebody other than the three, spoken for by their entry in All_NPC_Constant_Data.json.
func add_person(who: String, at: Vector2, facing: String = "down") -> CutsceneActor:
	var actor := spawn(who, str(speaker_for(who, "npcs")["sprite"]), at, facing)
	_cast[who] = actor
	return actor


func friend(who: String) -> CutsceneActor:
	return _cast.get(who) as CutsceneActor


func speaker(who: String) -> Dictionary:
	if not LOOKS.has(who):
		var block := speaker_for(who, "npcs")
		block["node"] = _cast.get(who)
		return block
	return {"name": who, "sprite": LOOKS[who], "colour": COLOURS[who], "node": _cast.get(who)}


## [who, text]; an empty `who` is a plain system line.
func line(pair: Array) -> void:
	await say(speaker(pair[0]) if pair[0] != "" else {}, pair[1])


func lines(pairs: Array) -> void:
	for pair in pairs:
		await line(pair)


func notice(text: String) -> void:
	MapManager.show_big_notice(text, func(): line_advanced.emit())
	await line_advanced
	close_box()


## Everyone turns to look at a GLOBAL point.
func all_face(point: Vector2) -> void:
	player_face_position(point)
	for who in ORDER:
		if friend(who) != null:
			friend(who).face_position(point)


## The view slides over to a GLOBAL point; the player's own position brings it back.
func look_at_point(point: Vector2, seconds: float = 1.0) -> void:
	var view: Camera2D = player.camera
	view.create_tween().set_trans(Tween.TRANS_SINE).tween_property(view, "offset", point - player.global_position, seconds)


## The three stand in a line behind the player (`behind` = which way that is).
func line_up(behind: Vector2) -> void:
	for i in ORDER.size():
		var at := player.global_position + behind * PARTY_GAP * (i + 1)
		if friend(ORDER[i]) == null:
			add_friend(ORDER[i], at)
		else:
			friend(ORDER[i]).global_position = at


## The player walks to a GLOBAL point round the walls with the others following on.
func walk_party(to: Vector2) -> void:
	var from := player.global_position
	var path := MapPath.find(map, from, to)
	for i in ORDER.size():
		var who := friend(ORDER[i])
		if who != null:
			who.glide_path(MapPath.trimmed(who.global_position, [from] + path, PARTY_GAP * (i + 1)), PARTY_SPEED)
	await player_walk_path(path, PARTY_SPEED)
	await wait(BEAT)


## The three come up beside the player, two on one side and one on the other, all looking at `point`.
func gather(point: Vector2) -> void:
	var side := player.global_position.direction_to(point).orthogonal() * PARTY_GAP
	if absf(side.x) > absf(side.y) and side.x < 0.0:
		side = -side
	for i in ORDER.size():
		friend(ORDER[i]).glide_to(player.global_position + side * [-1.0, 1.0, 2.0][i], PARTY_SPEED)
	await wait(0.7)
	all_face(point)


## One person walks to a GLOBAL point round the walls.
func walk_person(who: String, to: Vector2, speed: float = PARTY_SPEED) -> void:
	var actor := friend(who)
	await actor.glide_path(MapPath.find(map, actor.global_position, to), speed)


## Off they go toward a GLOBAL point, and out of sight there or `after` px along the way.
func send_away(who: String, to: Vector2, speed: float = PARTY_SPEED, after: float = INF) -> void:
	var actor := friend(who)
	var from := actor.global_position
	var path := MapPath.find(map, from, to)
	await actor.glide_path(MapPath.trimmed(from, path, maxf(MapPath.length(from, path) - after, 0.0)), speed)
	if is_instance_valid(actor):
		var tween := actor.create_tween()
		tween.tween_property(actor, "modulate:a", 0.0, 0.25)
		await tween.finished
		actor.visible = false

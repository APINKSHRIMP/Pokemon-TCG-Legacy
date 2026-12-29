class_name PartyCutscene
extends Cutscene
## A cutscene with Ellie, Olly and Alexander in it: who they are, their lines as [who, text] pairs,
## and walking about together with the player in front.

const LOOKS := {"Ellie": "1Ellie_Hoodie", "Olly": "1Olly_Jeans_Bag", "Alexander": "1Alexander"}
const COLOURS := {"Ellie": "light_pink", "Olly": "aqua", "Alexander": "yellow"}
const ORDER := ["Ellie", "Olly", "Alexander"]
const PARTY_SPEED := 80.0
const PARTY_GAP := 24.0
const CATCH_UP := 1.25
const IN_THE_WAY := 15.0
const STEP_ASIDE := 20.0
const BESIDE := 12.0
const APPEAR_TIME := 0.15
const BEAT := 0.35

var _cast: Dictionary = {}
## People walking about on their own just now: nobody_busy() waits for them.
var _busy := 0
var _rods: Array = []
## who -> a sprite worn for this scene instead of the usual one.
var outfits: Dictionary = {}


## A map's Marker2D, or `fallback` until the map has one.
func marker(marker_name: String, fallback: Vector2 = Vector2.INF) -> Vector2:
	var node := map.get_node_or_null(marker_name) as Node2D
	if node != null:
		return node.global_position
	return player.global_position if fallback == Vector2.INF else fallback


func add_friend(who: String, at: Vector2, facing: String = "down") -> CutsceneActor:
	var actor := spawn(who, outfits.get(who, LOOKS[who]), at, facing)
	_cast[who] = actor
	return actor


## Somebody other than the three, spoken for by their entry in All_NPC_Constant_Data.json.
func add_person(who: String, at: Vector2, facing: String = "down") -> CutsceneActor:
	var actor := spawn(who, str(_about(who)["sprite"]), at, facing)
	_cast[who] = actor
	return actor


## Name, sprite and colour of somebody the player may or may not be able to battle.
func _about(who: String) -> Dictionary:
	var about := speaker_for(who, "npcs")
	return about if about["sprite"] != "" else speaker_for(who)


func friend(who: String) -> CutsceneActor:
	return _cast.get(who) as CutsceneActor


func speaker(who: String) -> Dictionary:
	if not LOOKS.has(who):
		var block := _about(who)
		block["node"] = _cast.get(who)
		return block
	return {"name": who, "sprite": outfits.get(who, LOOKS[who]), "colour": COLOURS[who], "node": _cast.get(who)}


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


## These people of the map's own make way for the scene's.
func take_over(names: Array) -> void:
	MapManager.set_people_visible(names, false)


## The player comes over to a GLOBAL spot and looks at `at`.
func come_to(spot: Vector2, at: Vector2) -> void:
	await player_walk_path(MapPath.find(map, player.global_position, spot))
	player_face_position(at)


## The four Pokémon with the most HP in a deck file.
func _showcase(path: String) -> Array:
	var ids: Array = []
	for row in JSON.parse_string(FileAccess.get_file_as_string(path)):
		if str(GameDataManager.card(row["id"]).get("supertype", "")).begins_with("Pok"):
			ids.append(row["id"])
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(GameDataManager.card(a).get("hp", 0)) > int(GameDataManager.card(b).get("hp", 0)))
	return ids.slice(0, 4)


## The player and these people turn to the water below with a rod each.
func go_fishing(who: Array) -> void:
	player_face("down")
	for person in [player] + who.map(friend):
		if person is CutsceneActor:
			person.face("down")
		var rod := WorldObjectBase.make_rod("down")
		person.add_child(rod)
		_rods.append(rod)
	await wait(BEAT)


func stop_fishing() -> void:
	for rod: Node in _rods:
		rod.queue_free()
	_rods.clear()


## Somebody fishing pulls one out, and it goes back in.
func land_a_fish(who: String, species: String) -> void:
	var actor := friend(who)
	for rod: Node in _rods.filter(func(r: Node) -> bool: return r.get_parent() == actor):
		_rods.erase(rod)
		rod.queue_free()
	actor.movement_pattern = "idle_down"
	NpcFishCatch.play(actor, species)
	while actor.fish_catch_busy:
		await get_tree().process_frame
	actor.movement_pattern = "cutscene"


## The player and all three round a table, behind a fade: markers "<table>_Player", "<table>_Ellie" ...
func sit_down(table: String) -> void:
	await fade_out()
	player.global_position = marker(table + "_Player")
	for who in ORDER:
		var seat := marker("%s_%s" % [table, who])
		if friend(who) == null:
			add_friend(who, seat)
		friend(who).global_position = seat
	var middle := marker(table + "_Player").lerp(marker(table + "_Alexander"), 0.5)
	player_face("right" if player.global_position.x < middle.x else "left")
	for who in ORDER:
		friend(who).face("right" if friend(who).global_position.x < middle.x else "left")
	await fade_in()
	await wait(BEAT)


## Everyone turns to look at a GLOBAL point.
func all_face(point: Vector2) -> void:
	player_face_position(point)
	for who in ORDER:
		if friend(who) != null:
			friend(who).face_position(point)


## The view slides over to a GLOBAL point; the player's own position brings it back.
func look_at_point(point: Vector2, seconds: float = 1.0) -> void:
	var view: Camera2D = player.camera
	view.create_tween().set_trans(Tween.TRANS_SINE).tween_property(view, "offset",
		player.camera_middle(point) - player.camera_middle(player.global_position), seconds)


func nobody_busy() -> void:
	while _busy > 0:
		await get_tree().process_frame


## The three are still on the other side of the door the player has just come through: walk_party() brings them out of it
## one after another.
func behind_the_door() -> void:
	for who in ORDER:
		add_friend(who, player.global_position).modulate.a = 0.0


## The player walks to a GLOBAL point round the walls and the others fall in behind, the nearest first. Anybody
## standing in the way steps aside until the player is past.
func walk_party(to: Vector2) -> void:
	var from := player.global_position
	var line: Array = [from] + MapPath.find(map, from, to)
	var length := MapPath.length(from, line)
	var walkers := [{"who": player, "route": line, "stop": length, "after": 0.0, "aside": 0.0, "done": 0.0}]
	var others := []
	for actor: CutsceneActor in ORDER.map(friend):
		if actor != null:
			others.append([actor] + MapPath.nearest(line, actor.global_position, PARTY_GAP * 4.0))
	others.sort_custom(func(a: Array, b: Array) -> bool:
		return a[1] < b[1] or (is_equal_approx(a[1], b[1]) and a[2] < b[2]))
	for i in others.size():
		walkers.append(_fall_in(others[i][0], others[i][1], others[i][2], others[i][3], line, length, PARTY_GAP * (i + 1)))
	var walked := 0.0
	while walkers.any(func(w: Dictionary) -> bool: return w["done"] < w["stop"]):
		var step := PARTY_SPEED * get_process_delta_time()
		walked += step
		for w: Dictionary in walkers:
			var goal := minf(maxf(walked - w["after"], minf(walked, w["aside"])), w["stop"])
			_walk_on(w, minf(goal, w["done"] + step * CATCH_UP))
		await get_tree().process_frame
	await wait(BEAT)


## How one of the others joins the line `gap` px behind the player: `along` / `off` / `corner` are MapPath.nearest()'s.
func _fall_in(actor: CutsceneActor, along: float, off: float, corner: int, line: Array, length: float, gap: float) -> Dictionary:
	var route: Array = [actor.global_position]
	var aside := 0.0
	if along > 0.0 and off < IN_THE_WAY:
		var out: Vector2 = line[corner - 1].direction_to(line[corner]).orthogonal() * STEP_ASIDE
		var spot := actor.global_position + out
		route.append(spot if MapPath.is_free(map, spot) else actor.global_position - out)
		aside = STEP_ASIDE
	route.append(MapPath.along(line, along)[0])
	var joins := MapPath.length(route[0], route)
	route.append_array(line.slice(corner))
	return {"who": actor, "route": route, "stop": maxf(joins + length - along - gap, aside), "after": along + gap - joins,
			"aside": aside, "done": 0.0}


## Puts a walker `far` px along their route, walking, or standing if that is where they are already.
func _walk_on(walker: Dictionary, far: float) -> void:
	var who: Node2D = walker["who"]
	var sprite: AnimatedSprite2D = who.animated_sprite
	if far <= walker["done"]:
		if sprite.animation.begins_with("walk_"):
			sprite.speed_scale = 1.0
			sprite.play(sprite.animation.replace("walk_", "idle_"))
		return
	if who.modulate.a == 0.0:
		who.create_tween().tween_property(who, "modulate:a", 1.0, APPEAR_TIME)
	walker["done"] = far
	var at := MapPath.along(walker["route"], far)
	who.global_position = at[0]
	if who is CutsceneActor:
		who.face_along(at[1])
		sprite.speed_scale = PARTY_SPEED / CutsceneActor.ANIM_REFERENCE_SPEED
		sprite.play("walk_" + who.current_facing)
	else:
		var way: Vector2 = at[1]
		who.current_direction = ("right" if way.x > 0.0 else "left") if absf(way.x) > absf(way.y) else ("down" if way.y > 0.0 else "up")
		sprite.speed_scale = PARTY_SPEED / PLAYER_ANIM_REFERENCE_SPEED
		sprite.play("walk_" + who.current_direction)


## The three come up beside the player in a row, each on the side they are nearest, and everyone looks at `point`.
func gather(point: Vector2) -> void:
	var side := player.global_position.direction_to(point).orthogonal()
	if absf(side.x) > absf(side.y) and side.x < 0.0:
		side = -side
	var others := ORDER.map(friend).filter(func(actor: CutsceneActor) -> bool: return actor != null)
	others.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	var stand := {-1: 0, 1: 0}
	for actor: CutsceneActor in others:
		var off := (actor.global_position - player.global_position).dot(side)
		var way: int = (-1 if stand[-1] <= stand[1] else 1) if absf(off) < BESIDE else int(signf(off))
		if not MapPath.is_free(map, player.global_position + side * PARTY_GAP * (stand[way] + 1) * way):
			way = -way
		stand[way] += 1
		_come_to(actor, player.global_position + side * PARTY_GAP * stand[way] * way)
	await nobody_busy()
	all_face(point)


func _come_to(actor: CutsceneActor, spot: Vector2) -> void:
	_busy += 1
	if actor.modulate.a == 0.0:
		actor.create_tween().tween_property(actor, "modulate:a", 1.0, APPEAR_TIME)
	await actor.glide_to(spot, PARTY_SPEED)
	_busy -= 1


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

class_name Dolls
extends RefCounted
## POKÉMON DOLLS: bought one of each, and put anywhere in the player's house from the phone.
## progress[OWNED] = [name]; progress[OUT] = [{"name", "map", "x", "y"}], the ones standing somewhere.

const OWNED := "dolls"
const OUT := "dolls_out"
const FLAG := "has_dolls"
const FOLDER := "res://Image_Assets/Dolls/"


static func owned() -> Array:
	return (GameState.progress.get(OWNED, []) as Array).duplicate()


static func has(doll: String) -> bool:
	return doll in owned()


static func add(doll: String) -> void:
	if has(doll):
		return
	GameState.progress[OWNED] = owned() + [doll]
	GameState.set_flag(FLAG)
	GameState.save_progress()


static func texture(doll: String) -> Texture2D:
	var path := FOLDER + doll + ".png"
	return load(path) if ResourceLoader.exists(path) else null


static func out() -> Array:
	return (GameState.progress.get(OUT, []) as Array).duplicate(true)


static func is_out(doll: String) -> bool:
	return out().any(func(d: Dictionary) -> bool: return d["name"] == doll)


static func put_down(map: Node, doll: String, at: Vector2) -> void:
	var list := out()
	list.append({"name": doll, "map": _map_name(map), "x": roundf(at.x), "y": roundf(at.y)})
	GameState.progress[OUT] = list
	GameState.save_progress()
	HouseDoll.stand(map, list.back())


static func pick_up(doll: String) -> void:
	GameState.progress[OUT] = out().filter(func(d: Dictionary) -> bool: return d["name"] != doll)
	GameState.save_progress()
	for node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(HouseDoll.GROUP):
		if (node as HouseDoll).doll == doll:
			node.queue_free()


## Every doll left on this map, as it loads.
static func fill(map: Node) -> void:
	for d: Dictionary in out():
		if d["map"] == _map_name(map):
			HouseDoll.stand(map, d)


static func _map_name(map: Node) -> String:
	return map.scene_file_path.get_file().get_basename()

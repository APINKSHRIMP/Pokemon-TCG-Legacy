extends Node

## Developer checks that need the autoloads. Run the scene Scenes/Autotest/Dev_Check.tscn with, after "--":
##   --scripts                      compiles every script in the project and lists the ones that fail (headless is fine)
##   --map=NAME[,NAME]              loads each map and saves a picture of the whole of it (needs a window)
##     --day=13 --time=Afternoon    the slot to load it in
##     --flags=a,b                  progress flags to raise first
##     --beaten=NAME|NAME           opponents already beaten
##     --from=MAP                   walked in from that map (a door)
##     --sprite=NAME                the player's sprite
##     --set=key:value,key:value    whole-number progress values
##     --advance                    presses Confirm all through --wait, and prints whether the player is free after it
##     --keys=m,right,space,shot    presses each key in turn (KEY_ names); wait1.5 pauses, shot saves the screen, click:x:y clicks
##     --print=a,b                  progress values to print at the end
##     --wait=SECONDS               time before the picture (a cutscene playing)
##     --items=a,b                  key items owned
##     --at=x,y --zoom=2            a close-up around a point instead of the whole map
##     --out=DIR                    where the pictures go
## Maps need APPDATA pointing inside the temp folder (it starts a new game in slot 1), and refuse to run otherwise.

const SETTLE_FRAMES := 90

var _args: Dictionary = {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if _args.has("scripts"):
		_check_scripts()
		get_tree().quit()
		return
	# The new game below wipes save slot 1: never do that to the real saves.
	if not OS.get_user_data_dir().to_lower().contains("temp/"):
		print("ERROR: point APPDATA at a folder inside the temp folder first")
		get_tree().quit(1)
		return
	GameState.start_new_game(1)
	GameState.apply_new_game_answers(GameState.FAMILIARITY_PLAYED, false)
	GameState.progress[GameState.INTRO_DONE_FLAG] = true
	GameState.update_current_data({"name": "Tester", "sprite": _args.get("sprite", "1Ellie_Dress")})
	get_tree().current_scene = null   # so changing map does not free this node
	await get_tree().process_frame
	await get_tree().process_frame
	for map_name in String(_args.get("map", "")).split(",", false):
		await _shoot(map_name)
	get_tree().quit()


func _check_scripts() -> void:
	var bad := 0
	var total := 0
	for path in _gd_files("res://Scripts"):
		total += 1
		var script = load(path)
		if script == null or not (script as GDScript).can_instantiate() and not (script as GDScript).is_abstract():
			bad += 1
			print("FAILED ", path)
	print("SCRIPTS CHECKED %d, FAILED %d" % [total, bad])


func _gd_files(dir: String) -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir + "/" + d))
	return out


func _shoot(map_name: String) -> void:
	GameState.progress["date"] = int(_args.get("day", "13"))
	GameState.progress["time"] = String(_args.get("time", "Afternoon"))
	for flag in String(_args.get("flags", "")).split(",", false):
		GameState.progress[flag] = true
	for who in String(_args.get("beaten", "")).split("|", false):
		GameState.mark_opponent_beaten(who)
	for item in String(_args.get("items", "")).split(",", false):
		GameState.add_item_to_collection(item)
	for pair in String(_args.get("set", "")).split(",", false):
		GameState.progress[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
	GameState.entering_from = String(_args.get("from", ""))
	get_tree().change_scene_to_file("res://Scenes/Map_Scenes/%s.tscn" % map_name)
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await _wait_through(float(_args.get("wait", "0")))
	if _args.has("keys"):
		await _press_keys(String(_args["keys"]).split(",", false))
		return
	if _args.has("print"):
		for key in String(_args["print"]).split(",", false):
			print("SAVED VALUE ", key, " = ", GameState.progress.get(key))
	if _args.has("advance"):
		print("SAVED STATE cutscene running: ", MapManager.cutscene_active, ", scene: ", get_tree().current_scene.name)
	var scene := get_tree().current_scene
	var bounds := _map_bounds(scene)
	var cam := Camera2D.new()
	scene.add_child(cam)
	var view := get_viewport().get_visible_rect().size
	if _args.has("at"):
		var at := String(_args["at"]).split(",")
		cam.global_position = Vector2(float(at[0]), float(at[1]))
		cam.zoom = Vector2.ONE * float(_args.get("zoom", "2"))
	else:
		cam.global_position = bounds.get_center()
		cam.zoom = Vector2.ONE * minf(view.x / bounds.size.x, view.y / bounds.size.y)
	cam.make_current()
	for i in 20:
		await get_tree().process_frame
	var file := "%s/%s_%s_%s.png" % [_args.get("out", "user://"), map_name, _args.get("day", "13"), _args.get("time", "Afternoon")]
	get_viewport().get_texture().get_image().save_png(file)
	print("SAVED %s bounds %s" % [file, bounds])


func _wait_through(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.15).timeout
		if _args.has("advance"):
			for down in [true, false]:
				var press := InputEventKey.new()
				press.keycode = KEY_SPACE
				press.physical_keycode = KEY_SPACE
				press.pressed = down
				Input.parse_input_event(press)
				await get_tree().process_frame


func _press_keys(steps: PackedStringArray) -> void:
	var shots := 0
	for step in steps:
		if step == "shot":
			shots += 1
			var file := "%s/keys%s_%d.png" % [_args.get("out", "user://"), _args.get("tag", ""), shots]
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(file)
			print("SAVED ", file)
			continue
		if step.begins_with("wait"):
			await get_tree().create_timer(float(step.trim_prefix("wait"))).timeout
			continue
		for down in [true, false]:
			var press: InputEvent
			if step.begins_with("click:"):
				press = InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.position = Vector2(float(step.get_slice(":", 1)), float(step.get_slice(":", 2)))
				press.global_position = press.position
			else:
				press = InputEventKey.new()
				press.keycode = OS.find_keycode_from_string(step)
				press.physical_keycode = press.keycode
			press.pressed = down
			Input.parse_input_event(press)
			await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout


func _map_bounds(scene: Node) -> Rect2:
	var out := Rect2()
	for layer in scene.find_children("*", "TileMapLayer", true, false):
		var used: Rect2i = layer.get_used_rect()
		if used.size == Vector2i.ZERO:
			continue
		var tile: Vector2 = Vector2(layer.tile_set.tile_size)
		var a: Vector2 = layer.global_transform * (Vector2(used.position) * tile)
		var b: Vector2 = layer.global_transform * (Vector2(used.end) * tile)
		var r := Rect2(a, b - a).abs()
		out = r if out.size == Vector2.ZERO else out.merge(r)
	return out if out.size != Vector2.ZERO else Rect2(0, 0, 1920, 1080)

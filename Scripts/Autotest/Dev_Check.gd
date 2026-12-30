extends Node

## Developer checks that need the autoloads. Run the scene Scenes/Autotest/Dev_Check.tscn with, after "--":
##   --scripts                      compiles every script in the project and lists the ones that fail (headless is fine)
##   --map=NAME[,NAME]              loads each map and saves a picture of the whole of it (needs a window)
##     --day=13 --time=Afternoon    the slot to load it in
##     --flags=a,b                  progress flags to raise first
##     --beaten=NAME|NAME           opponents already beaten;  --met=NAME|NAME  people already met
##     --from=MAP                   walked in from that map (a door)
##     --sprite=NAME                the player's sprite
##     --set=key:value,key:value    progress values (whole numbers or words)
##     --advance                    presses Confirm all through --wait, and prints whether the player is free after it
##     --keys=m,right,space,shot    presses each key in turn (KEY_ names); wait1.5 pauses, shot saves the screen, click:x:y clicks, hold:down:1.5 holds (hold:shift alone never lets go), tp:x:y moves the player, go:Town_Hall_Receptionist stands them beside somebody, door:Cafe walks them into the door to that map, talk:4 presses Confirm 4 times, adv:20 presses it all through 20 seconds, until:EXPRESSION presses it until that is true (90 seconds at most; when:EXPRESSION only waits), do:EXPRESSION runs and prints it (~ for a comma), menu:Options_Scene opens a menu scene, cost:3 prints what a frame costs over 3 seconds, play lets the autotest bot play the match on screen to its end, pad:a presses a controller button (PAD_BUTTONS), cursor walks the menu cursor over the screen that is up and lists what the arrow keys never get to
##     --print=a,b                  progress values to print at the end
##     --wait=SECONDS               time before the picture (a cutscene playing)
##     --items=a,b                  key items owned
##     --unlock=base2,base3         sets whose packs are on sale;  --cash=N  extra money
##     --at=x,y --zoom=2            a close-up around a point instead of the whole map
##     --strip=8 [--every=0.15]     with --at=x,y or --at=NAME:x,y;NAME:x,y (more places): that many pictures in a row of each, in one sheet
##       --cut=480x300              how much of the screen round the point each picture shows
##     --survey                     no close-up: the bare map a pixel for a pixel (no people, light or movement) as MAP_raw.png and
##                                  every tile on it as MAP_cells.json, for Scripts/Utilities/Living_Maps/living_maps.py
##       --region=x,y,w,h           only this part of the map
##     --walk [--step=4]            no picture: finds everywhere the player can walk to from the doors, saves it as MAP_walk.png
##                                  (white = reachable, red = off the map) and lists ways off the map, and people, signs and doors nobody can get to
##       --crowd                      people are in the way, as in the game
##     --people                     no picture of the map: a close-up of everybody on it in one sheet, MAP_people.png, and lists who is
##                                  covered by something (COVERED, with how much of them) and who has their feet in something solid (STANDS IN)
##   --play=new|rules|played|expert  starts the real game with that answer at the taxi ride (--play=continue: carries on from the last save) and presses --keys in it
##     --speed=3                    everything runs that much faster;  --strict  stops at the first until: / when: that never comes true
##     --overlaps                   prints everybody who stands on top of somebody else during a cutscene
##       --trace=NAME,NAME            and where these people are, ten times a second
##     --monkey=SECONDS [--seed=1]  a restless player for that much game time: random keys, clicks, doors, people, matches won and
##                                  lost. Prints STUCK when nothing new happens any more. Headless with --fixed-fps 60 it is quick
##       --table=SECONDS             how long each match lasts (25), watching for cards that are in two places or in none; for that,
##                                  headless with --max-fps 60: the match's own waits run on real time
##   --cutscene=ID[,ID]              launches debug-menu cutscenes (DebugCutscenes ids) one after another
##     --film=SECONDS [--every=2]   saves one sheet of small pictures, one every so often (with --advance, Confirm all through)
##     --short                      the film stops once three pictures in a row had no cutscene running
##     --out=DIR                    where the pictures go
## Maps need APPDATA pointing inside the temp folder (it starts a new game in slot 1), and refuse to run otherwise.

const SETTLE_FRAMES := 90
const PAD_BUTTONS := {
	"a": JOY_BUTTON_A, "b": JOY_BUTTON_B, "x": JOY_BUTTON_X, "y": JOY_BUTTON_Y, "up": JOY_BUTTON_DPAD_UP,
	"down": JOY_BUTTON_DPAD_DOWN, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "start": JOY_BUTTON_START,
	"back": JOY_BUTTON_BACK, "lb": JOY_BUTTON_LEFT_SHOULDER, "rb": JOY_BUTTON_RIGHT_SHOULDER, "l3": JOY_BUTTON_LEFT_STICK,
	"r3": JOY_BUTTON_RIGHT_STICK,
}
const PORTRAIT := 64.0       # map pixels round a person in the --people sheet
const PORTRAIT_SHOWN := 192
const PORTRAIT_COLUMNS := 8
const COVERED_ENOUGH := 0.06
const LIGHT_AND_SHADE := 0.6  # sunbeams and cloud shadows change a colour by less than this
const PERSON_BOX := Rect2(-16.0, -20.0, 32.0, 40.0)
const FEET_BOX := Rect2(-6.0, 11.0, 12.0, 4.0)
const MATCH_SCENE := "MAIN GAME CONTROL NODE"
const TALK_DISTANCE := 34.0   # the player's talking circle plus half a person
const GROUND_CELL := 8.0
const BARE_ENOUGH := 1500     # this many steps on nothing and the flood has made its point
const FILM_CELL := Vector2i(480, 270)
const FILM_COLUMNS := 4
const SHORT_IDLE := 3
const EFFECTS := ["Crystal_Glow.gd", "Living_Map.gd", "Water_Jets.gd", "Forest_Magic.gd", "Station_Train.gd"]
const MONKEY_STUCK := 150.0   # game seconds without anything new on the screen
const CARD_ASTRAY := 6.0      # seconds a card may be on its way from one place to the next
const MONKEY_MEMORY := 8
const MONKEY_KEYS := [
	KEY_ENTER, KEY_ESCAPE, KEY_ESCAPE, KEY_BACKSPACE, KEY_M, KEY_TAB, KEY_Q, KEY_E, KEY_F, KEY_C, KEY_X, KEY_V, KEY_SHIFT, KEY_CTRL,
	KEY_CAPSLOCK, KEY_PAGEUP, KEY_PAGEDOWN, KEY_1, KEY_2, KEY_9, KEY_0, KEY_H, KEY_N, KEY_DELETE,
]
const CURSOR_STOPS := 160     # a whole card library would take for ever
const OVERLAP := Vector2(12.0, 12.0)
const OVERLAP_TIME := 0.35
const OVERLAP_EVERY := 0.1

var _args: Dictionary = {}
var _shots := 0
var _overlap_clock := 0.0
var _overlapping := {}   # "a + b" -> seconds so far
var _now := 0.0          # game time
var _did: Array[String] = []   # the monkey's moves round the time the player was last free, and its latest ones
var _lately := []
var _table := {}               # the match's cards -> when each was last in one place only
var _match_tester: Node = null


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if DisplayServer.get_name() == "headless":
		get_window().size = Vector2i(1920, 1080)
		get_tree().process_frame.connect(func() -> void: RenderingServer.frame_post_draw.emit())   # menus and matches wait for it
	if _args.has("scripts"):
		_check_scripts()
		get_tree().quit()
		return
	# The new game below wipes save slot 1: never do that to the real saves.
	if not OS.get_user_data_dir().to_lower().contains("temp/"):
		print("ERROR: point APPDATA at a folder inside the temp folder first")
		get_tree().quit(1)
		return
	Engine.time_scale = float(_args.get("speed", "1"))
	if _args.has("play"):
		await _play_on(String(_args["play"]))
		get_tree().quit()
		return
	GameState.start_new_game(1)
	GameState.apply_new_game_answers(GameState.FAMILIARITY_PLAYED, false)
	GameState.progress[GameState.INTRO_DONE_FLAG] = true
	GameState.progress.erase(GameState.ARRIVAL_NIGHT_KEY)
	GameState.update_current_data({"name": "Tester", "sprite": _args.get("sprite", "1Ellie_Dress")})
	get_tree().current_scene = null   # so changing map does not free this node
	await get_tree().process_frame
	await get_tree().process_frame
	for map_name in String(_args.get("map", "")).split(",", false):
		await _shoot(map_name)
	for id in String(_args.get("cutscene", "")).split(",", false):
		DebugCutscenes.launch(id)
		if _args.has("keys"):
			await _press_keys(String(_args["keys"]).split(",", false))
		await _film(id)
	get_tree().quit()


func _process(delta: float) -> void:
	_now += delta
	if not _args.has("overlaps"):
		return
	_overlap_clock += delta
	if _overlap_clock < OVERLAP_EVERY:
		return
	var passed := _overlap_clock
	_overlap_clock = 0.0
	var scene := get_tree().current_scene
	var now := {}
	if scene != null and MapManager.cutscene_active:
		var people: Array = scene.find_children("*", "WorldObjectBase", true, false)
		if scene.has_node("Player"):
			people.append(scene.get_node("Player"))
		people = people.filter(func(who: Node2D) -> bool: return who.is_visible_in_tree() and who.modulate.a > 0.5)
		var traced := String(_args.get("trace", "")).split(",", false)
		for who: Node2D in people:
			if _who(who) in traced:
				print("TRACE %.1f %s %s" % [_now, _who(who), who.global_position.round()])
		for i in people.size():
			for j in range(i + 1, people.size()):
				var gap: Vector2 = (people[i].global_position - people[j].global_position).abs()
				if gap.x < OVERLAP.x and gap.y < OVERLAP.y:
					var pair := "%s + %s" % [_who(people[i]), _who(people[j])]
					now[pair] = float(_overlapping.get(pair, 0.0)) + passed
					if now[pair] >= OVERLAP_TIME and float(_overlapping.get(pair, 0.0)) < OVERLAP_TIME:
						print("OVERLAP ", scene.name, ": ", pair, " at ", people[i].global_position.round())
	_overlapping = now


func _who(node: Node) -> String:
	for key in ["npc_name", "opponent_name"]:
		if str(node.get(key)) not in ["", "<null>"]:
			return str(node.get(key))
	return String(node.name)


## The real game from the taxi ride, or carried on from the last save, with --keys pressed in it.
func _play_on(from: String) -> void:
	get_tree().current_scene = null
	await get_tree().process_frame
	if from == "continue":
		GameState.load_slot(1)
		GameState.save_menu_return_state(GameState.get_saved_scene_path(), GameState.get_saved_player_position(), GameState.get_player_direction())
		SceneCache.change_scene(GameState.get_saved_scene_path())
	else:
		GameState.start_new_game(1)
		GameState.update_current_data({"name": "Tester", "sprite": "1Ellie_Dress", "date_of_birth": "01/01/2000"})
		GameState.apply_new_game_answers(from, false)
		GameState.progress["taxi_intro_pending"] = true
		GameState.mark_first_launch_complete()
		SceneCache.change_scene("res://Scenes/Map_Scenes/Celeste_Harbour.tscn")
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await _press_keys(String(_args.get("keys", "")).split(",", false))
	if _args.has("monkey"):
		await _monkey(float(_args["monkey"]))


func _monkey(seconds: float) -> void:
	DebugMode._resolved = 0   # the developer tools write project files
	_match_tester = load("res://Scripts/Autotest/Autotest_Runner.gd").new()
	var dice := RandomNumberGenerator.new()
	dice.seed = int(_args.get("seed", "1"))
	seed(dice.seed)
	var seen := {}
	var been := {}
	var last_new := _now
	var match_since := INF
	var matches := 0
	var until := _now + seconds
	var table_time := float(_args.get("table", "25"))
	while _now < until:
		await _monkey_move(dice)
		var scene := get_tree().current_scene
		if scene == null:
			continue
		if not been.has(scene.name):
			been[scene.name] = true
			print("SAVED MONKEY at ", roundi(_now), " s: ", scene.name, ", day ", GameState.get_date(), " ", GameState.get_time())
		if scene.name != MATCH_SCENE:
			match_since = INF
		elif match_since == INF:
			match_since = _now
			_table = {}
		elif _now - match_since > table_time:
			match_since = _now
			matches += 1
			DebugMode.enter()
			await _tap(KEY_9 if dice.randf() < 0.6 else KEY_0)
			DebugMode._resolved = 0
			seen.clear()
			last_new = _now
		else:
			_watch_table(scene)
		var state := _screen_state(scene)
		if _monkey_free() or not seen.has(state):
			if _monkey_free():
				seen.clear()
			seen[state] = true
			last_new = _now
		elif _now - last_new > MONKEY_STUCK:
			var player := scene.get_node_or_null("Player")
			print("ERROR: STUCK in ", state, ", cutscene: ", MapManager.cutscene_active, ", paused: ", get_tree().paused,
				", can move: ", player.get("can_move") if player != null else null, ", on top: ",
				get_tree().root.find_children("*", "CanvasLayer", true, false).filter(func(l: CanvasLayer) -> bool:
					return l.visible and l.get_child_count() > 0).map(func(l: CanvasLayer) -> String: return str(l.get_path()).right(50)))
			print("  after: ", ", ".join(_did), " ... ", ", ".join(_lately))
			if scene.name == MATCH_SCENE:
				print("  match: ", _match_tester._state_flags(scene), ", hint '", scene.hint_label.text, "', End turn ",
					"shown" if scene._end_turn_btn.is_visible_in_tree() else "hidden", " and ", "off" if scene._end_turn_btn.disabled else "on",
					", board free: ", scene.hand_drag.board_free(), ", turn starting: ", scene.player_turn_start_running, ", blockers: ",
					scene.animation_blocker.visible, " ", scene.opponent_blocker.visible, ", zoomed: ", scene.is_zoomed)
				_print_log(scene)
			return
	print("SAVED MONKEY done: ", been.size(), " places, ", matches, " matches, $", GameState.get_cash(), ", day ", GameState.get_date())


## Every card of the match has to be in exactly one place.
func _watch_table(table: Node) -> void:
	if table.get("turn_number") == null or table.turn_number <= 0 or table.game_is_over:
		return
	var places := {}
	for side: bool in [false, true]:
		for pair: Array in _match_tester._zones(table, side):
			if pair[0] is Object:
				places[pair[0]] = places.get(pair[0], []) + [("CPU " if side else "player's ") + pair[1]]
	for card: Object in places:
		if not _table.has(card):
			_table[card] = _now
	for card: Object in _table:
		if places.get(card, []).size() == 1:
			_table[card] = _now
		elif _now - _table[card] > CARD_ASTRAY:
			_table[card] = INF
			print("ERROR: CARD ", card.metadata.get("name"), " is in ", places.get(card, []), ", after: ", ", ".join(_lately))
			_print_log(table)


func _print_log(table: Node) -> void:
	for line: Dictionary in table._match_log.slice(-16):
		print("    ", line["turn"], " ", "CPU " if line["opp"] else "", line["text"])


func _exit_tree() -> void:
	if _match_tester != null:
		_match_tester.free()
	if not _lately.is_empty():
		print("SAVED MONKEY left at ", roundi(_now), " s, after: ", ", ".join(_lately.slice(-MONKEY_MEMORY)))


func _monkey_free() -> bool:
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player") if scene != null else null
	return player != null and player.get("can_move") == true and not MapManager.cutscene_active and not MapManager.message_panel.visible


## What a stuck screen would keep showing.
func _screen_state(scene: Node) -> String:
	var said := MapManager.message_label.text if MapManager.message_panel != null and is_instance_valid(MapManager.message_panel) \
		and MapManager.message_panel.visible else ""
	var focus := get_viewport().gui_get_focus_owner()
	if scene.name == MATCH_SCENE:   # going round in circles is fine at the table
		said = "%s, %s, %d" % [scene.header_label.text, scene.hint_label.text, scene._match_log.size()]
	return "%s | %s | %s" % [scene.name, said.left(80), scene.get_path_to(focus) if focus != null else "no focus"]


func _monkey_move(dice: RandomNumberGenerator) -> void:
	var roll := dice.randf()
	if _monkey_free():
		var scene := get_tree().current_scene
		if roll < 0.05:
			var doors := scene.find_children("*", "CollisionShape2D", true, false).filter(func(a: Node) -> bool: return a.has_meta("target_scene"))
			if not doors.is_empty():
				var door: CollisionShape2D = doors[dice.randi() % doors.size()]
				_note("door to " + str(door.get_meta("target_scene")).get_file())
				(scene.get_node("Player") as Node2D).global_position = door.global_position
			await get_tree().create_timer(1.0).timeout
			return
		if roll < (0.7 if _args.has("table") else 0.18):
			# Never MR.DEBUG: the developer tools write project files.
			var people := get_tree().get_nodes_in_group("opponents")
			if people.is_empty() or not _args.has("table"):
				people += get_tree().get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return _who(n) != "MR.DEBUG")
			if not people.is_empty():
				var who := _who(people[dice.randi() % people.size()])
				_note("talks to " + who)
				await _stand_beside(who)
				await _tap(KEY_SPACE)
			return
		for n in get_tree().get_nodes_in_group("npcs"):
			if _who(n) == "MR.DEBUG":
				n.queue_free()
		if roll < 0.6:
			var way: Key = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN][dice.randi() % 4]
			_note("walks " + OS.get_keycode_string(way))
			_hold(way, true)
			await get_tree().create_timer(dice.randf_range(0.2, 1.5)).timeout
			_hold(way, false)
			return
	await get_tree().create_timer(dice.randf_range(0.03, 0.4)).timeout
	if get_tree().current_scene == null:
		return
	for menu in get_tree().root.find_children("*", "Control", true, false):
		if menu.get("quit_dialog") != null:
			menu.call("_on_quit_cancelled")
	if get_tree().current_scene.name == MATCH_SCENE and dice.randf() < 0.35:
		await _monkey_drag(dice)
	elif roll < 0.45:
		_note("Space")
		await _tap(KEY_SPACE)
	elif roll < 0.55:
		_note("arrow")
		await _tap([KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN][dice.randi() % 4])
	elif roll < 0.85:
		var size := get_viewport().get_visible_rect().size
		var at := Vector2(dice.randf(), dice.randf()) * size
		var buttons := get_tree().root.find_children("*", "BaseButton", true, false).filter(func(b: BaseButton) -> bool:
			return b.is_visible_in_tree() and not b.disabled and not "Quit" in str(b.get("text")))
		if not buttons.is_empty() and dice.randf() < 0.7:
			var button: BaseButton = buttons[dice.randi() % buttons.size()]
			at = button.get_global_rect().get_center()
			_note("button '%s' %s" % [str(button.get("text")), button.name])
		else:
			_note("click %s" % at.round())
		var finger := MOUSE_BUTTON_LEFT if dice.randf() < 0.9 else MOUSE_BUTTON_RIGHT
		for down in [true, false]:
			_mouse(at, finger, down)
			await get_tree().process_frame
	else:
		var key: Key = MONKEY_KEYS[dice.randi() % MONKEY_KEYS.size()]
		_note(OS.get_keycode_string(key))
		await _tap(key)


## A hand card carried to somewhere on the board.
func _monkey_drag(dice: RandomNumberGenerator) -> void:
	var hand: Array[Node] = get_tree().current_scene.player_hand_container.get_children().filter(func(n: Node) -> bool:
		return n is Control and n.is_visible_in_tree())
	if hand.is_empty():
		return
	var card: Control = hand[dice.randi() % hand.size()]
	var from := card.get_global_rect().get_center()
	var to := Vector2(dice.randf_range(0.2, 0.8), dice.randf_range(0.2, 0.75)) * get_viewport().get_visible_rect().size
	_note("drags a card")
	_mouse(from, MOUSE_BUTTON_LEFT, true)
	for step in 6:
		await get_tree().process_frame
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = from.lerp(to, step / 5.0)
		move.global_position = move.position
		move.relative = (to - from) / 5.0
		Input.parse_input_event(move)
	await get_tree().process_frame
	_mouse(to, MOUSE_BUTTON_LEFT, false)
	await get_tree().process_frame


func _mouse(at: Vector2, finger: MouseButton, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = finger
	click.position = at
	click.global_position = at
	click.pressed = down
	Input.parse_input_event(click)


## Keeps the last moves before the player was busy and the first ones after.
func _note(what: String) -> void:
	_lately = _lately.slice(1 - MONKEY_MEMORY * 5) + [what]
	if _monkey_free():
		_did = _did.slice(-MONKEY_MEMORY)
		_did.append(what)
	elif _did.size() < MONKEY_MEMORY * 5:
		_did.append("(busy) " + what)


func _hold(key: Key, down: bool) -> void:
	var press := InputEventKey.new()
	press.keycode = key
	press.physical_keycode = key
	press.pressed = down
	Input.parse_input_event(press)


## A contact sheet of the next --film seconds.
func _film(id: String) -> void:
	var every := float(_args.get("every", "2"))
	var shots: Array[Image] = []
	var idle := 0
	for i in int(float(_args.get("film", "30")) / every):
		idle = 0 if MapManager.cutscene_active else idle + 1
		if _args.has("short") and idle > SHORT_IDLE:
			break
		await _wait_through(every)
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(FILM_CELL.x, FILM_CELL.y, Image.INTERPOLATE_BILINEAR)
		shots.append(shot)
	var rows := ceili(float(shots.size()) / FILM_COLUMNS)
	var sheet := Image.create_empty(FILM_CELL.x * FILM_COLUMNS, FILM_CELL.y * rows, false, Image.FORMAT_RGB8)
	for i in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, FILM_CELL), Vector2i(i % FILM_COLUMNS, i / FILM_COLUMNS) * FILM_CELL)
	var file := "%s/film_%s.png" % [_args.get("out", "user://"), id]
	sheet.save_png(file)
	print("SAVED ", file)
	for key in String(_args.get("print", "")).split(",", false):
		print("SAVED VALUE ", key, " = ", GameState.progress.get(key))
	var scene := get_tree().current_scene
	print("SAVED STATE ", id, " cutscene running: ", MapManager.cutscene_active, ", scene: ", scene.name if scene != null else "none")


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
		GameState.progress.get_or_add(GameState.OPPONENT_RECORD_KEY, {})[who] = {"w": 1}
	for who in String(_args.get("met", "")).split("|", false):
		GameState.mark_npc_met(who)
	for item in String(_args.get("items", "")).split(",", false):
		GameState.add_item_to_collection(item)
	if _args.has("unlock"):
		GameState.progress["packs_unlocked"] = Array(String(_args["unlock"]).split(",", false))
	if _args.has("cash"):
		GameState.add_cash(int(_args["cash"]))
	for pair in String(_args.get("set", "")).split(",", false):
		var value := pair.get_slice(":", 1)
		GameState.progress[pair.get_slice(":", 0)] = int(value) if value.is_valid_int() else value
	GameState.entering_from = String(_args.get("from", ""))
	get_tree().change_scene_to_file("res://Scenes/Map_Scenes/%s.tscn" % map_name)
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	await _wait_through(float(_args.get("wait", "0")))
	if _args.has("walk"):
		await _walk(map_name)
		return
	if _args.has("people"):
		await _look_at_people(map_name)
		return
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
	if _args.has("survey"):
		cam.zoom = Vector2.ONE
		cam.make_current()
		await _survey(map_name, cam, bounds)
		return
	if _args.has("strip"):
		await _strips(map_name, cam)
		return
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


func _survey(map_name: String, cam: Camera2D, bounds: Rect2) -> void:
	var scene := get_tree().current_scene
	for who in get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("opponents") + get_tree().get_nodes_in_group("pokemon"):
		(who as CanvasItem).hide()
	(scene.get_node("Player") as CanvasItem).hide()
	if _args.has("region"):
		var r := String(_args["region"]).split_floats(",")
		bounds = Rect2(r[0], r[1], r[2], r[3])
	var layers := []
	for node in scene.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if node is CanvasLayer or node is Light2D or script != null and script.resource_path.get_file() in EFFECTS:
			node.hide()
		if not node is CanvasItem:
			continue
		var item := node as CanvasItem
		if item.material is ShaderMaterial and (item.material as ShaderMaterial).get_shader_parameter("boat") == true:
			item.hide()
		item.material = null
		var layer := node as TileMapLayer
		if layer == null or layer.tile_set == null or not layer.is_visible_in_tree():
			continue
		var cells := []
		for cell in layer.get_used_cells():
			var atlas := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
			if atlas == null:
				continue
			var tile := layer.get_cell_atlas_coords(cell)
			cells.append([cell.x, cell.y, tile.x, tile.y, layer.get_cell_alternative_tile(cell), atlas.texture.resource_path.get_file()])
		var z := 0
		var up: Node = layer
		while up is CanvasItem:
			z += (up as CanvasItem).z_index
			up = up.get_parent() if (up as CanvasItem).z_as_relative else null
		layers.append({"name": String(scene.get_path_to(layer)), "z": z, "at": [layer.global_position.x, layer.global_position.y],
				"scale": layer.global_scale.x, "cells": cells})
	var file := FileAccess.open("%s/%s_cells.json" % [_args.get("out", "user://"), map_name], FileAccess.WRITE)
	file.store_string(JSON.stringify({"bounds": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y], "layers": layers}))
	file.close()
	var view := Vector2i(get_viewport().get_visible_rect().size)
	var picture := Image.create_empty(int(bounds.size.x), int(bounds.size.y), false, Image.FORMAT_RGB8)
	for y in range(0, int(bounds.size.y), view.y):
		for x in range(0, int(bounds.size.x), view.x):
			cam.global_position = bounds.position + Vector2(x, y) + Vector2(view) * 0.5
			for i in 3:
				await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			picture.blit_rect(shot, Rect2i(Vector2i.ZERO, view), Vector2i(x, y))
	picture.save_png("%s/%s_raw.png" % [_args.get("out", "user://"), map_name])
	print("SAVED SURVEY ", map_name)


## What moves: a row of pictures of each place in --at, one every --every seconds.
func _strips(map_name: String, cam: Camera2D) -> void:
	var every := float(_args.get("every", "0.15"))
	var count := int(_args["strip"])
	var cut := String(_args.get("cut", "480x300"))
	var size := Vector2i(int(cut.get_slice("x", 0)), int(cut.get_slice("x", 1)))
	(get_tree().current_scene.get_node("Player") as CanvasItem).hide()
	cam.zoom = Vector2.ONE * float(_args.get("zoom", "2.5"))
	cam.make_current()
	for place in String(_args["at"]).split(";", false):
		var place_name := place.get_slice(":", 0) if ":" in place else place.replace(",", "_")
		var at := place.get_slice(":", place.get_slice_count(":") - 1).split(",")
		cam.global_position = Vector2(float(at[0]), float(at[1]))
		for i in 20:
			await get_tree().process_frame
		var sheet := Image.create_empty(size.x * mini(count, FILM_COLUMNS), size.y * ceili(count / float(FILM_COLUMNS)), false, Image.FORMAT_RGB8)
		for i in count:
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i((shot.get_size() - size) / 2, size), Vector2i(i % FILM_COLUMNS, i / FILM_COLUMNS) * size)
			await get_tree().create_timer(every).timeout
		var file := "%s/%s_%s_%s.png" % [_args.get("out", "user://"), map_name, place_name, _args.get("time", "Afternoon")]
		sheet.save_png(file)
		print("SAVED ", file)


func _look_at_people(map_name: String) -> void:
	var scene := get_tree().current_scene
	var people: Array = (get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("opponents")).filter(
			func(body: Node2D) -> bool: return body.is_visible_in_tree())
	people.sort_custom(func(a: Node2D, b: Node2D) -> bool: return a.global_position.y < b.global_position.y)
	(scene.get_node("Player") as CanvasItem).hide()
	var view := get_viewport().get_visible_rect().size
	var cam := Camera2D.new()
	cam.zoom = Vector2.ONE * floorf(view.y / PORTRAIT)
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	scene.add_child(cam)
	cam.make_current()
	var sheet := Image.create_empty(PORTRAIT_COLUMNS * PORTRAIT_SHOWN, ceili(people.size() / float(PORTRAIT_COLUMNS)) * PORTRAIT_SHOWN,
			false, Image.FORMAT_RGBA8)
	get_tree().paused = true
	for i in people.size():
		var body: Node2D = people[i]
		var who: String = body.npc_name if "npc_name" in body else body.opponent_name
		var usual := body.z_index
		cam.global_position = body.global_position
		var plain: Image = await _snap()
		body.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		var in_front: Image = await _snap()
		body.hide()
		var gone: Image = await _snap()
		body.show()
		body.z_index = usual
		var own := 0
		var covered := 0
		for x in range(int(PERSON_BOX.position.x), int(PERSON_BOX.end.x)):
			for y in range(int(PERSON_BOX.position.y), int(PERSON_BOX.end.y)):
				var at := Vector2i(((Vector2(x, y) + Vector2(0.5, 0.5)) * cam.zoom.x + Vector2(plain.get_size()) * 0.5).floor())
				var there := in_front.get_pixelv(at)
				if not _is_other(there, gone.get_pixelv(at)):
					continue
				own += 1
				covered += int(_is_other(there, plain.get_pixelv(at), LIGHT_AND_SHADE))
		var share := covered / maxf(1.0, own)
		if share > COVERED_ENOUGH:
			print("SAVED COVERED %s %s at %s, %d%%" % [map_name, who, body.global_position, roundi(share * 100.0)])
		var ask := PhysicsShapeQueryParameters2D.new()
		ask.shape = RectangleShape2D.new()
		ask.shape.size = FEET_BOX.size
		ask.transform = Transform2D(0.0, body.global_position + FEET_BOX.get_center())
		ask.collision_mask = 1
		if get_viewport().world_2d.direct_space_state.intersect_shape(ask).any(
				func(hit: Dictionary) -> bool: return hit["collider"] is StaticBody2D or hit["collider"] is TileMapLayer):
			print("SAVED STANDS IN %s %s at %s" % [map_name, who, body.global_position])
		var side := mini(plain.get_width(), plain.get_height())
		var piece := plain.get_region(Rect2i((plain.get_size() - Vector2i(side, side)) / 2, Vector2i(side, side)))
		piece.convert(Image.FORMAT_RGBA8)
		piece.resize(PORTRAIT_SHOWN, PORTRAIT_SHOWN, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(piece, Rect2i(0, 0, PORTRAIT_SHOWN, PORTRAIT_SHOWN),
				Vector2i(i % PORTRAIT_COLUMNS, i / PORTRAIT_COLUMNS) * PORTRAIT_SHOWN)
		print("SAVED PERSON %s %d %s at %s" % [map_name, i + 1, who, body.global_position])
	get_tree().paused = false
	if not people.is_empty():
		sheet.save_png("%s/%s_people.png" % [_args.get("out", "user://"), map_name])


func _snap() -> Image:
	for i in 2:
		await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _is_other(a: Color, b: Color, by: float = 0.08) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > by


func _wait_through(seconds: float, press_confirm: bool = _args.has("advance")) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().create_timer(0.15).timeout
		if press_confirm:
			for down in [true, false]:
				var press := InputEventKey.new()
				press.keycode = KEY_SPACE
				press.physical_keycode = KEY_SPACE
				press.pressed = down
				Input.parse_input_event(press)
				await get_tree().process_frame


func _press_keys(steps: Array) -> void:
	for step in steps:
		if step == "shot":
			_shots += 1
			var file := "%s/keys%s_%d.png" % [_args.get("out", "user://"), _args.get("tag", ""), _shots]
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(file)
			print("SAVED ", file)
			continue
		if step.begins_with("wait"):
			await get_tree().create_timer(float(step.trim_prefix("wait"))).timeout
			continue
		if step.begins_with("do:"):
			_run_line(step.trim_prefix("do:").replace("~", ","))
			continue
		if step.begins_with("cost:"):
			await _cost(float(step.trim_prefix("cost:")))
			continue
		if step == "play":
			await _play_match()
			continue
		if step.begins_with("menu:"):
			SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/%s.tscn" % step.trim_prefix("menu:"))
			continue
		if step == "cursor":
			await _check_cursor()
			continue
		if step.begins_with("talk:"):
			for i in int(step.trim_prefix("talk:")):
				await _press_keys(["space"])
			continue
		if step.begins_with("adv:"):
			await _wait_through(float(step.trim_prefix("adv:")), true)
			continue
		if step.begins_with("until:") or step.begins_with("when:"):
			var goal := String(step).substr(step.find(":") + 1).replace("~", ",")
			var give_up := Time.get_ticks_msec() + 90000
			while not _value_of(goal) and Time.get_ticks_msec() < give_up:
				if step.begins_with("until:"):
					await _tap(KEY_SPACE)
				await get_tree().create_timer(0.3).timeout
			print("SAVED REACHED " if Time.get_ticks_msec() < give_up else "ERROR: never reached ", goal)
			if _args.has("strict") and Time.get_ticks_msec() >= give_up:
				await _press_keys(["shot"])
				get_tree().quit(1)
				return
			continue
		if step.begins_with("tp:"):
			var walker := get_tree().current_scene.get_node("Player") as Node2D
			walker.global_position = Vector2(float(step.get_slice(":", 1)), float(step.get_slice(":", 2)))
			continue
		if step.begins_with("go:"):
			await _stand_beside(step.trim_prefix("go:").replace("_", " "))
			continue
		if step.begins_with("door:"):
			await _use_door(step.trim_prefix("door:"))
			continue
		if step.begins_with("hold:"):
			var key := OS.find_keycode_from_string(step.get_slice(":", 1))
			for down in ([true, false] if step.get_slice_count(":") > 2 else [true]):
				var hold := InputEventKey.new()
				hold.keycode = key
				hold.physical_keycode = key
				hold.pressed = down
				Input.parse_input_event(hold)
				if down and step.get_slice_count(":") > 2:
					await get_tree().create_timer(float(step.get_slice(":", 2))).timeout
			continue
		for down in [true, false]:
			var press: InputEvent
			if step.begins_with("click:"):
				press = InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.position = Vector2(float(step.get_slice(":", 1)), float(step.get_slice(":", 2)))
				press.global_position = press.position
			elif step.begins_with("pad:"):
				press = InputEventJoypadButton.new()
				press.button_index = PAD_BUTTONS[step.trim_prefix("pad:")]
				press.pressure = 1.0 if down else 0.0
			else:
				press = InputEventKey.new()
				press.keycode = OS.find_keycode_from_string(step)
				press.physical_keycode = press.keycode
			press.pressed = down
			Input.parse_input_event(press)
			await get_tree().process_frame
		await get_tree().create_timer(0.4).timeout


## Walks the menu cursor over everything on the screen that is up.
func _check_cursor() -> void:
	var root: Node = InputDevice.call("_trap_root")
	if root == null:
		root = InputDevice.call("_search_root")
	if root == null:
		print("ERROR: no menu is up")
		return
	await _tap(KEY_DOWN)
	var first := get_viewport().gui_get_focus_owner()
	if first == null:
		print("SAVED CURSOR nothing takes it on ", root.name)
		return
	var seen: Array = [first]
	var i := 0
	while i < seen.size() and i < CURSOR_STOPS:
		var from: Control = seen[i]
		i += 1
		for key in [KEY_RIGHT, KEY_DOWN, KEY_LEFT, KEY_UP]:
			if not is_instance_valid(from) or not from.is_visible_in_tree():
				break
			from.grab_focus()
			await get_tree().process_frame
			await _tap(key)
			var to := get_viewport().gui_get_focus_owner()
			if to != null and to not in seen:
				seen.append(to)
	var all: Array = []
	InputDevice.call("_collect_buttons", root, all)
	print("SAVED CURSOR %s: %d of %d reached" % [root.name, seen.size(), all.size()])
	for c in all:
		if c not in seen and i >= seen.size():
			print("SAVED CURSOR NEVER GETS TO ", _describe(root, c))
	for c in root.find_children("*", "Control", true, false):
		var box := c as Control
		if not box.is_visible_in_tree() or box in all or box is LineEdit or box is Range or box.mouse_filter != Control.MOUSE_FILTER_STOP:
			continue
		if (box is BaseButton and not (box as BaseButton).disabled) or not box.get_signal_connection_list("gui_input").is_empty():
			print("SAVED CURSOR MOUSE ONLY ", _describe(root, box))


func _describe(root: Node, c: Control) -> String:
	return "%s %s '%s'" % [root.get_path_to(c), Rect2i(c.get_global_rect()), str(c.get("text")) if c.get("text") != null else ""]


func _tap(key: Key) -> void:
	for down in [true, false]:
		_hold(key, down)
		await get_tree().process_frame
	await get_tree().process_frame


## Puts the player in the nearest free spot to somebody on this map, facing them.
func _stand_beside(who: String) -> void:
	var player := get_tree().current_scene.get_node("Player") as CharacterBody2D
	for group in ["npcs", "opponents"]:
		for person: Node2D in get_tree().get_nodes_in_group(group):
			if not who in [str(person.get("npc_name")), str(person.get("opponent_name"))]:
				continue
			for distance: float in [20.0, 28.0, 36.0, 44.0]:
				for way: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
					var spot := person.global_position + way * distance
					if player.test_move(Transform2D(0.0, spot), Vector2.ZERO):
						continue
					player.global_position = spot
					player.face_toward(person.global_position)
					await get_tree().create_timer(0.3).timeout
					return
	print("ERROR: nobody called ", who, " here")


func _use_door(to_map: String) -> void:
	await _press_keys(["when:not MapManager.cutscene_active and scene.get_node('Player').can_move"])
	var from := get_tree().current_scene
	var door: CollisionShape2D = from.call("_find_arrival_door", to_map)
	if door == null:
		print("ERROR: ", from.name, " has no door to ", to_map)
		return
	(from.get_node("Player") as Node2D).global_position = door.global_position
	var give_up := Time.get_ticks_msec() + 4000
	while get_tree().current_scene == from and Time.get_ticks_msec() < give_up:
		await get_tree().process_frame
	for i in SETTLE_FRAMES:
		await get_tree().process_frame
	print("SAVED DOOR to ", to_map, ", now on ", get_tree().current_scene.name)


## The bot plays the match on the screen, card by card, until somebody has won.
func _play_match() -> void:
	var table := get_tree().current_scene
	var referee: Node = preload("res://Scripts/Autotest/Autotest_Runner.gd").new()
	referee.set("current_main", table)
	referee.set("opt_bot_smart", true)
	var bot: Node = preload("res://Scripts/Autotest/Autotest_Bot.gd").new()
	bot.call("setup", table, referee, 1)
	add_child(bot)
	while get_tree().current_scene == table and not bool(table.get("game_is_over")):
		if int(table.get("turn_number")) == 0:   # the coin toss is the one thing the bot leaves to the player
			await _tap(KEY_SPACE)
		await get_tree().create_timer(1.0).timeout
	print("SAVED MATCH over after turn ", table.get("turn_number"), ", last move: ", bot.get("last_action"))
	bot.queue_free()
	referee.free()


## What a frame of the screen that is up costs: scripts, drawing on the processor and on the graphics card.
func _cost(seconds: float) -> void:
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var script_ms := 0.0
	var draw_ms := 0.0
	var gpu_ms := 0.0
	var worst := 0.0
	var frames := 0
	var last := Time.get_ticks_usec()
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < stop:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		script_ms += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draw_ms += RenderingServer.viewport_get_measured_render_time_cpu(view)
		gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(view)
		frames += 1
	print("SAVED COST %s: %.0f fps, scripts %.2f ms, drawing %.2f ms, graphics card %.2f ms, slowest frame %.0f ms, %d draw calls, %d nodes" % [
		get_tree().current_scene.name, frames / seconds, script_ms / frames, draw_ms / frames, gpu_ms / frames, worst,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])


## One expression that may use GameState, MapManager, the current scene (`scene`) and any class_name.
func _run_line(line: String) -> void:
	print("SAVED VALUE ", line, " = ", _value_of(line))


func _value_of(line: String) -> Variant:
	if get_tree().current_scene == null:   # between two maps
		return null
	var names: PackedStringArray = ["GameState", "MapManager", "GameDataManager", "UITheme", "InputDevice", "SceneCache", "Input", "WorldMap", "SilverStory", "scene"]
	var values: Array = [GameState, MapManager, GameDataManager, UITheme, InputDevice, SceneCache, Input, WorldMap, SilverStory, get_tree().current_scene]
	for info in ProjectSettings.get_global_class_list():
		if String(info["class"]) in line:
			names.append(info["class"])
			values.append(load(info["path"]))
	var expression := Expression.new()
	if expression.parse(line, names) != OK:
		print("ERROR: ", expression.get_error_text(), " in ", line)
		return null
	return expression.execute(values)


## Floods out from every door and arrival point with the player's own body, stopping at doors. People don't block it.
func _walk(map_name: String) -> void:
	var scene := get_tree().current_scene
	var player := scene.get_node("Player") as CharacterBody2D
	var step := float(_args.get("step", "4"))
	var bounds := _map_bounds(scene)
	for body in scene.find_children("*", "CharacterBody2D", true, false):
		if body != player and not _args.has("crowd"):
			player.add_collision_exception_with(body)
	player.set_physics_process(false)
	await get_tree().physics_frame
	var body_shape := player.get_node("CollisionShape2D") as CollisionShape2D
	var body_box := Rect2(body_shape.position - body_shape.shape.get_rect().size * 0.5, body_shape.shape.get_rect().size)
	var starts: Dictionary = {"where the player is": player.global_position}
	var doors: Array[Rect2] = []
	for door in scene.find_children("DoorArea*", "CollisionShape2D", true, false):
		if door.disabled:
			continue
		starts[String(door.name)] = scene._spawn_beside_door(door)[0]
		if door.shape is RectangleShape2D:
			var size: Vector2 = door.shape.size * door.global_scale.abs()
			doors.append(Rect2(door.global_position - size * 0.5, size))
	for marker in scene.find_children("*Arrival*", "Marker2D", true, false):
		starts[String(marker.name)] = (marker as Marker2D).global_position
	var ground := _ground_cells(scene)
	var origin: Vector2 = player.global_position
	var seen: Dictionary = {}
	for start: String in starts:
		var first := Vector2i(((starts[start] - origin) / step).round())
		if seen.has(first):
			continue
		var came_from: Dictionary = {first: first}
		var queue: Array[Vector2i] = [first]
		var head := 0
		var bare := 0
		while head < queue.size() and bare < BARE_ENOUGH:
			var cell: Vector2i = queue[head]
			head += 1
			var at := origin + Vector2(cell) * step
			seen[cell] = ground.has(Vector2i((at / GROUND_CELL).floor()))
			if not seen[cell]:
				bare += 1
				if bare == 1:
					var back := cell
					var trail: Array = []
					while back != came_from[back] and trail.size() < 400:
						back = came_from[back]
						trail.append(back)
					var last := origin + Vector2(trail[mini(3, trail.size() - 1)] if not trail.is_empty() else cell) * step
					print("SAVED OFF THE MAP %s from %s %s, over the edge at %s" % [map_name, start, starts[start], last])
			var body_here := Rect2(at + body_box.position, body_box.size)
			if doors.any(func(door: Rect2) -> bool: return door.intersects(body_here)):
				continue
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := cell + way
				if not came_from.has(next) and not seen.has(next) and not player.test_move(Transform2D(0.0, at), Vector2(way) * step):
					came_from[next] = cell
					queue.append(next)
	var shown := bounds.grow(100.0)
	var picture := Image.create_empty(ceili(shown.size.x / step), ceili(shown.size.y / step), false, Image.FORMAT_RGB8)
	var walked: Dictionary = {}
	for cell: Vector2i in seen:
		var at := origin + Vector2(cell) * step
		walked[Vector2i((at / 8.0).floor())] = true
		var dot := Vector2i(((at - shown.position) / step).floor())
		if Rect2i(Vector2i.ZERO, picture.get_size()).has_point(dot):
			picture.set_pixelv(dot, Color.WHITE if seen[cell] else Color.RED)
	picture.save_png("%s/%s_walk.png" % [_args.get("out", "user://"), map_name])
	print("SAVED %s: %d places, map %s" % [map_name, seen.size(), bounds])
	var stands: Array = seen.keys().map(func(cell: Vector2i) -> Vector2: return origin + Vector2(cell) * step)
	for shape in scene.find_children("*", "CollisionShape2D", true, false):
		var home := shape.get_parent()
		if home.name in ["Door Areas", "Interactables", "FishingAreas"] and not shape.disabled and shape.shape != null:
			var size: Vector2 = shape.shape.get_rect().size * shape.global_scale.abs()
			var area := Rect2(shape.global_position - size * 0.5, size)
			if not _is_near(walked, area):
				print("SAVED UNREACHABLE %s %s %s at %s" % [map_name, home.name, shape.name, shape.global_position])
			elif home.name == "Interactables":
				var short := _closest(player, stands, func(at: Vector2) -> float: return at.distance_to(at.clamp(area.position, area.end)))
				if short > 0.0:
					print("SAVED CAN'T READ %s %s at %s, %.1f too far" % [map_name, shape.name, area, short])
			elif home.name == "FishingAreas" and not stands.any(func(at: Vector2) -> bool: return area.has_point(at)):
				print("SAVED CAN'T FISH %s %s at %s" % [map_name, shape.name, area])
	var path := "res://NPC_and_Opponent_Data/Characters/%s.json" % scene.get_map_data_name()
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	var scheduled: Dictionary = {}
	for group in ["npcs", "opponents"]:
		for who in cast.get(group, {}):
			scheduled[who] = true
			var home: Transform2D = MapManager._opponents_container.global_transform
			for at: Array in _spots_of(cast[group][who]):
				var short := INF
				for step_to: Vector2 in _route_of(cast[group][who]):
					short = minf(short, _talk_gap(player, stands, home * (Vector2(at[0], at[1]) + step_to)))
					if short <= 0.0:
						break
				if short > 0.0:
					print("SAVED CAN'T TALK %s %s at %s, %.1f too far" % [map_name, who, at, short])
	for body in get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("opponents"):
		var who: String = body.npc_name if "npc_name" in body else body.opponent_name
		var short := _talk_gap(player, stands, body.global_position)
		if body.visible and short > 0.0 and not scheduled.has(who):
			print("SAVED CAN'T TALK %s %s at %s, %.1f too far" % [map_name, who, body.global_position, short])
	for pickup: EvoItemPickup in get_tree().get_nodes_in_group(EvoItemPickup.GROUP):
		if not _is_near(walked, Rect2(pickup.global_position, Vector2.ONE)):
			print("SAVED UNREACHABLE %s item on the ground %s at %s" % [map_name, pickup.pickup_id, pickup.global_position])
	for marker in scene.find_children("*", "Marker2D", true, false):
		if not _is_near(walked, Rect2((marker as Marker2D).global_position, Vector2.ONE)):
			print("SAVED FAR MARKER %s %s at %s" % [map_name, marker.name, (marker as Marker2D).global_position])


## Every map position a character's schedule stands them at.
func _spots_of(who) -> Array:
	var out: Array = []
	if who is Dictionary:
		for rule in [who] + (who["when"] if who.get("when") is Array else []):
			var at = rule.get("at") if rule is Dictionary else null
			if at is Array and at.size() == 2 and not at[0] is String and not at in out:
				out.append(at)
	return out


## Where a character's route takes them, from the spot they start on.
func _route_of(who) -> Array:
	var out: Array = [Vector2.ZERO]
	var move = who.get("move") if who is Dictionary else null
	if move is Dictionary and move.get("steps") is Array:
		for leg in move["steps"]:
			if leg is Dictionary and leg.get("to") is Array:
				var to := Vector2(leg["to"][0], leg["to"][1])
				var from: Vector2 = out[-1]
				for n in range(1, ceili(from.distance_to(to) / 16.0) + 1):
					out.append(from.move_toward(to, 16.0 * n))
	return out


## Every GROUND_CELL square with a tile drawn on it.
func _ground_cells(scene: Node) -> Dictionary:
	var out: Dictionary = {}
	for layer in scene.find_children("*", "TileMapLayer", true, false):
		if layer.tile_set == null or not layer.is_visible_in_tree():
			continue
		var half: Vector2 = Vector2(layer.tile_set.tile_size) * 0.5
		for cell in layer.get_used_cells():
			var middle: Vector2 = layer.map_to_local(cell)
			var a: Vector2 = layer.global_transform * (middle - half)
			var b: Vector2 = layer.global_transform * (middle + half)
			for x in range(floori(a.x / GROUND_CELL), ceili(b.x / GROUND_CELL)):
				for y in range(floori(a.y / GROUND_CELL), ceili(b.y / GROUND_CELL)):
					out[Vector2i(x, y)] = true
	return out


## How far the player's talking circle falls short of somebody standing at `where`, from the best place to stand.
func _talk_gap(player: CharacterBody2D, stands: Array, where: Vector2) -> float:
	return _closest(player, stands, func(at: Vector2) -> float:
		var circle := at + Vector2(-1.0, 1.0)
		return circle.distance_to(circle.clamp(where + Vector2(-11.0, -10.0), where + Vector2(11.0, 15.0))) - 26.0)


## The smallest `gap` the player can get to: from the best of `stands`, then a pixel at a time.
func _closest(player: CharacterBody2D, stands: Array, gap: Callable) -> float:
	var best := INF
	var spot := Vector2.ZERO
	for at: Vector2 in stands:
		var short: float = gap.call(at)
		if short < best:
			best = short
			spot = at
		if best <= 0.0:
			return best
	for push in 8:
		for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			if gap.call(spot + way) < best and not player.test_move(Transform2D(0.0, spot), way):
				spot += way
				best = gap.call(spot)
	return best


## Can the player stand close enough to use it?
func _is_near(walked: Dictionary, spot: Rect2) -> bool:
	var reach := spot.grow(TALK_DISTANCE)
	for x in range(floori(reach.position.x / 8.0), ceili(reach.end.x / 8.0) + 1):
		for y in range(floori(reach.position.y / 8.0), ceili(reach.end.y / 8.0) + 1):
			if walked.has(Vector2i(x, y)):
				return true
	return false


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

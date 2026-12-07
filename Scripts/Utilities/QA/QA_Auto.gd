extends "res://Scripts/Utilities/QA/QA_Director.gd"

# ============================================================
# QA AUTO — the auto-tester half of the QA retest (see QA_Director.gd for the manual half)
# ============================================================
# Launches the real game into a scenario (same setup kinds as QA_Director: match / overworld /
# cutscene / title, plus "scene" = load one scene file), then plays a list of STEPS: real input
# events (keys, pad buttons, stick, mouse) pushed through Input.parse_input_event, waits,
# screenshots and checks. A check is a GDScript Expression evaluated against this node, so it
# can call the helpers below (focus(), bgm(), find_text()...) and read these names:
#   GS = GameState   SM = SoundManagerScript   MM = MapManager   ID = InputDevice
#   S = current scene   M = the live match main (or null)   P = the overworld player (or null)
#
#   py -3 Scripts/Utilities/QA/qa_auto.py run 448        one scenario
#   py -3 Scripts/Utilities/QA/qa_auto.py run all        every scenario, then a summary
#
# Save slot 2 (QA_Director's manual runs own slot 3), audio muted, window off-screen.
# Each run writes qa_auto/results/<id>.json; qa_auto.py folds them into qa_auto/results.json.
# ============================================================

const AUTO_SCENARIOS_PATH := "res://Scripts/Utilities/QA/qa_auto_scenarios.json"
const AUTO_SLOT := 2
const OUT_DIR := "user://qa_auto/"
## TWEAKABLE: how long a run may take in all before it is called an error.
const RUN_TIMEOUT_S := 150.0

var _checks: Array = []
var _watches: Array = []
var _stamps: Dictionary = {}
var _shots: Array = []
var _notes: Array = []
var _failed := false
var _errored := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--") and s.contains("="):
			_args[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
	_id = str(_args.get("auto", ""))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	_watchdog.call_deferred()
	_run.call_deferred()


func _watchdog() -> void:
	await get_tree().process_frame
	var limit := RUN_TIMEOUT_S
	var all = JSON.parse_string(FileAccess.get_file_as_string(AUTO_SCENARIOS_PATH))
	if all is Dictionary and all.has(_id):
		limit = float(all[_id].get("timeout", RUN_TIMEOUT_S))
	await get_tree().create_timer(limit, true, false, true).timeout
	_errored = "timed out (run limit)"
	_finish()


func _run() -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string(AUTO_SCENARIOS_PATH))
	if not (all is Dictionary) or not all.has(_id):
		_errored = "no auto scenario '%s'" % _id
		_finish()
		return
	_sc = all[_id]
	var setup: Dictionary = _sc.get("setup", {})
	print("QA AUTO: scenario ", _id, " - ", _sc.get("title", ""))
	_prep_slot(setup.get("slot", {}))
	for pre in setup.get("pre", []):
		_eval(str(pre))
	match str(setup.get("kind", "overworld")):
		"match":
			await _setup_match(setup)
		"overworld":
			await _setup_overworld(setup)
			await _until_expr("P != null and S != null", 20.0)
		"cutscene":
			DebugCutscenes.launch(str(setup.get("cutscene", "")))
		"title":
			get_tree().change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
		"scene":
			get_tree().change_scene_to_file(str(setup.get("scene", "")))
		"none":
			pass
		_:
			_errored = "unknown setup kind %s" % setup.get("kind")
			_finish()
			return
	await _wait(float(setup.get("settle", 1.5)))
	print("QA AUTO: ready - ", _id)
	for step in _sc.get("steps", []):
		if _errored != "":
			break
		await _step(step)
	_finish()


## Slot 2, not QA_Director's slot 3 (the manual run may be open at the same time).
func _prep_slot(spec: Dictionary) -> void:
	GameState.start_new_game(AUTO_SLOT)
	if bool(spec.get("fresh", false)):
		return
	GameState.progress["first_launch_complete"] = true
	if bool(spec.get("stock", true)):
		for code in ["CHT.All_Cards_1", "CHT.All_Cards_2", "CHT.All_Cards_3", "CHT.All_Cards_4",
				"CHT.All_Coins", "CHT.All_Costumes", "CHT.All_Sleeves", "CHT.All_Energy_Styles",
				"CHT.Gimme_Cash"]:
			CheatManager.apply_code(code)
	_story_state(int(spec.get("date", 5)), str(spec.get("time", "Afternoon")))
	for f in spec.get("flags", []):
		GameState.set_flag(str(f))
	var extra: Dictionary = spec.get("progress", {})
	for k in extra:
		GameState.progress[k] = extra[k]
	GameState.save_progress()
	_write_current_data(spec.get("current_data", {}))


## No scenario card on screen (it would sit in every screenshot).
func _build_card() -> void:
	pass


# ============================================================
# STEPS
# ============================================================

func _step(st: Dictionary) -> void:
	if st.has("repeat"):
		# {"repeat": [steps], "until": expr, "timeout": s} - loop the steps until expr is true.
		var t0 := Time.get_ticks_msec()
		var ok := false
		while Time.get_ticks_msec() - t0 < int(float(st.get("timeout", 30.0)) * 1000.0) and _errored == "":
			var v = _eval(str(st.get("until", "false")), true)
			if v is bool and v:
				ok = true
				break
			for sub in st["repeat"]:
				await _step(sub)
		if not ok and not bool(st.get("soft", false)):
			_check(false, str(st.get("label", "repeat until " + str(st.get("until")))), "timed out")
		return
	if st.has("if"):
		# {"if": expr, "then": [steps], "else": [steps]}
		var c = _eval(str(st["if"]), true)
		for sub in (st.get("then", []) if (c is bool and c) else st.get("else", [])):
			await _step(sub)
		return
	if st.has("watch"):
		# {"watch": cond, "check": expr, "label": ...} - from now on, every frame cond is true, check must be.
		_watches.append({"cond": str(st["watch"]), "check": str(st["check"]), "label": str(st.get("label", st["check"])),
			"seen": 0, "bad": 0, "detail": "", "show": str(st.get("show", ""))})
		return
	if st.has("stamp"):
		_stamps[str(st["stamp"])] = Time.get_ticks_msec()
	elif st.has("wait"):
		await _wait(float(st["wait"]))
	elif st.has("frames"):
		for _i in int(st["frames"]):
			await get_tree().process_frame
	elif st.has("key"):
		await _key(str(st["key"]), st)
	elif st.has("key_down") or st.has("key_up"):
		# {"key_down": "Shift"} ... {"key_up": "Shift"} - a key held across other steps.
		var down := st.has("key_down")
		var kc := OS.find_keycode_from_string(str(st.get("key_down", st.get("key_up"))))
		var ke := InputEventKey.new()
		ke.keycode = kc
		ke.physical_keycode = kc
		ke.pressed = down
		if kc == KEY_SHIFT:
			ke.shift_pressed = down
		Input.parse_input_event(ke)
		await _wait(0.1)
	elif st.has("pad"):
		await _pad(str(st["pad"]), st)
	elif st.has("axis"):
		var a: Array = st["axis"]
		await _axis(int(a[0]), float(a[1]), float(a[2]) if a.size() > 2 else 0.15)
	elif st.has("axis_raw"):
		var ar: Array = st["axis_raw"]
		var em := InputEventJoypadMotion.new()
		em.device = 0
		em.axis = int(ar[0])
		em.axis_value = float(ar[1])
		Input.parse_input_event(em)
		await _wait(float(st.get("gap", 0.05)))
	elif st.has("action"):
		await _action(str(st["action"]), st)
	elif st.has("click"):
		var c: Array = st["click"]
		await _click(Vector2(float(c[0]), float(c[1])), st)
	elif st.has("click_node"):
		var n = _eval(str(st["click_node"]))
		if n is Control and is_instance_valid(n):
			await _click((n as Control).get_global_rect().get_center(), st)
		else:
			_check(false, str(st.get("label", "click_node " + str(st["click_node"]))), "node not found")
	elif st.has("move"):
		var mv: Array = st["move"]
		_mouse_move(Vector2(float(mv[0]), float(mv[1])))
		await get_tree().process_frame
	elif st.has("shot"):
		await _shot(str(st["shot"]))
	elif st.has("until"):
		var ok := await _until_expr(str(st["until"]), float(st.get("timeout", 10.0)))
		if not ok and not bool(st.get("soft", false)):
			_check(false, str(st.get("label", "until " + str(st["until"]))), "timed out")
	elif st.has("expect"):
		var v = _eval(str(st["expect"]))
		var ok2: bool = v is bool and v
		var detail := ""
		if st.has("show"):
			detail = str(_eval(str(st["show"])))
		_check(ok2, str(st.get("label", st["expect"])), detail if detail != "" else str(v))
	elif st.has("note"):
		_notes.append("%s = %s" % [str(st.get("label", st["note"])), str(_eval(str(st["note"])))])
	elif st.has("call"):
		var r = _eval(str(st["call"]))
		if r is Signal:
			await r
	elif st.has("print"):
		print("QA AUTO NOTE: ", str(_eval(str(st["print"]))))


func _process(_d: float) -> void:
	for w in _watches:
		var c = _eval(str(w["cond"]), true)
		if not (c is bool and c):
			continue
		w["seen"] += 1
		var v = _eval(str(w["check"]), true)
		if not (v is bool and v):
			w["bad"] += 1
			if w["detail"] == "":
				w["detail"] = str(_eval(str(w["show"]), true)) if w["show"] != "" else "first failed on frame %d" % w["seen"]


func _wait(s: float) -> void:
	if s <= 0.0:
		return
	await get_tree().create_timer(s, true, false, true).timeout


func _until_expr(expr: String, timeout: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(timeout * 1000.0):
		var v = _eval(expr, true)
		if v is bool and v:
			return true
		await get_tree().process_frame
	return false


func _check(ok: bool, label: String, detail: String) -> void:
	_checks.append({"ok": ok, "label": label, "detail": detail})
	if not ok:
		_failed = true
	print("QA AUTO CHECK: ", "PASS " if ok else "FAIL ", label, "  [", detail, "]")


# ── Input injection ──────────────────────────────────────────────────────────

const PAD := {
	"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "X": JOY_BUTTON_X, "Y": JOY_BUTTON_Y,
	"BACK": JOY_BUTTON_BACK, "START": JOY_BUTTON_START, "GUIDE": JOY_BUTTON_GUIDE,
	"L1": JOY_BUTTON_LEFT_SHOULDER, "R1": JOY_BUTTON_RIGHT_SHOULDER,
	"LS": JOY_BUTTON_LEFT_STICK, "RS": JOY_BUTTON_RIGHT_STICK,
	"UP": JOY_BUTTON_DPAD_UP, "DOWN": JOY_BUTTON_DPAD_DOWN,
	"LEFT": JOY_BUTTON_DPAD_LEFT, "RIGHT": JOY_BUTTON_DPAD_RIGHT,
}


func _key(name: String, st: Dictionary) -> void:
	var code := OS.find_keycode_from_string(name)
	if code == KEY_NONE:
		_check(false, "key " + name, "unknown key name")
		return
	var times := int(st.get("times", 1))
	for _i in times:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = true
		e.shift_pressed = bool(st.get("shift", false))
		e.ctrl_pressed = bool(st.get("ctrl", false))
		e.alt_pressed = bool(st.get("alt", false))
		Input.parse_input_event(e)
		await _wait(float(st.get("hold", 0.06)))
		var r := e.duplicate() as InputEventKey
		r.pressed = false
		Input.parse_input_event(r)
		await _wait(float(st.get("gap", 0.15)))


func _pad(name: String, st: Dictionary) -> void:
	if not PAD.has(name):
		_check(false, "pad " + name, "unknown pad button")
		return
	var times := int(st.get("times", 1))
	for _i in times:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = PAD[name]
		e.pressed = true
		e.pressure = 1.0
		Input.parse_input_event(e)
		await _wait(float(st.get("hold", 0.06)))
		var r := InputEventJoypadButton.new()
		r.device = 0
		r.button_index = PAD[name]
		r.pressed = false
		Input.parse_input_event(r)
		await _wait(float(st.get("gap", 0.2)))


func _axis(axis: int, value: float, hold: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	await _wait(hold)
	var r := InputEventJoypadMotion.new()
	r.device = 0
	r.axis = axis
	r.axis_value = 0.0
	Input.parse_input_event(r)
	await _wait(0.2)


func _action(name: String, st: Dictionary) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(float(st.get("hold", 0.06)))
	var r := InputEventAction.new()
	r.action = name
	r.pressed = false
	Input.parse_input_event(r)
	await _wait(0.15)


## Canvas (viewport) position -> the window position an OS click would carry.
func _to_window(p: Vector2) -> Vector2:
	return get_tree().root.get_final_transform() * p


func _mouse_move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = _to_window(p)
	e.global_position = e.position
	e.relative = Vector2(8, 8)
	Input.parse_input_event(e)


func _click(p: Vector2, st: Dictionary) -> void:
	_mouse_move(p)
	await get_tree().process_frame
	var btn := MOUSE_BUTTON_RIGHT if str(st.get("button", "left")) == "right" else MOUSE_BUTTON_LEFT
	var e := InputEventMouseButton.new()
	e.position = _to_window(p)
	e.global_position = e.position
	e.button_index = btn
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT if btn == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_LEFT
	e.pressed = true
	e.alt_pressed = bool(st.get("alt", false))
	e.shift_pressed = bool(st.get("shift", false))
	Input.parse_input_event(e)
	await _wait(float(st.get("hold", 0.06)))
	var r := e.duplicate() as InputEventMouseButton
	r.pressed = false
	r.button_mask = 0
	Input.parse_input_event(r)
	await _wait(float(st.get("gap", 0.25)))


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(OUT_DIR + "shots")
	var path := OUT_DIR + "shots/%s_%s.png" % [_id, name]
	img.save_png(path)
	var abs_path := ProjectSettings.globalize_path(path)
	_shots.append(abs_path)
	# A black frame means the off-screen window isn't rendering - say so rather than "pass" on it.
	var small := img.duplicate() as Image
	small.resize(32, 18)
	var lum := 0.0
	for y in 18:
		for x in 32:
			lum += small.get_pixel(x, y).get_luminance()
	if lum / 576.0 < 0.01:
		_notes.append("screenshot %s is (almost) black" % name)


# ============================================================
# EXPRESSION HELPERS (callable from a scenario's expect / until / call / click_node)
# ============================================================

func _eval(expr: String, quiet: bool = false):
	var e := Expression.new()
	var names := PackedStringArray(["GS", "SM", "MM", "ID", "S", "M", "P"])
	if e.parse(expr, names) != OK:
		if not quiet:
			_check(false, "parse: " + expr, e.get_error_text())
		return null
	var r = e.execute([GameState, SoundManagerScript, MapManager, InputDevice,
		get_tree().current_scene, match_main(), player()], self, not quiet)
	if e.has_execute_failed():
		if not quiet:
			_check(false, "eval: " + expr, e.get_error_text())
		return null
	return r


func match_main() -> Node:
	for n in get_tree().root.get_children():
		var m = n.get("current_main")
		if m != null and is_instance_valid(m):
			return m
	var cs := get_tree().current_scene
	if cs != null and "player_active_pokemon" in cs and "bench_setup_phase_active" in cs:
		return cs
	return null


func player() -> Node:
	var cs := get_tree().current_scene
	if cs == null:
		return null
	var p = cs.get("_player")
	return p if p != null and is_instance_valid(p) else null


## The focused Control's name ("" if none).
func focus() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return f.name if f != null else ""


func focus_node() -> Control:
	return get_viewport().gui_get_focus_owner()


## The focused Control's own text, or the first text found inside it.
func focus_text() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return text_in(f) if f != null else ""


func text_in(n: Node) -> String:
	if n == null:
		return ""
	var t = n.get("text")
	if t is String and t != "":
		return t
	for c in n.get_children():
		var s := text_in(c)
		if s != "":
			return s
	return ""


## The global BGM path (file name only) - "" when nothing is playing on the global player.
func bgm() -> String:
	var p: AudioStreamPlayer = SoundManagerScript.bgm_player
	if p == null or not is_instance_valid(p) or not p.playing:
		return ""
	return str(SoundManagerScript._current_bgm_path).get_file()


## Every AudioStreamPlayer anywhere that is playing a stream from Audio/BGM (file names).
func bgm_all() -> Array:
	var out: Array = []
	_collect_bgm(get_tree().root, out)
	return out


func _collect_bgm(n: Node, out: Array) -> void:
	if n is AudioStreamPlayer and (n as AudioStreamPlayer).playing and (n as AudioStreamPlayer).stream != null:
		var path := (n as AudioStreamPlayer).stream.resource_path
		if path.contains("/BGM/"):
			out.append(path.get_file())
	for c in n.get_children():
		_collect_bgm(c, out)


## First VISIBLE node (Label / Button / RichTextLabel) whose text contains `needle` (case-insensitive).
func find_text(needle: String) -> Node:
	return _find_text(get_tree().root, needle.to_lower())


func _find_text(n: Node, needle: String) -> Node:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return null
	if n is Label or n is Button or n is RichTextLabel:
		var t := str(n.get("text")).to_lower()
		if n is RichTextLabel:
			t = (n as RichTextLabel).get_parsed_text().to_lower()
		if t.contains(needle):
			return n
	for c in n.get_children():
		var r := _find_text(c, needle)
		if r != null:
			return r
	return null


func has_text(needle: String) -> bool:
	return find_text(needle) != null


## First node named `nm` anywhere (visible or not).
func node(nm: String) -> Node:
	return get_tree().root.find_child(nm, true, false)


## Node property by path from root find (for quick reads).
func prop(nm: String, p: String):
	var n := node(nm)
	return n.get(p) if n != null else null


func vis(n) -> bool:
	return n is CanvasItem and is_instance_valid(n) and (n as CanvasItem).is_visible_in_tree()


func scene_name() -> String:
	var cs := get_tree().current_scene
	return cs.scene_file_path.get_file().get_basename() if cs != null else ""


## The topmost open message box text (overworld DynamicMessageBox), "" if none.
func message() -> String:
	var panel = MapManager.message_panel
	if panel == null or not is_instance_valid(panel) or not panel.visible:
		return ""
	return text_in_all(panel)


func text_in_all(n: Node) -> String:
	var out := ""
	if n is Label:
		out += (n as Label).text + " "
	elif n is RichTextLabel:
		out += (n as RichTextLabel).get_parsed_text() + " "
	for c in n.get_children():
		out += text_in_all(c)
	return out


## The grid cell (direct child of a GridContainer) holding `c`, or null.
func grid_cell(c: Node) -> Control:
	while c != null:
		if c.get_parent() is GridContainer:
			return c as Control
		c = c.get_parent()
	return null


func focus_cell_index() -> int:
	var cell := grid_cell(focus_node())
	return cell.get_index() if cell != null else -1


func focus_grid_columns() -> int:
	var cell := grid_cell(focus_node())
	return (cell.get_parent() as GridContainer).columns if cell != null else -1


## A meta value on the focused node or any of its ancestors.
func focus_meta(key: String) -> String:
	var c: Node = focus_node()
	while c != null:
		if c.has_meta(key):
			return str(c.get_meta(key))
		c = c.get_parent()
	return ""


## The sub-menu open over the map (Base_Map_Scene._submenu_canvas_layer's scene), or null.
func submenu() -> Node:
	var cs := get_tree().current_scene
	if cs == null:
		return null
	var layer = cs.get("_submenu_canvas_layer")
	if layer == null or not is_instance_valid(layer) or layer.get_child_count() == 0:
		return null
	return layer.get_child(0)


func pause_menu() -> Node:
	var cs := get_tree().current_scene
	return cs.get("_menu_instance") if cs != null else null


func window_size(w: int, h: int) -> bool:
	DisplayServer.window_set_size(Vector2i(w, h))
	return true


func canvas_size() -> Vector2:
	return get_tree().root.get_visible_rect().size


## True when every visible Control child of `n` sits fully inside the canvas.
func all_on_screen(n: Node) -> bool:
	var vr := get_tree().root.get_visible_rect()
	for c in n.get_children():
		if c is Control and (c as Control).visible:
			var r := (c as Control).get_global_rect()
			if r.size.x > 0 and not vr.grow(2).encloses(r):
				print("QA AUTO: off screen ", c.name, " ", r, " canvas ", vr)
				return false
	return true


## The DEL debug menu or the bug-report fallback menu is up.
func debug_open() -> bool:
	return MapManager.is_debug_menu_open() or BugReport.get("_fallback") != null


## BGM players playing MUSIC (file names with a "(Game)" credit - bracket-less files are ambience).
func music() -> Array:
	var out: Array = []
	for f in bgm_all():
		if str(f).contains("("):
			out.append(f)
	return out


var _i0 := 0
var _v0: Vector2 = Vector2.ZERO
var _v1: Vector2 = Vector2.ZERO
var _i1 := 0
var _s0 := ""
var _f0 := 0.0


func focus_y() -> float:
	var f := focus_node()
	return f.get_global_rect().get_center().y if f != null else -1.0


func focus_x() -> float:
	var f := focus_node()
	return f.get_global_rect().get_center().x if f != null else -1.0


func grab(n) -> bool:
	if n is Control and is_instance_valid(n):
		(n as Control).grab_focus()
		return true
	return false


## The first NPC (group "npcs") of this npc_type on the current map, or null.
func npc_of_type(t: String) -> Node2D:
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and str(n.get("npc_type")) == t and (n as Node).is_inside_tree():
			return n as Node2D
	return null


func npc_named(nm: String) -> Node2D:
	for g in ["npcs", "opponents"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n) and (str(n.get("npc_name")) == nm or str(n.get("opponent_name")) == nm or n.name == nm):
				return n as Node2D
	return null


## Puts the player `offset` px from `target` (a Node2D or a Vector2), facing `facing`.
func place_player(target, offset: Vector2, facing: String) -> bool:
	var p := player()
	if p == null:
		return false
	var at: Vector2 = target if target is Vector2 else (target as Node2D).global_position
	(p as Node2D).global_position = at + offset
	if p.has_method("set_direction"):
		p.set_direction(facing)
	return true


func facing() -> String:
	var p := player()
	return str(p.get_current_direction()) if p != null and p.has_method("get_current_direction") else ""


func ppos() -> Vector2:
	var p := player()
	return (p as Node2D).global_position if p != null else Vector2.ZERO


## The global centre of the first CollisionShape2D under the node at `path` in the current scene.
func shape_pos(path: String) -> Vector2:
	var cs := get_tree().current_scene
	var n := cs.get_node_or_null(path) if cs != null else null
	if n == null:
		return Vector2.ZERO
	if n is CollisionShape2D:
		return (n as Node2D).global_position
	for c in n.get_children():
		if c is CollisionShape2D:
			return (c as Node2D).global_position
	return (n as Node2D).global_position if n is Node2D else Vector2.ZERO


## Door CollisionShape2Ds of the current map whose target_scene contains `needle`.
func doors_to(needle: String) -> int:
	var cs := get_tree().current_scene
	var da := cs.get_node_or_null("Door Areas") if cs != null else null
	if da == null:
		return 0
	var n := 0
	for c in da.get_children():
		if str(c.get_meta("target_scene", "")).contains(needle):
			n += 1
	return n


## The shop-bubble texture file an NPC of this type would show ("none" if no such NPC here).
func bubble(t: String) -> String:
	var n := npc_of_type(t)
	if n == null or not n.has_method("_get_bubble_texture"):
		return "none"
	var tex: Texture2D = n._get_bubble_texture()
	return tex.resource_path.get_file() if tex != null else ""


# ── Flip-5 coin challenge (#534) ──
var _coin_tails: Array = []
var _coin_first: Dictionary = {}

## Remembers which challenge coins show TAILS right now; returns how many.
func coin_mark() -> int:
	_coin_tails.clear()
	_coin_first.clear()
	var heads: Texture2D = load(MapManager.COINFLIP_HEADS_PATH)
	var rects: Array = MapManager._coinflip_rects
	for i in rects.size():
		if is_instance_valid(rects[i]) and (rects[i] as TextureRect).texture != heads:
			_coin_tails.append(i)
	return _coin_tails.size()


## Every frame (a watch): the first spin angle of each remembered tails coin as it launches.
func coin_sample() -> bool:
	var rects: Array = MapManager._coinflip_rects
	for i in _coin_tails:
		if _coin_first.has(i) or i >= rects.size() or not is_instance_valid(rects[i]):
			continue
		var sp := (rects[i] as Node).get_node_or_null("Spin3D")
		if sp != null:
			_coin_first[i] = float(sp.get("angle"))
	return true


## Every remembered tails coin launched from its tails face (angle ~PI), none from heads (~0).
func coin_ok() -> bool:
	if _coin_first.size() != _coin_tails.size():
		return false
	for i in _coin_first:
		if absf(fposmod(float(_coin_first[i]), TAU) - PI) > 1.2:
			return false
	return true


func coin_report() -> String:
	return "tails coins %s first angles %s" % [str(_coin_tails), str(_coin_first)]


## Copies a bundled starter deck into this slot's decks as `nm` (pair with slot.current_data.deck).
func seed_deck(nm: String, starter: String) -> bool:
	DirAccess.make_dir_recursive_absolute(GameState.PLAYER_DECKS_FOLDER)
	var src := FileAccess.get_file_as_string("res://Player_Data/Starter_Decks/%s.json" % starter)
	var f := FileAccess.open(GameState.PLAYER_DECKS_FOLDER + nm + ".json", FileAccess.WRITE)
	if f == null or src == "":
		return false
	f.store_string(src)
	f.close()
	return true


## The match cursor sits on a Basic Pokémon card (an opening Active pick).
func focus_basic() -> bool:
	var m := match_main()
	if m == null or m.board_nav == null:
		return false
	var k = m.board_nav._focus_key
	if not (k is card_object):
		return false
	var md: Dictionary = (k as card_object).metadata
	return str(md.get("supertype", "")).begins_with("Pok") and "Basic" in md.get("subtypes", [])


func zoom_id() -> int:
	var m := match_main()
	return m.zoomed_card_node.get_instance_id() if m != null and m.zoomed_card_node != null else 0


## The first opponent standing on this map (group "opponents"), or null.
func opp_any() -> Node:
	var cs := get_tree().current_scene
	for n in get_tree().get_nodes_in_group("opponents"):
		if cs != null and cs.is_ancestor_of(n) and (n as CanvasItem).is_visible_in_tree():
			return n
	return null


func follower() -> Node:
	var l := get_tree().get_nodes_in_group(PokemonFollower.GROUP)
	return l[0] if not l.is_empty() else null


func follower_capturable() -> bool:
	return FollowingPokemon.capturable(follower())


func affection_add(key: String, amount: int) -> int:
	return PokemonAffection.add(key, amount)


## The docked action menu's highlighted row (-1 when none is open).
func action_cursor() -> int:
	if not MapManager.action_menu_open():
		return -1
	return int(MapManager._action_menu._cursor)


## The pause menu's tile mosaic: every visible control of real size (a tile, its art, its label) under
## the groups, but not the stretched dim nor tiny helper nodes, as one rect.
func tiles_rect() -> Rect2:
	var out := Rect2()
	var first := true
	for c in _tile_parts():
		var r := (c as Control).get_global_rect()
		out = r if first else out.merge(r)
		first = false
	return out


func _tile_parts() -> Array:
	var pm := pause_menu()
	var parts: Array = []
	if pm == null:
		return parts
	for g in pm.get_children():
		if not (g is Control) or g.name == "black_background" or not (g as Control).visible:
			continue
		for c in [g] + g.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().get_area() >= 6000.0:
				parts.append(c)
	return parts


## Every tile part inside the canvas ("" if so, else the first one that is not).
func tiles_off_screen() -> String:
	var vr := get_tree().root.get_visible_rect().grow(2)
	for c in _tile_parts():
		if not vr.encloses((c as Control).get_global_rect()):
			return "%s %s" % [c.name, str((c as Control).get_global_rect())]
	return ""


## Where the mosaic's centre sits relative to the canvas centre.
func tiles_off() -> Vector2:
	return tiles_rect().get_center() - canvas_size() * 0.5


## The open Olly-intro deck choice (IntroDeckChoice), or null.
func deck_choice() -> Node:
	for n in get_tree().root.find_children("*", "", true, false):
		if n is IntroDeckChoice and (n as CanvasItem).is_visible_in_tree():
			return n
	return null


func pack_chip_text() -> String:
	var n := find_text("PACK ")
	return (n as Label).text if n is Label else ""


## The first opponent on this map who walks (a route or a wander), or null.
func opp_mover() -> Node:
	var cs := get_tree().current_scene
	for n in get_tree().get_nodes_in_group("opponents"):
		if cs != null and cs.is_ancestor_of(n) and str(n.get("movement_pattern")) in ["route", "random_wander"]:
			return n
	return null


func opp_names() -> String:
	var out: Array = []
	for n in get_tree().get_nodes_in_group("opponents"):
		if is_instance_valid(n) and n.is_inside_tree():
			out.append(str(n.get("opponent_name")))
	return ", ".join(out)


func opp_named(nm: String) -> Node:
	for n in get_tree().get_nodes_in_group("opponents"):
		if str(n.get("opponent_name")) == nm and is_instance_valid(n) and n.is_inside_tree():
			return n
	return null


## A MatchTransition overlay is up (zoom / VS / decks).
func transition_up() -> bool:
	for n in get_tree().root.get_children():
		if n is MatchTransition:
			return true
	return false


## The opening toss: whatever the player calls, the coin lands that way (win) or the other (lose).
func rig_toss(win: bool) -> bool:
	var m := match_main()
	if m == null:
		return false
	m.coin_call_made.connect(func(h: bool): m.coin_future.push_front(h if win else not h), CONNECT_ONE_SHOT)
	return true


## A label holding `needle`, grown to its pulse peak (scale k round its pivot), fits inside every
## clipping ancestor. "" when it fits, else what crops it.
func pulse_clip(needle: String, k: float) -> String:
	var lbl := find_text(needle) as Control
	if lbl == null:
		return "no label with '%s'" % needle
	var r := lbl.get_global_rect()
	var piv := r.position + lbl.pivot_offset * lbl.get_global_transform().get_scale()
	# The glyphs, not the label box: a centred, wrapped caption is narrower than its rect.
	if lbl is Label and (lbl as Label).horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		var f: Font = lbl.get_theme_font("font")
		var fs: int = lbl.get_theme_font_size("font_size")
		var tw: float = f.get_multiline_string_size((lbl as Label).text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs).x
		tw = minf(tw, r.size.x)
		r = Rect2(Vector2(r.get_center().x - tw * 0.5, r.position.y), Vector2(tw, r.size.y))
	var grown := Rect2(piv + (r.position - piv) * k, r.size * k)
	var a := lbl.get_parent()
	while a != null and a is Control:
		if (a as Control).clip_contents and not (a as Control).get_global_rect().grow(0.5).encloses(grown):
			return "%s %s crops %s" % [a.name, str((a as Control).get_global_rect()), str(grown)]
		a = a.get_parent()
	return ""


## Loads another map (its default spawn).
func go(map_name: String) -> bool:
	SceneCache.change_scene(MAPS + map_name + ".tscn")
	return true


func const_of(obj: Object, nm: String):
	var scr = obj.get_script()
	return scr.get_script_constant_map().get(nm) if scr != null else null


## Seconds since a {"stamp": name} step.
func since(nm: String) -> float:
	return (Time.get_ticks_msec() - int(_stamps.get(nm, Time.get_ticks_msec()))) / 1000.0


func set_var(obj: Object, nm: String, v) -> bool:
	obj.set(nm, v)
	return true


func log_line(s: String) -> bool:
	print("QA AUTO LOG: ", s)
	return true


# ============================================================
# RESULT
# ============================================================

var _done := false

func _finish() -> void:
	if _done:
		return
	_done = true
	for w in _watches:
		if int(w["seen"]) == 0:
			_check(false, "watch: " + str(w["label"]), "condition never came up")
		else:
			_check(int(w["bad"]) == 0, "watch: " + str(w["label"]),
				"%d/%d frames bad %s" % [int(w["bad"]), int(w["seen"]), str(w["detail"])])
	_watches.clear()
	var status := "pass"
	if _errored != "":
		status = "error"
	elif _failed:
		status = "fail"
	elif _checks.is_empty():
		status = "error"
		_errored = "no checks ran"
	var out := {"id": _id, "title": _sc.get("title", ""), "covers": _sc.get("covers", []),
		"status": status, "error": _errored, "checks": _checks, "notes": _notes, "shots": _shots,
		"log_expect": _sc.get("log_expect", []), "log_absent": _sc.get("log_absent", [])}
	DirAccess.make_dir_recursive_absolute(OUT_DIR + "results")
	var f := FileAccess.open(OUT_DIR + "results/%s.json" % _id, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("QA AUTO: done - ", _id, " ", status, (" (" + _errored + ")") if _errored != "" else "")
	await get_tree().create_timer(0.3, true, false, true).timeout
	get_tree().quit()

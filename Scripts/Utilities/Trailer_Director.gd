extends "res://Scripts/Utilities/Gif_Director.gd"

# ============================================================
# TRAILER DIRECTOR — the trailer's shots on top of Gif_Director
# ============================================================
# Same command line as Gif_Director (Gif_Director_Boot loads this file):
#   --shot=<name> --out=<dir> --window=1920x1080 --size=1920x1080 --jpg=1
# Extra:
#   --stripe_t0=<s> --stripe_rate=<r>   the menu/backdrop stripes scroll by a recording
#       clock (global shader param `stripe_clock`) = t0 + rate * seconds recorded, so clips
#       cut together in the trailer without the stripes jumping. Default: frozen at 0.
# ============================================================

var _stripe_secs := 0.0


func _ready() -> void:
	super._ready()
	_set_stripes()


func _process(delta: float) -> void:
	super._process(delta)
	if _recording:
		_stripe_secs += delta
	_set_stripes()
	# Clock and time banner stay hidden on every map, whenever they pop up.
	var cs := get_tree().current_scene
	if cs != null and "_ui_layer" in cs and _args.get("show_clock", "0") != "1":
		hide_map_ui(cs)


func _set_stripes() -> void:
	if _args.has("stripe_map"):
		RenderingServer.global_shader_parameter_set("stripe_clock", _stripe_map_clock(_frame))
		return
	var t0 := float(_args.get("stripe_t0", "0"))
	var rate := float(_args.get("stripe_rate", "0"))
	RenderingServer.global_shader_parameter_set("stripe_clock", t0 + rate * _stripe_secs)


var _stripe_pieces: Array = []

## --stripe_map="a:b:T:r;..." : saved frame k in [a, b) shows the stripes at trailer
## time T + (k - a) * r / 30, so each piece the trailer uses lines up with its slot.
## Between pieces the clock holds where the last one ended.
func _stripe_map_clock(k: int) -> float:
	if _stripe_pieces.is_empty():
		for part in str(_args["stripe_map"]).split(";", false):
			var v := part.split(":")
			_stripe_pieces.append([int(v[0]), int(v[1]), float(v[2]), float(v[3])])
	var clock: float = float(_stripe_pieces[0][2])
	for pc in _stripe_pieces:
		var a: int = pc[0]
		var b: int = pc[1]
		if k < a:
			break
		clock = float(pc[2]) + float(mini(k, b) - a) * float(pc[3]) / 30.0
	return clock


# ============================================================
# SCOUTING
# ============================================================

## One frame of a whole map with a labelled grid (global px), to pick walk spots.
##   --map=Celeste_Harbour --time=Afternoon
func shot_overview() -> void:
	stock_slot()
	story_state(6, str(_args.get("time", "Afternoon")))
	var path := "res://Scenes/Map_Scenes/%s.tscn" % str(_args.get("map", "Celeste_Harbour"))
	var s := await go_map(path, Vector2(0, 0), "down", 2.0)
	var box := Rect2()
	var first := true
	var stack: Array = [s]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is TileMapLayer and (n as TileMapLayer).tile_set != null:
			var l := n as TileMapLayer
			var r := l.get_used_rect()
			if r.size == Vector2i.ZERO:
				continue
			var ts := Vector2(l.tile_set.tile_size)
			var g := Rect2(l.to_global(Vector2(r.position) * ts), Vector2(r.size) * ts * l.global_scale)
			box = g if first else box.merge(g)
			first = false
	if _args.has("rect"):
		var v := str(_args["rect"]).split(",")
		box = Rect2(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	print("TRAILER: map rect ", box, " root at ", (s as Node2D).global_position if s is Node2D else Vector2.ZERO)
	var cam: Camera2D = player().camera
	player().set_physics_process(false)
	player().global_position = box.get_center()
	cam.limit_enabled = false
	cam.position_smoothing_enabled = false
	cam.global_position = box.get_center()
	var vp := Vector2(get_viewport().get_visible_rect().size)
	var z := minf(vp.x / box.size.x, vp.y / box.size.y)
	cam.zoom = Vector2(z, z)
	cam.offset = Vector2.ZERO
	# Grid every `step` world px, labelled.
	var step := float(_args.get("step", "200"))
	var layer := CanvasLayer.new()
	layer.layer = 900
	add_child(layer)
	var ox := box.get_center() - vp / (2.0 * z)
	var gx := floorf(box.position.x / step) * step
	while gx < box.end.x:
		var ln := ColorRect.new()
		ln.color = Color(1, 0, 0, 0.5)
		ln.position = Vector2((gx - ox.x) * z, 0)
		ln.size = Vector2(1, vp.y)
		layer.add_child(ln)
		var lb := Label.new()
		lb.text = str(int(gx))
		lb.position = Vector2((gx - ox.x) * z + 2, 2)
		lb.add_theme_color_override("font_color", Color.YELLOW)
		lb.add_theme_font_size_override("font_size", 14)
		layer.add_child(lb)
		gx += step
	var gy := floorf(box.position.y / step) * step
	while gy < box.end.y:
		var ln := ColorRect.new()
		ln.color = Color(1, 0, 0, 0.5)
		ln.position = Vector2(0, (gy - ox.y) * z)
		ln.size = Vector2(vp.x, 1)
		layer.add_child(ln)
		var lb := Label.new()
		lb.text = str(int(gy))
		lb.position = Vector2(2, (gy - ox.y) * z + 2)
		lb.add_theme_color_override("font_color", Color.CYAN)
		lb.add_theme_font_size_override("font_size", 14)
		layer.add_child(lb)
		gy += step
	await wait(1.5)
	rec(true)
	await frames(2)
	await done()


# ============================================================
# OVERWORLD HELPERS
# ============================================================

const SLOT_STARTS := {"Morning": 8.0, "Afternoon": 12.0, "Evening": 16.0, "Night": 20.0, "Bedtime": 24.0}

## Story state on `date`, with the clock at `hour` (8..27).
func story_at_hour(date: int, hour: float) -> void:
	var slot := "Morning"
	for s in ["Morning", "Afternoon", "Evening", "Night", "Bedtime"]:
		if hour >= float(SLOT_STARTS[s]):
			slot = s
	story_state(date, slot)
	GameState.clear_follower()
	var tpa := GameState.time_points_to_advance()
	GameState.progress["time_points"] = clampi(int(round((hour - float(SLOT_STARTS[slot])) / 4.0 * tpa)), 0, tpa - 1)
	GameState.save_progress()


## No clock, no time banner, nothing over the map.
func hide_map_ui(s: Node) -> void:
	var ui = s.get("_ui_layer")
	if ui == null:
		return
	for c in (ui as Node).get_children():
		if c is CanvasItem and c != MapManager.message_panel:
			var sc: Script = c.get_script()
			var nm: String = String(sc.get_global_name()) if sc != null else ""
			if c == s.get("_clock") or nm in ["OverworldClock", "TimeOfDayBanner"] or c.has_meta("rest_y"):
				(c as CanvasItem).visible = false


func load_spot(map: String, pos: Vector2, hour: float, facing := "down", date := 6) -> Node:
	story_at_hour(date, hour)
	var s := await go_map("res://Scenes/Map_Scenes/%s.tscn" % map, pos, facing, 0.3)
	hide_map_ui(s)
	if s.has_method("refresh_time_visuals"):
		s.refresh_time_visuals()
	player().global_position = pos
	snap_camera()
	return s


## The camera straight onto the player (no smoothing pan from wherever it was).
func snap_camera() -> void:
	var cam: Camera2D = player().camera
	if cam != null:
		cam.force_update_scroll()
		cam.reset_smoothing()


# ============================================================
# 2) WALKS — five places, five times of day, one second each
# ============================================================
## --spots="Map:x:y:hour[:dir];..."  --secs=1.0
func shot_walks() -> void:
	stock_slot()
	var secs := float(_args.get("secs", "1.0"))
	var spots := str(_args.get("spots", "Celeste_Harbour:2449:2300:9;Gym_Plaza:1704:1260:12;Celeste_Harbour:1715:560:15;Verdant_Forest:2623:130:18;Celeste_Harbour:-480:2200:21"))
	for spot in spots.split(";"):
		var b := spot.split(":")
		var dir := b[4] if b.size() > 4 else "down"
		var s := await load_spot(b[0], Vector2(float(b[1]), float(b[2])), float(b[3]), dir)
		await wait(2.5)
		hide_map_ui(s)
		Input.action_press("ui_" + dir)
		await wait(0.2)
		rec(true)
		await wait(secs)
		rec(false)
		Input.action_release("ui_" + dir)
		await get_tree().process_frame
		print("TRAILER: spot done ", spot, " frame ", _frame)
	await done()


## Where the player can stand next to `n` (offset, facing): below, left, right, above.
func free_spot_by(n: Node2D) -> Array:
	var p: CharacterBody2D = player()
	for c in [[Vector2(0, 44), "up"], [Vector2(-42, 0), "right"], [Vector2(42, 0), "left"], [Vector2(0, -44), "down"]]:
		var at: Vector2 = n.global_position + c[0]
		if not p.test_move(Transform2D(0.0, at), Vector2(0, 2)) and not p.test_move(Transform2D(0.0, at), Vector2(0, -2)):
			return c
	return [Vector2(0, 44), "up"]


# ============================================================
# 3) NPC CHATTER — walk up to people and talk, a beat each
# ============================================================
## --passes="Map@date@hour@Name,Name|..."  --hold=0.8
func shot_npcs() -> void:
	stock_slot()
	GameState.set_text_speed(_args.get("text", "fast"), false)
	var hold := float(_args.get("hold", "0.8"))
	for pass_ in str(_args.get("passes", "")).split("|"):
		var pb := pass_.split("@")
		var s := await load_spot(pb[0], Vector2(float(_args.get("x", "1400")), float(_args.get("y", "1100"))),
			float(pb[2]), "down", int(pb[1]))
		await wait(1.5)
		hide_map_ui(s)
		for nm in pb[3].split(","):
			var n: Node = npc_named(nm)
			if n == null or not (n as Node2D).is_visible_in_tree():
				var all := []
				for g in ["npcs", "opponents"]:
					for q in get_tree().get_nodes_in_group(g):
						all.append(str(q.get("npc_name") if g == "npcs" else q.get("opponent_name")))
				print("TRAILER: npc missing ", nm, " have ", all)
				continue
			n.set("move_pattern", "idle")
			var spot := free_spot_by(n)
			player().global_position = (n as Node2D).global_position + spot[0]
			player().set_direction(spot[1])
			snap_camera()
			await wait(0.8)
			hide_map_ui(s)
			var before := _frame
			rec(true)
			await wait(0.12)
			await accept()
			await wait(0.12)
			if not MapManager.message_panel.visible:
				if n.is_in_group("npcs"):
					MapManager._on_player_npc_interact(n)
				else:
					MapManager._on_player_interact(n)
			await wait(hold)
			rec(false)
			print("TRAILER: npc ", nm, " frames ", before, "-", _frame, " msg=", MapManager.message_panel.visible)
			for _i in 12:
				if not MapManager.message_panel.visible and player().can_move:
					break
				await key(KEY_ESCAPE)
				await wait(0.35)
			if MatchTransition.is_active() or get_tree().current_scene != s:
				print("TRAILER: left the map, stopping")
				await done()
				return
	await done()


# ============================================================
# 4) MATCH STARTS — talk, Yes, the zoom, VS, decks, the deal
# ============================================================
## --matches="Opponent Name|player_sleeve|opp_sleeve;..."  (map Celeste_Harbour, afternoon)
func shot_deals() -> void:
	stock_slot()
	equip_deck("Fire Fight", FIRE_FIGHT)
	var map := str(_args.get("map", "Celeste_Harbour"))
	for m in str(_args.get("matches", "")).split(";"):
		var b := m.split("|")
		write_current_data({"deck": "Fire Fight", "sleeve": b[1]})
		var s := await load_spot(map, Vector2(1400, 1100), float(_args.get("hour", "13")), "down", int(_args.get("date", "5")))
		await wait(1.5)
		var opp: Node = npc_named(b[0])
		if opp == null:
			printerr("TRAILER: no opponent ", b[0])
			continue
		opp.set("move_pattern", "idle")
		opp.set("sleeve", b[2])
		var spot := free_spot_by(opp)
		player().global_position = opp.global_position + spot[0]
		player().set_direction(spot[1])
		snap_camera()
		await wait(1.2)
		hide_map_ui(s)
		await accept()
		await wait(0.1)
		if not MapManager.message_panel.visible:
			MapManager._on_player_interact(opp)
		var guard := 0
		while not MatchTransition.is_active() and guard < 25:
			await wait(0.6)
			if not MatchTransition.is_active():
				if MapManager.message_panel.visible and MapManager.message_panel.is_choice_mode():
					print("TRAILER: Yes at frame ", _frame)
					rec(true)
				await accept()
			guard += 1
		rec(true)
		guard = 0
		while MatchTransition.is_active() and guard < 600:
			await wait(0.1)
			guard += 1
		await wait(0.6)
		rec(false)
		print("TRAILER: deal done ", m, " frame ", _frame)
	await done()


# ============================================================
# 6b) WIN SCREENS — the outro for several real opponents, rewards on screen
# ============================================================
const OUTRO_SCENE := "res://Scenes/Main_Match_Gameplay_Scenes/Match_End_Outro_Scene.tscn"

## Point the outro at a real opponent the player has never beaten (first-win rewards).
func setup_win(opp: String, map: String) -> void:
	GameState.battle_result = "win"
	GameState.test_match_mode = false
	GameState.autotest = null
	GameState.current_opponent_name = opp
	GameState.current_opponent_map = map
	GameState.clear_match_series()
	GameState.forced_opponent_overrides = {}
	GameState.last_match_prizes_taken = 6
	GameState.last_match_prize_total = 6
	GameState.last_match_turns = 7 + int(id_hash01(opp, 77) * 9.0)
	var beaten: Array = GameState.progress.get("opponents_beaten", [])
	beaten.erase(opp)
	GameState.progress["opponents_beaten"] = beaten
	GameState.last_battled_opponent_entry = CharacterSchedule.find_opponent(map, opp,
		GameState.get_date(), GameState.get_time(), MapManager.evaluate_condition)


## --opps="Name@Map;..."  --hold=1.0 (after the rows are in)
func shot_outros() -> void:
	stock_slot()
	for e in str(_args.get("opps", "")).split(";"):
		var b := e.split("@")
		story_at_hour(int(_args.get("date", "6")), 14.0)
		setup_win(b[0], b[1])
		var s := await go(OUTRO_SCENE, 0.0)
		rec(true)
		var before := _frame
		var guard := 0
		while s.get("_in_skippable_anim") != false or guard < 10:
			await get_tree().process_frame
			guard += 1
			if guard > 900:
				break
		await wait(float(_args.get("hold", "1.0")))
		rec(false)
		print("TRAILER: outro ", b[0], " frames ", before, "-", _frame, " rows ", s.get("reward_rows").size())
	await done()


# ============================================================
# 5/6) STAGED DUELS — a real match switched onto a staged board, played by hand
# ============================================================
# mon: [uid, energies, damage]. Actions: "evolve:<hand uid>", "energy:<hand uid>",
# "bench:<hand uid>", "attack:<n>" (nth attack row), "wait:<s>".
const F_E := "base1-98"
const W_E := "base1-102"
const G_E := "base1-99"
const L_E := "base1-100"
const FI_E := "base1-97"
const DUELS := {
	"machamp": {
		"p_active": ["base1-34", [FI_E, FI_E, FI_E], 50],
		"p_bench": [["base1-7", [FI_E], 10], ["base1-56", [FI_E, FI_E], 30], ["base1-52", [], 0]],
		"o_active": ["base1-2", [W_E, W_E, W_E, W_E], 0],
		"o_bench": [["base1-13", [W_E, W_E], 30], ["base3-10", [W_E], 0], ["base1-63", [], 10]],
		"p_hand": ["base1-8", FI_E, "base1-94", "base1-91"],
		"o_hand": [],
		"p_prizes": 3, "o_prizes": 3,
		"actions": ["evolve:base1-8", "energy:" + FI_E, "attack:0"],
	},
	"charizard": {
		"p_active": ["base1-24", [F_E, F_E, F_E], 30],
		"p_bench": [["base1-46", [F_E], 0], ["base1-12", [F_E, F_E], 20]],
		"o_active": ["base1-20", [L_E], 30],
		"o_bench": [["base3-11", [L_E, L_E, L_E, L_E], 0], ["base1-58", [L_E], 0], ["base1-14", [L_E, L_E], 10]],
		"p_hand": ["base1-4", F_E, "base1-80", "base1-91"],
		"o_hand": ["base1-91"],
		"p_prizes": 4, "o_prizes": 3,
		"actions": ["evolve:base1-4", "energy:" + F_E, "attack:0"],
	},
	"win": {
		"p_active": ["base1-15", [G_E, G_E, G_E], 30],
		"p_bench": [["base1-44", [G_E], 0], ["base1-30", [G_E, G_E], 20]],
		"o_active": ["base1-36", [F_E, F_E, F_E], 40],
		"o_bench": [["base1-23", [F_E], 0], ["base1-46", [], 10]],
		"p_hand": [G_E, "base1-94", "base1-91"],
		"o_hand": ["base1-91", F_E],
		"p_prizes": 1, "o_prizes": 2,
		"actions": ["energy:" + G_E, "attack:0"],
	},
}


func _stage_duel(m: Node, d: Dictionary) -> void:
	for side in ["player_", "opponent_"]:
		var disc: Array = m.get(side + "discard_pile")
		if m.get(side + "active_pokemon") != null:
			disc.append(m.get(side + "active_pokemon"))
		disc.append_array(m.get(side + "bench"))
		var prizes: Array = m.get(side + "prize_cards")
		var keep := int(d["p_prizes"] if side == "player_" else d["o_prizes"])
		while prizes.size() > keep:
			disc.append(prizes.pop_back())
		for k in disc:
			k.current_location = "discard"
	var pa: Array = d["p_active"]
	m.player_active_pokemon = _staged_mon(m, pa[0], pa[1], pa[2], "active")
	m.player_bench = []
	for b in d["p_bench"]:
		m.player_bench.append(_staged_mon(m, b[0], b[1], b[2], "bench"))
	var oa: Array = d["o_active"]
	m.opponent_active_pokemon = _staged_mon(m, oa[0], oa[1], oa[2], "active")
	m.opponent_bench = []
	for b in d["o_bench"]:
		m.opponent_bench.append(_staged_mon(m, b[0], b[1], b[2], "bench"))
	m.player_hand = _staged_cards(m, d["p_hand"], "hand")
	m.opponent_hand = _staged_cards(m, d["o_hand"], "hand")
	for o in [false, true]:
		m.display_pokemon(o)
		m.display_active_pokemon_energies(o)
		m.display_prize_cards(o)
		m.update_discard_pile_display(o)
		m.update_deck_icon(o)
		m.refresh_pokemon_hp_display(m.opponent_active_pokemon if o else m.player_active_pokemon, o)
	m.refresh_both_hands()
	m.refresh_board_labels()
	if m.cpu_ai != null and m.cpu_ai.has_method("invalidate_cpu_evaluation"):
		m.cpu_ai.invalidate_cpu_evaluation()


## A visible "click" whose effect is a direct call (synthetic clicks don't reach some match overlays).
func _tap(pos: Vector2, fn: Callable) -> void:
	await move_mouse(pos, 0.3)
	if _cursor != null:
		_cursor.scale = Vector2(0.85, 0.85)
	fn.call()
	await wait(0.08)
	if _cursor != null:
		_cursor.scale = Vector2.ONE


## Answer whatever the match asks (prize picks, promotes, messages) the way a person would.
func _answer_prompts(m: Node, pause: float) -> void:
	if m.get("prize_card_selection_active") == true and not m.player_prize_cards.is_empty():
		await wait(pause)
		var prize = m.player_prize_cards[0]
		var node = m.find_card_ui_for_object(prize)
		if node != null and node is Control:
			await _tap((node as Control).get_global_rect().get_center(), func(): m._handle_card_click(prize))
			await wait(pause)
		if m.action_button.visible and not m.action_button.disabled:
			await _tap(m.action_button.get_global_rect().get_center(), func(): m.action_button.emit_signal("pressed"))
		await wait(0.3)
	elif m.card_selection_mode_enabled and not m.shown_selection_pool.is_empty():
		await wait(pause)
		var pool: Array = m.shown_selection_pool.duplicate()
		for i in range(mini(pool.size(), 6)):
			if m.action_button.visible and not m.action_button.disabled:
				break
			var node = m.find_card_ui_for_object(pool[i])
			if node != null and node is Control:
				if m.trainer_discard_selection_active:
					await move_mouse((node as Control).get_global_rect().get_center(), 0.25)
					if _cursor != null:
						_cursor.scale = Vector2(0.85, 0.85)
					if not (pool[i] in m.trainer_discard_selected):
						m._handle_card_click(pool[i])
					await wait(0.08)
					if _cursor != null:
						_cursor.scale = Vector2.ONE
				else:
					await click((node as Control).get_global_rect().get_center(), MOUSE_BUTTON_LEFT, 0.25)
				await wait(pause * 0.6)
		if m.action_button.visible and not m.action_button.disabled:
			if m.trainer_discard_selection_active:
				await move_mouse(m.action_button.get_global_rect().get_center(), 0.3)
				if _cursor != null:
					_cursor.scale = Vector2(0.85, 0.85)
				m.action_button.emit_signal("pressed")
				await wait(0.08)
				if _cursor != null:
					_cursor.scale = Vector2.ONE
			else:
				await click(m.action_button.get_global_rect().get_center(), MOUSE_BUTTON_LEFT, 0.3)
		await wait(0.3)
	elif m.msgbox_container.visible:
		await wait(0.9)
		if m.msgbox_container.visible:
			await click(Vector2(960, 560), MOUSE_BUTTON_LEFT, 0.3)


## Until the board is the player's again, clicking through messages and picks on the way.
func settle(m: Node, pause: float, cap: float = 15.0) -> void:
	var f0 := Engine.get_process_frames()
	while float(Engine.get_process_frames() - f0) / 30.0 < cap and is_instance_valid(m) 			and not m.hand_drag.board_free() and not m.game_is_over and not m.opponents_turn_active:
		await _answer_prompts(m, pause)
		await wait(0.05)


## --duel=machamp|charizard|win  --pause=0.45  --after=<secs>  --win_opp=Name@Map
func shot_duel() -> void:
	stock_slot()
	GameState.set_animation_speed(_args.get("anim", "medium"), false)
	GameState.set_text_speed(_args.get("text", "medium"), false)
	var pause := float(_args.get("pause", "0.45"))
	var d: Dictionary = DUELS[str(_args.get("duel", "machamp"))]
	var runner = load("res://Scripts/Autotest/Autotest_Runner.gd").new()
	runner.opt_watch = true
	runner.opt_timescale = 1.0
	runner.opt_bot_smart = true
	runner.opt_matches = 1
	runner.replay_run = "gif"
	var opp_data := {"name": str(_args.get("oname", "Ellie")), "deck": "TEST", "sprite": str(_args.get("osprite", "1Ellie_Hoodie")), "music": "",
		"prize_cards": 6, "coin_reward": "", "sleeve": str(_args.get("osleeve", "")), "match_effects": [], "restrictions": {}}
	runner.replay_record = {"player_deck": deck_array(FIRE_FIGHT), "opponent_deck": deck_array(WATER_GRASS),
		"seed": int(_args.get("seed", "7001")), "opponent_data": opp_data}
	write_current_data({"sleeve": str(_args.get("psleeve", "151_ETB"))})
	get_tree().root.add_child(runner)
	runner.opt_seed = int(_args.get("seed", "7001"))
	var m: Node = null
	var bot: Node = null
	while true:
		await get_tree().process_frame
		m = runner.current_main
		bot = runner.current_bot
		if m != null and is_instance_valid(m) and bot != null and int(m.turn_number) >= 3 \
				and not m.opponents_turn_active:
			break
	bot.set_process(false)
	while not bot._board_idle():
		await get_tree().process_frame
	runner.set_process(false)
	GameState.autotest = null
	m.hide_hidden_cards = true
	if _args.has("win_opp"):
		var wb := str(_args["win_opp"]).split("@")
		story_at_hour(6, 14.0)
		setup_win(wb[0], wb[1])
		GameState.battle_result = ""
	_stage_duel(m, d)
	show_cursor(true)
	_motion(Vector2(1500, 620))
	await wait(0.6)
	await wait_board_free(m)
	rec(true)
	await wait(float(_args.get("lead", "0.8")))
	for act in d["actions"]:
		var a := str(act).split(":")
		match a[0]:
			"evolve", "energy":
				var target: Vector2 = m.hand_drag.pokemon_rect(m.player_active_pokemon).get_center()
				await drag(_hand_card_pos(m, a[1]), target, 0.55)
			"bench":
				await drag(_hand_card_pos(m, a[1]), m.hand_drag._bench_slot(m.player_bench.size()).get_center(), 0.55)
			"attack":
				var rows: Array = []
				for b in m._all_buttons_under(m._player_action_panel):
					if String(b.get_meta("row_kind", "")) == "attack":
						rows.append(b)
				if rows.size() > int(a[1]):
					var row: Control = rows[int(a[1])]
					await move_mouse(row.get_global_rect().get_center(), 0.4)
					await wait(pause)
					await click(row.get_global_rect().get_center())
					print("TRAILER: attack clicked at frame ", _frame)
				else:
					printerr("TRAILER: no attack row ", a[1])
			"wait":
				await wait(float(a[1]))
		await wait(pause)
		await settle(m, pause)
		await wait(pause)
	# Then the opponent's reply (or the win): answer prompts until --after seconds pass,
	# the board is ours again, or the match is over.
	var f0 := Engine.get_process_frames()
	var after := float(_args.get("after", "30"))
	var saw_opp := false
	while float(Engine.get_process_frames() - f0) / 30.0 < after and is_instance_valid(m) and not m.game_is_over:
		if m.opponents_turn_active:
			saw_opp = true
		elif saw_opp:
			print("TRAILER: back to the player at frame ", _frame)
			break
		await _answer_prompts(m, pause)
		await wait(0.1)
	if _args.has("win_opp"):
		print("TRAILER: game over at frame ", _frame)
		var guard := 0
		while guard < 600:
			var cs := get_tree().current_scene
			if cs != null and cs.scene_file_path == OUTRO_SCENE and is_instance_valid(m) and m.is_inside_tree() and cs != m:
				m.get_parent().remove_child(m)   # the runner's board would otherwise draw over the outro
			if cs != null and cs.scene_file_path == OUTRO_SCENE and cs.get("_in_skippable_anim") == false and cs.get("click_enabled") == true:
				break
			if is_instance_valid(m) and m.is_inside_tree() and m.msgbox_container.visible:
				await _answer_prompts(m, pause)
			await wait(0.05)
			guard += 1
		print("TRAILER: outro rewards in at frame ", _frame)
	await wait(float(_args.get("tail", "1.0")))
	await done()


# ============================================================
# 7) PACKS — seed scouting
# ============================================================
## Headless-safe: which global seeds give a pack holding `want` (comma ids) for --set.
func shot_packseeds() -> void:
	stock_slot()
	var set_id := str(_args.get("set", "base1"))
	var want := str(_args.get("want", "")).split(",", false)
	var found := 0
	for i in int(_args.get("n", "3000")):
		GameState.progress["packs_opened_total"] = 5
		GameState.progress["packs_opened_standard"] = 5
		seed(i)
		var cards: Array = PackOpeningManager._generate_pack_cards(set_id)
		var holo := ""
		for c in cards:
			if str(c.get("rarity", "")).contains("Holo"):
				holo = str(c.get("id")) + " " + str(c.get("name"))
		var hit := want.is_empty() and holo != ""
		for c in cards:
			if str(c.get("id")) in want:
				hit = true
		if hit:
			print("TRAILER: seed ", i, " holo=", holo, " ids=", cards.map(func(c): return c.get("id")))
			found += 1
			if found >= int(_args.get("max", "5")):
				break
	get_tree().quit()


## Owned counts for a whole set: `count_for.call(card_id, index) -> int`.
func set_owned_pattern(set_id: String, count_for: Callable) -> void:
	var path := GameState.OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json"
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		printerr("TRAILER: no owned file for ", set_id)
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	var i := 0
	for entry in data["owned_cards"]:
		entry["owned"] = int(count_for.call(str(entry["card_id"]), i))
		i += 1
	data["set_unlocked"] = true
	var wf := FileAccess.open(path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(data, "\t"))
	wf.close()
	GameState.invalidate_set_unlocks()


## A stable pseudo-random number 0..1 for a card id (so re-runs own the same cards).
func id_hash01(id: String, salt: int = 0) -> float:
	return float((id + str(salt)).hash() & 0xFFFF) / 65535.0


# ============================================================
# 7) PACKS — buy and open, then summary rows from other sets
# ============================================================
## --packs="shop:set:pick:seed:skip;..."  half of each set owned, the rest NEW.
func shot_packs() -> void:
	stock_slot()
	for e in str(_args.get("packs", "card_mart:base1:1:153:0")).split(";"):
		var b := e.split(":")
		var shop := b[0]
		var set_id := b[1]
		var skip := b[4] == "1"
		var sd := int(b[3])
		# Which cards that seed gives, so none of its holo is owned and about half the rest are.
		GameState.progress["packs_opened_total"] = 5
		GameState.progress["packs_opened_standard"] = 5
		seed(sd)
		var preview: Array = PackOpeningManager._generate_pack_cards(set_id)
		var pack_ids := {}
		var k := 0
		for c in preview:
			pack_ids[str(c.get("id"))] = k
			k += 1
		set_owned_pattern(set_id, func(id: String, _i: int) -> int:
			if pack_ids.has(id):
				var holo := false
				for c in preview:
					if str(c.get("id")) == id and str(c.get("rarity", "")).contains("Holo"):
						holo = true
				return 0 if holo else (1 if int(pack_ids[id]) % 2 == 0 else 0)
			return 1 if id_hash01(id) < 0.5 else 0)
		GameState.progress["packs_opened_total"] = 5
		GameState.progress["packs_opened_standard"] = 5
		GameState.save_progress()
		GameState.set_reduce_motion("where_possible" if skip else "off", false)
		write_current_data({"last_pack_loaded": set_id})
		GameState.current_shop_id = shop
		rec(false)
		var s := await go("res://Scenes/Main_Menu_Scenes/Pack_Purchase.tscn", 0.2)
		await wait(1.2)
		var packs: Array = []
		for c in s.pack_hbox.get_children():
			if c is Control and c.visible:
				packs.append(c)
		# Browse to the set (the shop opens on the remembered one).
		var guard := 0
		while str(s.unlocked_packs[s.current_pack_idx]) != set_id and guard < 6:
			s._on_next_set()
			await wait(0.4)
			guard += 1
		packs.clear()
		for c in s.pack_hbox.get_children():
			if c is Control and c.visible:
				packs.append(c)
		var target: Control = packs[min(int(b[2]), packs.size() - 1)]
		var tr := find_first(target, "TextureRect") as Control
		var before := _frame
		if not skip:
			show_cursor()
			_motion(Vector2(960, 900))
			rec(true)
			await wait(0.3)
			await click_node(tr if tr != null else target, 0.25)
			await move_mouse(s.buy_button.get_global_rect().get_center(), 0.2)
			seed(sd)
			GameState.progress["packs_opened_total"] = 5
			GameState.progress["packs_opened_standard"] = 5
			await click(s.buy_button.get_global_rect().get_center())
		else:
			await click_node(tr if tr != null else target)
			seed(sd)
			GameState.progress["packs_opened_total"] = 5
			GameState.progress["packs_opened_standard"] = 5
			await click(s.buy_button.get_global_rect().get_center())
		show_cursor(false)
		var pom = PackOpeningManager
		guard = 0
		while not pom.is_active() and guard < 200:
			await get_tree().process_frame
			guard += 1
		guard = 0
		while pom.is_active() and guard < 3000:
			guard += 1
			if pom._showing_summary:
				if skip:
					await wait(0.3)
					rec(true)
					await wait(float(_args.get("row_hold", "0.8")))
				else:
					await wait(float(_args.get("summary_hold", "2.0")))
				rec(false)
				print("TRAILER: pack ", e, " frames ", before, "-", _frame, " got ", pom._pack_cards.map(func(c): return c.get("id")))
				await click(Vector2(960, 540))
				await wait(0.3)
				break
			elif pom._waiting_for_advance:
				await wait(float(_args.get("reveal_gap", "0.3")))
				await click(Vector2(960, 540))
			else:
				await get_tree().process_frame
		await wait(0.5)
	GameState.set_reduce_motion("off", false)
	await done()


# ============================================================
# 8) GIFTS — old Gym Leaders handing over their cards
# ============================================================
## --passes="Map@date@hour@Name,Name|..."  --gap=1.0 (seconds per line)
func shot_gifts() -> void:
	stock_slot()
	GameState.set_text_speed(_args.get("text", "fast"), false)
	for pass_ in str(_args.get("passes", "Celeste_Harbour@5@11@Misty,Erika,Lt Surge|Celeste_Harbour@5@17@Brock")).split("|"):
		var pb := pass_.split("@")
		var names := pb[3].split(",")
		for nm in names:
			var met: Array = GameState.progress.get("npc_interactions", [])
			met.erase(nm)
			GameState.progress["npc_interactions"] = met
			var got: Array = GameState.progress.get("gifts_received", [])
			got.erase(nm)
			GameState.progress["gifts_received"] = got
		GameState.save_progress()
		var s := await load_spot(pb[0], Vector2(1400, 1100), float(pb[2]), "down", int(pb[1]))
		# story_at_hour rebuilt progress: clear the meetings again after it.
		for nm in names:
			var met2: Array = GameState.progress.get("npc_interactions", [])
			met2.erase(nm)
			var got2: Array = GameState.progress.get("gifts_received", [])
			got2.erase(nm)
		await wait(1.5)
		for nm in names:
			var n: Node = npc_named(nm)
			if n == null:
				print("TRAILER: gift npc missing ", nm)
				continue
			n.set("move_pattern", "idle")
			var spot := free_spot_by(n)
			player().global_position = (n as Node2D).global_position + spot[0]
			player().set_direction(spot[1])
			snap_camera()
			await wait(0.8)
			var before := _frame
			rec(true)
			await wait(0.15)
			await accept()
			await wait(0.1)
			if not MapManager.message_panel.visible:
				MapManager._on_player_npc_interact(n)
			var guard := 0
			while guard < 40:
				await wait(float(_args.get("gap", "1.0")))
				if player().can_move and not MapManager.message_panel.visible:
					break
				await accept()
				guard += 1
			await wait(0.3)
			rec(false)
			print("TRAILER: gift ", nm, " frames ", before, "-", _frame)
	await done()


# ============================================================
# 9) ELDERS — sit across the table, hear them out, Yes, the VS screen
# ============================================================
## --elder="Card Elder Hamish" --front=399,83.5 --date=6 --hour=10 --hold=1.0 --after=3.5
func shot_elder() -> void:
	stock_slot()
	equip_deck("Fire Fight", FIRE_FIGHT)
	GameState.set_text_speed(_args.get("text", "fast"), false)
	var fr := str(_args.get("front", "399,83.5")).split(",")
	var front := Vector2(float(fr[0]), float(fr[1]))
	var s := await load_spot("TownHall", front, float(_args.get("hour", "10")), "up", int(_args.get("date", "6")))
	await wait(1.0)
	var elder: Node = npc_named(str(_args.get("elder", "Card Elder Hamish")))
	if elder == null:
		printerr("TRAILER: no elder")
		await done()
		return
	# Anyone sat in the challenger's chair moves out of the way.
	for g in ["npcs", "opponents"]:
		for q in get_tree().get_nodes_in_group(g):
			if q != elder and q is Node2D and (q as Node2D).global_position.distance_to(elder.global_position + Vector2(0, 38)) < 30.0:
				(q as Node2D).visible = false
				(q as Node2D).global_position += Vector2(0, 5000)
	player().global_position = elder.global_position + Vector2(0, 38)
	player().set_direction("up")
	snap_camera()
	await wait(1.2)
	rec(true)
	await wait(0.3)
	await accept()
	await wait(0.1)
	if not MapManager.message_panel.visible:
		MapManager._on_player_interact(elder)
	# The whole line on screen, then a beat.
	var guard := 0
	while MapManager.message_panel.visible and MapManager.message_panel.is_typing() and guard < 300:
		await get_tree().process_frame
		guard += 1
	await wait(float(_args.get("hold", "1.0")))
	guard = 0
	while not MatchTransition.is_active() and guard < 20:
		await accept()
		await wait(0.5)
		guard += 1
	print("TRAILER: elder transition at frame ", _frame)
	await wait(float(_args.get("after", "3.5")))
	await done()


## Walk (held keys) to `target`: across first, then up/down. Stops on arrival or when stuck.
func walk_to(target: Vector2, cap: float = 6.0, x_first := true) -> void:
	var p: Node2D = player()
	for axis in ([0, 1] if x_first else [1, 0]):
		var t := 0.0
		var last := p.global_position
		var stuck := 0.0
		while t < cap:
			var d: float = target[axis] - p.global_position[axis]
			if absf(d) < 3.0:
				break
			var dir := ("right" if d > 0 else "left") if axis == 0 else ("down" if d > 0 else "up")
			for other in ["left", "right", "up", "down"]:
				if other != dir:
					Input.action_release("ui_" + other)
			Input.action_press("ui_" + dir)
			await get_tree().process_frame
			t += get_process_delta_time()
			if p.global_position.distance_to(last) < 0.2:
				stuck += get_process_delta_time()
				if stuck > 0.4:
					break
			else:
				stuck = 0.0
			last = p.global_position
		for k in ["left", "right", "up", "down"]:
			Input.action_release("ui_" + k)
		await get_tree().process_frame


# ============================================================
# 10) GYM HERO CHALLENGE — in through the door, look around, sit down opposite Brock
# ============================================================
func shot_gymwalk() -> void:
	stock_slot()
	story_at_hour(int(_args.get("date", "13")), float(_args.get("hour", "10")))
	GameState.entering_from = "Gym_Challenge_Reception"
	GameState.save_progress()
	var s := await go("res://Scenes/Map_Scenes/Gym_Challenge_Hall.tscn", 2.0)
	var brock: Node = npc_named("Gym Challenge Brock")
	print("TRAILER: player at ", player().global_position, " brock at ", brock.global_position if brock else null)
	rec(true)
	await wait(0.3)
	await walk("up", float(_args.get("up", "0.9")))
	await wait(0.15)
	player().set_direction("left")
	await wait(0.4)
	player().set_direction("right")
	await wait(0.4)
	player().set_direction("up")
	await wait(0.15)
	if brock != null:
		var seat: Vector2 = (brock as Node2D).global_position + Vector2(0, float(_args.get("seat_dy", "44")))
		await walk_to(Vector2(player().global_position.x, seat.y + float(_args.get("lane", "64"))), 3.0, false)
		await walk_to(seat, 4.0, true)
		player().set_direction("up")
	print("TRAILER: seated at ", player().global_position, " frame ", _frame)
	await wait(float(_args.get("tail", "0.8")))
	await done()


# ============================================================
# 11) COLLECTION — Base to Gym Challenge, most cards owned 1-4 times
# ============================================================
const TRAILER_SETS := ["base1", "base2", "base3", "base5", "basep", "gym1", "gym2"]

func trailer_collection() -> void:
	var dir := DirAccess.open(GameState.OWNED_CARDS_FOLDER)
	for f in dir.get_files():
		if not f.ends_with("_player_owned_cards.json"):
			continue
		var set_id := f.trim_suffix("_player_owned_cards.json")
		if set_id in TRAILER_SETS:
			continue
		var path := GameState.OWNED_CARDS_FOLDER + f
		var rf := FileAccess.open(path, FileAccess.READ)
		var data = JSON.parse_string(rf.get_as_text())
		rf.close()
		if not data is Dictionary or not data.has("owned_cards"):
			continue
		for entry in data["owned_cards"]:
			entry["owned"] = 0
		data["set_unlocked"] = false
		var wf := FileAccess.open(path, FileAccess.WRITE)
		wf.store_string(JSON.stringify(data, "\t"))
		wf.close()
	for set_id in TRAILER_SETS:
		if set_id == "basep":
			set_owned_pattern(set_id, func(id: String, i: int) -> int:
				return (1 if id_hash01(id, 7) < 0.45 else 0) if i < 20 else 0)
		else:
			set_owned_pattern(set_id, func(id: String, _i: int) -> int:
				var h := id_hash01(id, 3)
				if h < 0.1:
					return 0
				return 1 + int(id_hash01(id, 5) * 3.999))
	GameState.progress["packs_unlocked"] = TRAILER_SETS.duplicate()
	GameState.save_progress()
	GameState.invalidate_set_unlocks()


## --gap=0.6 per set
func shot_collection() -> void:
	stock_slot()
	trailer_collection()
	write_current_data({"last_set_loaded": "base1"})
	var s := await go("res://Scenes/Main_Menu_Scenes/Deck_Build_And_Card_View_Scene.tscn", 0.2)
	await wait_loaded(s, 2.0)
	show_cursor()
	_motion(s.next_btn.get_global_rect().get_center() + Vector2(-90, 50))
	rec(true)
	await wait(0.4)
	await move_mouse(s.next_btn.get_global_rect().get_center(), 0.2)
	for page in TRAILER_SETS.size() - 1:
		await wait(float(_args.get("gap", "0.6")))
		await click(s.next_btn.get_global_rect().get_center())
		print("TRAILER: set ", page + 1, " at frame ", _frame)
	await wait(float(_args.get("gap", "0.6")) + 0.3)
	await done()


# ============================================================
# 12/13) BUG FRIEND — offer food to a Caterpie in a tree, run through the forest with it,
# then it evolves.
# ============================================================
## --date=6 --hour=15 --species=010_Caterpie --near=1193,993 --dy=40 --gap=1.1
## --path="right:1.2,down:0.4,right:1.0" (run legs, Shift held) --evolve=1
func shot_bugfriend() -> void:
	stock_slot()
	var species := str(_args.get("species", "010_Caterpie"))
	var food := ""
	for f in FollowingPokemon.food_names():
		if FollowingPokemon.likes(species, str(f)):
			food = str(f)
			break
	if food == "":
		food = FollowingPokemon.SUPER_FOOD
	GameState.add_food(food, 3)
	FollowingPokemon.forced_roll = 0.0
	var nr := str(_args.get("near", "1193,993")).split(",")
	var near := Vector2(float(nr[0]), float(nr[1]))
	var s: Node = null
	var best: Node2D = null
	var seen := {}
	for attempt in int(_args.get("tries", "25")):
		seed(int(_args.get("seed", "500")) + attempt)
		s = await load_spot("Verdant_Forest", near + Vector2(0, 80), float(_args.get("hour", "15")), "up",
			int(_args.get("date", "6")))
		await wait(1.0)
		var bd := float(_args.get("radius", "500"))
		for p in get_tree().get_nodes_in_group(OverworldPokemon.ALL_GROUP):
			if not p is Node2D:
				continue
			seen[str(p.get("species"))] = true
			if str(p.get("species")) == species:
				var dd: float = (p as Node2D).global_position.distance_to(near)
				if dd < bd:
					bd = dd
					best = p
		if best != null:
			print("TRAILER: found on attempt ", attempt, " seed ", int(_args.get("seed", "500")) + attempt)
			break
	if best == null:
		printerr("TRAILER: no ", species, " on the map; have ", seen.keys())
		await done()
		return
	print("TRAILER: ", species, " at ", best.global_position, " food ", food)
	player().global_position = best.global_position + Vector2(float(_args.get("dx", "0")), float(_args.get("dy", "40")))
	player().set_direction("up")
	snap_camera()
	hide_map_ui(s)
	await wait(1.0)
	show_cursor(false)
	rec(true)
	await wait(0.5)
	await accept()
	await wait(0.1)
	if not MapManager.message_panel.visible:
		# Tree bugs have no talk area: open the same "Offer it some?" box the talk path does.
		var mon := best
		MapManager.current_pokemon = mon
		MapManager._face_player_toward_actor(mon)
		SoundManagerScript.play_cry(species, SoundManagerScript.INTERACT_CRY_PITCH, true)
		MapManager.show_interactable_confirm("%s\nIt's sniffing at your %s. Offer it some?" % [mon.cry_text(), food],
			func(): MapManager._offer_food_to_pokemon(mon, food))
	var gap := float(_args.get("gap", "1.1"))
	var guard := 0
	while guard < 30 and (MapManager.message_panel.visible or not player().can_move):
		await wait(gap)
		if MapManager.message_panel.visible and not MapManager.message_panel.is_typing():
			await accept()
		guard += 1
	print("TRAILER: follower now ", GameState.get_follower(), " at frame ", _frame)
	await wait(0.4)
	if _args.has("run_from"):
		# Cut to the run: off camera, move to an open lawn (the follower snaps along).
		rec(false)
		var rf := str(_args["run_from"]).split(",")
		player().global_position = Vector2(float(rf[0]), float(rf[1]))
		player().set_direction(str(_args.get("run_face", "right")))
		snap_camera()
		await wait(0.8)
		print("TRAILER: run cut at frame ", _frame)
		rec(true)
		await wait(0.2)
	# The run, Shift held.
	var shift := InputEventKey.new()
	shift.keycode = KEY_SHIFT
	shift.physical_keycode = KEY_SHIFT
	shift.pressed = true
	Input.parse_input_event(shift)
	for leg in str(_args.get("path", "right:1.2,down:0.4,right:1.0")).split(","):
		var bits := leg.split(":")
		await walk(bits[0], float(bits[1]))
	var up := shift.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	print("TRAILER: run ends at frame ", _frame, " pos ", player().global_position)
	await wait(0.5)
	if _args.get("evolve", "1") == "1":
		var f := GameState.get_follower()
		var evos := PokemonEvolution.evolutions_of(f)
		if not evos.is_empty() and PokemonEvolution.queue(f, str(evos[0])):
			print("TRAILER: evolve starts at frame ", _frame)
			PokemonEvolution.run_pending(player().get_parent())
			await wait(0.5)
			guard = 0
			while (PokemonEvolution.is_playing() or PokemonEvolution._running or MapManager.message_panel.visible) and guard < 400:
				if MapManager.message_panel.visible and not MapManager.message_panel.is_typing():
					await wait(float(_args.get("msg_hold", "1.4")))
					await accept()
				await wait(0.1)
				guard += 1
	print("TRAILER: done at frame ", _frame)
	await wait(float(_args.get("tail", "1.0")))
	await done()


# ============================================================
# 14) DECK VIEWER MONTAGE — the "view deck" screen for many decks, each held a beat
# ============================================================
## --decks="Haymaker,Rain Dance,..." --hold=0.4
func shot_decks() -> void:
	stock_slot()
	trailer_collection()
	var s := await go("res://Scenes/Main_Menu_Scenes/Deck_Build_And_Card_View_Scene.tscn", 0.3)
	await wait_loaded(s)
	await wait(1.0)
	var folder: String = s.OPPONENT_DECKS_FOLDER
	for dn in str(_args.get("decks", "Haymaker")).split(","):
		if s.deck_viewer_active:
			s._close_deck_viewer()
			await wait(0.1)
		s._load_deck(dn.strip_edges(), folder)
		if s.has_method("_refresh_deck_display"):
			s._refresh_deck_display()
		s._on_view_deck_pressed()
		var guard := 0
		while s.get("_viewer_building") == true and guard < 120:
			await get_tree().process_frame
			guard += 1
		await wait(float(_args.get("settle", "0.25")))
		var before := _frame
		rec(true)
		await wait(float(_args.get("hold", "0.4")))
		rec(false)
		print("TRAILER: deck ", dn, " frames ", before, "-", _frame)
	await done()


# ============================================================
# 15) FISHING — cast, bite, a short fight, landed, off to FISH for Fish Coins
# ============================================================
## --at=-841,2733 --face=down --date=6 --hour=10 --fight=1.6 --msg_hold=1.4 --seed=11
func shot_fishing() -> void:
	stock_slot()
	GameState.add_item_to_collection("Good_Rod")
	GameState.add_item_to_collection("Celeste_Harbour_Fishing_Permit")
	GameState.progress["foods"] = {}
	FollowingPokemon.forced_roll = 1000.0
	seed(int(_args.get("seed", "11")))
	var at := str(_args.get("at", "-841,2733")).split(",")
	var face := str(_args.get("face", "down"))
	var s := await load_spot(str(_args.get("map", "Celeste_Harbour")), Vector2(float(at[0]), float(at[1])),
		float(_args.get("hour", "10")), face, int(_args.get("date", "6")))
	await wait(1.5)
	for g in ["npcs", "opponents"]:
		for q in get_tree().get_nodes_in_group(g):
			if q is Node2D and (q as Node2D).global_position.distance_to(player().global_position) < float(_args.get("clear", "90")):
				(q as Node2D).visible = false
				(q as Node2D).global_position += Vector2(0, 5000)
	await wait(0.3)
	hide_map_ui(s)
	show_cursor(false)
	rec(true)
	await wait(0.4)
	await accept()
	await wait(0.2)
	if MapManager.get("_fishing") == null or not is_instance_valid(MapManager.get("_fishing")):
		print("TRAILER: Space did not cast, starting directly")
		MapManager.start_fishing(face)
	var fm: Node = MapManager.get("_fishing")
	var fight_t := 0.0
	var landed := false
	var guard := 0
	while guard < 3000:
		await get_tree().process_frame
		guard += 1
		if fm == null or not is_instance_valid(fm):
			break
		var st := int(fm.get("_state"))
		match st:
			FishingMinigame.State.BITE:
				await wait(float(_args.get("strike", "0.2")))
				await accept()
				print("TRAILER: hooked at frame ", _frame)
			FishingMinigame.State.FIGHT:
				fight_t += get_process_delta_time()
				if fight_t > float(_args.get("fight", "1.6")) and not landed:
					landed = true
					print("TRAILER: landed at frame ", _frame)
					fm.call("_debug_instant_catch")
			FishingMinigame.State.DONE:
				break
		if MapManager.message_panel.visible and not MapManager.message_panel.is_typing():
			print("TRAILER: message at frame ", _frame)
			await wait(float(_args.get("msg_hold", "1.4")))
			await accept()
	print("TRAILER: fishing over at frame ", _frame)
	await wait(float(_args.get("tail", "1.2")))
	await done()


# ============================================================
# 16) CUSTOMISATION — coins / costumes / sleeves, about 70% collected, scrolled
# ============================================================
## --which=coins|costumes|sleeves --own=0.7 --step=200 --hold=0.28 --steps=7
func shot_cosmetics() -> void:
	stock_slot()
	var keep_always := ["Charizard Red.png", "1hilbert.png", "151_ETB", "Charizard Red"]
	for key in ["coins", "costumes", "sleeves"]:
		var arr: Array = GameState.progress.get(key, [])
		var kept: Array = []
		for e in arr:
			if str(e) in keep_always or id_hash01(str(e), 9) < float(_args.get("own", "0.7")):
				kept.append(e)
		GameState.progress[key] = kept
		print("TRAILER: ", key, " ", kept.size(), "/", arr.size())
	GameState.save_progress()
	var scenes := {
		"coins": "res://Scenes/Main_Menu_Scenes/Coin_Case_Scene.tscn",
		"costumes": "res://Scenes/Main_Menu_Scenes/Costume_Scene.tscn",
		"sleeves": "res://Scenes/Main_Menu_Scenes/Sleeves_Scene.tscn",
	}
	var s := await go(scenes[str(_args.get("which", "coins"))], 0.2)
	await wait_loaded(s)
	await wait(0.6)
	var sc := find_first(s, "ScrollContainer") as ScrollContainer
	show_cursor(true)
	_motion(Vector2(1500, 700))
	rec(true)
	await wait(0.3)
	if sc != null:
		await wheel_scroll(sc, int(_args.get("step", "200")), float(_args.get("hold", "0.28")), int(_args.get("steps", "7")))
	await wait(float(_args.get("tail", "0.3")))
	await done()


# ============================================================
# 17) CUTSCENES — any debug-menu cutscene, its lines read at a human pace
# ============================================================
## --id=cafe_with_olly --secs=9 --gap=1.6 --lead=0.0
func shot_cutscene() -> void:
	stock_slot()
	GameState.set_text_speed(_args.get("text", "medium"), false)
	DebugCutscenes.launch(str(_args.get("id", "cafe_with_olly")))
	await wait(float(_args.get("lead", "0.0")))
	rec(true)
	var t := 0.0
	var secs := float(_args.get("secs", "9"))
	var gap := float(_args.get("gap", "1.6"))
	var since := 0.0
	while t < secs:
		await wait(0.1)
		t += 0.1
		var mp = MapManager.message_panel
		if mp != null and is_instance_valid(mp) and mp.visible and not mp.is_typing():
			since += 0.1
			if since >= gap:
				await accept()
				since = 0.0
		else:
			since = 0.0
	await done()


# ============================================================
# 18) TITLE — the finished title, cards (Base to Gym only) already mid-flight,
# "Coming soon" where the press-a-key prompt goes.
# ============================================================
## --secs=7.5 --prefill=14 --seed=3 --text="Coming soon"
func shot_title() -> void:
	stock_slot()
	seed(int(_args.get("seed", "3")))
	GameState.skip_title_intro = true
	var s := await go("res://Scenes/Intro_And_Animation_Scenes/Game_Start_Load_Splash_Scene.tscn", 0.1)
	var guard := 0
	while str(s.get("_state")) != "title" and guard < 600:
		await get_tree().process_frame
		guard += 1
	# Only the sets the trailer is about.
	var kept := PackedStringArray()
	for p in s._card_pool:
		for set_id in TRAILER_SETS:
			if str(p).contains("/" + set_id + "/"):
				kept.append(p)
				break
	s._card_pool = kept
	print("TRAILER: title pool ", kept.size())
	for c in s._drift_layer.get_children():
		c.queue_free()
	await get_tree().process_frame
	# The words under the logo.
	var render_size: int = int(round(s.PROMPT_SIZE * s.PROMPT_SCALE_MAX))
	var box_h: float = render_size * 2.0
	var nl: Label = s._word(str(_args.get("text", "Coming soon")), UITheme.FONT_UI_MEDIUM, render_size, 0.0,
		box_h * 0.5 + render_size * s.CAP_RATIO_UI * 0.5, UITheme.splash_col("tcg"))
	if s._prompt_label != null and is_instance_valid(s._prompt_label):
		s._prompt_label.queue_free()
	s._prompt_vp.add_child(nl)
	s._prompt_label = nl
	s._prompt_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	show_cursor(false)
	await wait(float(_args.get("settle", "1.6")))
	# A screen already full of cards in flight, most of them well on their way.
	for c in s._drift_layer.get_children():
		c.queue_free()
	await get_tree().process_frame
	var w := UIKit.screen_w()
	for i in int(_args.get("prefill", "14")):
		s._spawn_drift_card()
		var n: int = s._drift_layer.get_child_count()
		if n == 0:
			continue
		var card: Control = s._drift_layer.get_child(n - 1)
		var f := randf_range(0.12, 0.92)
		var span: float = w + card.size.x + 40.0
		if float(card.get("speed")) > 0.0:
			card.position.x = -card.size.x - 20.0 + f * span
		else:
			card.position.x = w + 20.0 - f * span
	rec(true)
	await wait(float(_args.get("secs", "7.5")))
	await done()

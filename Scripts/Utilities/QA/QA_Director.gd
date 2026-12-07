extends Node

# ============================================================
# QA DIRECTOR — launches the game straight into one retest scenario
# ============================================================
# The guided retest of Issue_Log rows marked "Untested Fix": Claude launches the game
# into the exact situation a row needs, the user plays it and says pass or fail, and
# Scripts/Utilities/QA/qa.py writes the result to the Issue_Log.
#
#   "C:\Godot\Godot_v4.6.1-stable_win64_console.exe" --path "C:\Pokemon TCG Legacy" \
#       --script Scripts/Utilities/QA/QA_Director_Boot.gd -- --qa=385 --window=1920x1080
#
# (qa.py builds that line for you: `py -3 Scripts/Utilities/QA/qa.py launch 385`.)
#
# Scenarios live in qa_scenarios.json, keyed by issue number. Each has a `setup`:
#   kind "match"     - a real match. The autotester's bot plays the opening at speed, then
#                      lets go on the player's turn `at_turn`; the board is swapped for
#                      the scenario's and a person plays from there.
#   kind "overworld" - a map, at a spot, on a day and time.
#   kind "cutscene"  - one entry of the DEL debug cutscene menu (DebugCutscenes.launch).
#   kind "title"     - the normal title screen.
# Every kind first rebuilds QA_SLOT (all three save slots are test-only, never backed up).
# ============================================================

const SCENARIOS_PATH := "res://Scripts/Utilities/QA/qa_scenarios.json"
const QA_SLOT := 3
const MAPS := "res://Scenes/Map_Scenes/"
const RUNNER := "res://Scripts/Autotest/Autotest_Runner.gd"

## TWEAKABLE: how fast the bot plays the opening before the hand-over (1 = real speed). Animations
## are skipped during it anyway; this speeds up the waits between actions.
const WARMUP_TIMESCALE := 4.0
## The turn number a staged match continues from (3 = past the first-turn rules).
const MIN_TURN := 3
## What the CPU's deck is filled with when a scenario doesn't give one: Wartortle, which it can't
## play without a Squirtle in play, so its draws change nothing.
const CPU_DEAD_CARD := "base1-42"
## TWEAKABLE: the scenario card in the top-left corner.
const CARD_WIDTH := 520.0
const CARD_FONT := 17
const HIDE_KEY := KEY_F9

## The opening both sides play before the board is swapped (any legal decks will do).
const WARMUP_A := {
	"base1-68": 4, "base1-12": 3, "base1-46": 3, "base1-24": 2, "base1-4": 2,
	"base1-52": 2, "base1-34": 1, "base1-8": 1,
	"base1-84": 3, "base1-80": 2, "base1-91": 3, "base1-88": 1, "base1-81": 2, "base1-76": 2,
	"base1-93": 1, "base1-90": 1, "base1-71": 1,
	"base1-96": 3, "base1-98": 13, "base1-97": 10,
}
const WARMUP_B := {
	"base1-63": 3, "base1-42": 2, "base1-2": 2, "base1-44": 3, "base1-30": 2, "base1-15": 1,
	"base1-3": 2, "base3-10": 1, "base2-11": 1,
	"base1-84": 3, "base1-80": 2, "base1-91": 3, "base1-88": 1, "base1-76": 2, "base1-90": 1,
	"base1-81": 1, "base1-93": 1, "base1-71": 1,
	"base1-96": 2, "base5-82": 2, "base5-81": 2, "base5-17": 1, "base1-102": 12, "base1-99": 9,
}

var _args := {}
var _id := ""
var _sc: Dictionary = {}
var _card: CanvasLayer = null
var _cover: ColorRect = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--") and s.contains("="):
			_args[s.substr(2, s.find("=") - 2)] = s.substr(s.find("=") + 1)
	_id = str(_args.get("qa", ""))
	_run.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == HIDE_KEY and _card != null:
		_card.visible = not _card.visible


func _run() -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string(SCENARIOS_PATH))
	if not (all is Dictionary) or not all.has(_id):
		printerr("QA: no scenario '", _id, "' in ", SCENARIOS_PATH)
		get_tree().quit(1)
		return
	_sc = all[_id]
	var setup: Dictionary = _sc.get("setup", {})
	print("QA: scenario #", _id, " - ", _sc.get("title", ""))
	_build_card()
	_prep_slot(setup.get("slot", {}))
	match str(setup.get("kind", "match")):
		"match":
			await _setup_match(setup)
		"overworld":
			await _setup_overworld(setup)
		"cutscene":
			DebugCutscenes.launch(str(setup.get("cutscene", "")))
		"title":
			get_tree().change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
		_:
			printerr("QA: unknown setup kind ", setup.get("kind"))
	print("QA: ready - #", _id)
	# --smoke=1 (Claude's headless self-check of a scenario): report the board, then quit.
	if str(_args.get("smoke", "")) == "1":
		await get_tree().create_timer(2.0).timeout
		_smoke_report()
		get_tree().quit()


func _smoke_report() -> void:
	var cs := get_tree().current_scene
	print("QA SMOKE: scene ", cs.scene_file_path if cs != null else "none")
	var m: Node = null
	for n in get_tree().root.get_children():
		if n.get("current_main") != null:
			m = n.get("current_main")
	if m == null:
		return
	for pre in ["player_", "opponent_"]:
		var act = m.get(pre + "active_pokemon")
		var names: Array = []
		for b in m.get(pre + "bench"):
			names.append(b.metadata.get("name", ""))
		var hand: Array = []
		for h in m.get(pre + "hand"):
			hand.append(h.metadata.get("name", ""))
		print("QA SMOKE: ", pre, "active=", act.metadata.get("name", "") if act != null else "none",
			" energy=", act.attached_energies.size() if act != null else 0,
			" hp=", act.current_hp if act != null else 0,
			" bench=", names, " hand=", hand, " deck=", m.get(pre + "deck").size(),
			" discard=", m.get(pre + "discard_pile").size(), " prizes=", m.get(pre + "prize_cards").size())
	print("QA SMOKE: turn ", m.turn_number, " cpu_turn=", m.opponents_turn_active)


# ============================================================
# SAVE SLOT
# ============================================================

## Rebuilds QA_SLOT. Defaults: a stocked mid-game save (every card, coin, sleeve, costume,
## cash), every story beat done, day 5 afternoon. `fresh: true` = a brand-new game instead.
func _prep_slot(spec: Dictionary) -> void:
	GameState.start_new_game(QA_SLOT)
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


## A mid-game day: every story beat done (no cutscene or phone call can take over).
func _story_state(date: int, time: String) -> void:
	DebugCutscenes._reset_story()
	DebugCutscenes._post_intro(GameState.FAMILIARITY_PLAYED, date, time)
	var p := GameState.progress
	p[CafeBreakfastCutscene.STAGE_KEY] = CafeBreakfastCutscene.STAGE_DONE
	p[TownHallTrioCutscene.STAGE_KEY] = TownHallTrioCutscene.STAGE_DONE
	for f in [CafeBreakfastCutscene.OLLY_GONE_FLAG, CafeBreakfastCutscene.CALL_DONE_FLAG,
			CafeBreakfastCutscene.FISH_CALL_DONE_FLAG, CardMartDuoCutscene.BOUGHT_FLAG,
			CardMartDuoCutscene.BONUS_FLAG, CardMartDuoCutscene.GONE_FLAG,
			GameState.FISH_SHOP_INTRO_FLAG, RegistrationReminders.TRIO_DONE_FLAG,
			RegistrationReminders.FIRST_CALL_FLAG, OllyIntroCutscene.WALK_DONE_KEY]:
		p[f] = true
	var items: Array = p.get("items", [])
	if not items.has(MapManager.TRACKER_ITEM):
		items.append(MapManager.TRACKER_ITEM)
	p["items"] = items
	p["time_points"] = 0
	for f in ["help_cosmetics_seen", "help_deck_builder_seen"]:
		GameState.set_flag(f)


func _write_current_data(extra: Dictionary) -> void:
	var data := {
		"coin": "Charizard Red", "date_of_birth": "27/02", "deck": "", "energy_style": "Base1",
		"last_pack_loaded": "base1", "last_set_loaded": "base1", "name": "Red",
		"sleeve": "151_ETB", "sprite": "1Hilbert",
	}
	data.merge(extra, true)
	var f := FileAccess.open(GameState.PLAYER_CURRENT_DATA_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


# ============================================================
# OVERWORLD
# ============================================================

func _setup_overworld(setup: Dictionary) -> void:
	var path := MAPS + str(setup.get("map", "Celeste_Harbour")) + ".tscn"
	if setup.has("pos"):
		var p: Array = setup["pos"]
		GameState.save_menu_return_state(path, Vector2(float(p[0]), float(p[1])), str(setup.get("facing", "down")))
		GameState.save_progress()
	SceneCache.change_scene(path)
	await get_tree().process_frame


# ============================================================
# MATCH
# ============================================================

func _setup_match(setup: Dictionary) -> void:
	# The opening is played at skip speed behind a cover; the player's own speeds come back at the hand-over.
	var anim_speed: float = GameState.card_match_animation_speed
	var letter_delay: float = GameState.text_letter_delay
	_show_cover(true)
	var runner = load(RUNNER).new()
	runner.opt_watch = false   # = animations at skip speed, text instant (Autotest_Runner._ready)
	runner.opt_timescale = WARMUP_TIMESCALE
	runner.opt_bot_smart = true
	runner.opt_matches = 1
	runner.replay_run = "qa"
	var opp := {"name": "QA Opponent", "deck": "TEST", "sprite": "", "music": "",
		"prize_cards": 6, "coin_reward": "", "sleeve": "", "match_effects": [], "restrictions": {}}
	opp.merge(setup.get("opponent", {}), true)
	runner.replay_record = {"player_deck": _deck_array(WARMUP_A), "opponent_deck": _deck_array(WARMUP_B),
		"seed": int(setup.get("seed", 4242)), "opponent_data": opp}
	# A replay looks for its run's starting coverage; an empty one keeps it quiet.
	DirAccess.make_dir_recursive_absolute("user://autotest/runs/qa")
	var cov := FileAccess.open("user://autotest/runs/qa/coverage_start.json", FileAccess.WRITE)
	cov.store_string("{}")
	cov.close()
	get_tree().root.add_child(runner)
	runner.opt_seed = int(setup.get("seed", 4242))
	var at_turn := int(setup.get("at_turn", 1))
	var m: Node = null
	var bot: Node = null
	# Grab control on the player's turn at a moment the bot is between actions: board idle and no
	# action of its own in flight (it waits a few settled frames before acting, so this is in time).
	while true:
		await get_tree().process_frame
		m = runner.current_main
		bot = runner.current_bot
		if m == null or not is_instance_valid(m) or bot == null or not is_instance_valid(bot):
			continue
		if int(m.turn_number) >= at_turn and not m.opponents_turn_active and not m.game_is_over \
				and bot._board_idle() and not bool(bot.get("_driver_busy")) and not bool(bot.get("_async_busy")):
			break
	bot.set_process(false)
	# From here a person plays: the autotester lets go (Hand_Drag and Board_Nav only take real
	# input without it) and the clock goes back to real time.
	runner.set_process(false)
	runner.handed_over = true   # its stall / time-limit watchdog would otherwise end the match while you're away
	GameState.autotest = null
	Engine.time_scale = 1.0
	GameState.card_match_animation_speed = anim_speed
	GameState.text_letter_delay = letter_delay
	m.hide_hidden_cards = not bool(setup.get("show_cpu_hand", false))
	# Handed over on the first turn that is the player's; the counter jumps on so the first-turns rules
	# (no evolving on turns 1-2, no attack on turn 1) don't apply. `turn` in the setup overrides it.
	m.turn_number = maxi(int(m.turn_number), int(setup.get("turn", MIN_TURN)))
	_stage(m, setup)
	_show_cover(false)
	print("QA: board staged at turn ", m.turn_number)


func _deck_array(d: Dictionary) -> Array:
	var out: Array = []
	for k in d:
		out.append({"id": k, "count": d[k]})
	return out


## "base1-98*3" -> three "base1-98".
func _expand(ids: Array) -> Array:
	var out: Array = []
	for raw in ids:
		var s := str(raw)
		var n := 1
		if s.contains("*"):
			n = int(s.get_slice("*", 1))
			s = s.get_slice("*", 0)
		for _i in n:
			out.append(s)
	return out


func _card_obj(m: Node, uid: String, where: String) -> card_object:
	var k := card_object.new(uid, m.get_card_metadata(uid))
	k.current_hp = k.get_max_hp()
	k.current_location = where
	return k


## {"id", "energy": [...], "damage": n, "status": ["Poisoned", ...]}
func _mon(m: Node, spec, where: String) -> card_object:
	var d: Dictionary = spec if spec is Dictionary else {"id": str(spec)}
	var p := _card_obj(m, str(d["id"]), where)
	p.current_hp = maxi(p.get_max_hp() - int(d.get("damage", 0)), 10)
	p.placed_on_field_this_turn = false
	for e in _expand(d.get("energy", [])):
		var ec := _card_obj(m, e, "attached")
		p.attached_energies.append(ec)
	for s in d.get("status", []):
		match str(s):
			"Poisoned":
				p.is_poisoned = true
				p.poison_damage = 10
			"Toxic":
				p.is_poisoned = true
				p.poison_damage = 20
			"Burned":
				p.is_burned = true
			"Asleep", "Confused", "Paralyzed":
				p.special_condition = str(s)
	return p


func _cards(m: Node, ids: Array, where: String) -> Array:
	var out: Array = []
	for u in _expand(ids):
		out.append(_card_obj(m, u, where))
	return out


## Swaps the live board for the scenario's. Anything a side's spec leaves out keeps what
## the opening dealt (so a scenario can name just the hand, say).
func _stage(m: Node, setup: Dictionary) -> void:
	for side in ["player", "cpu"]:
		if not setup.has(side):
			continue
		var spec: Dictionary = setup[side]
		var pre := "player_" if side == "player" else "opponent_"
		if spec.has("active"):
			m.set(pre + "active_pokemon", _mon(m, spec["active"], "active"))
		if spec.has("bench"):
			var bench: Array = []
			for b in spec["bench"]:
				bench.append(_mon(m, b, "bench"))
			m.set(pre + "bench", bench)
		if spec.has("hand"):
			m.set(pre + "hand", _cards(m, spec["hand"], "hand"))
		if spec.has("deck"):
			m.set(pre + "deck", _cards(m, spec["deck"], "deck"))
		elif side == "cpu":
			# The CPU draws dead cards unless the scenario says otherwise, so its board only changes
			# the way the scenario means it to (no surprise Energy, evolutions or Trainers).
			m.set(pre + "deck", _cards(m, [CPU_DEAD_CARD + "*30"], "deck"))
		# Whatever the opening discarded or took is gone: empty pile, 6 Prizes, unless the spec says.
		m.set(pre + "discard_pile", _cards(m, spec.get("discard", []), "discard"))
		var prizes: Array = m.get(pre + "prize_cards")
		var want := int(spec.get("prizes", 6))
		while prizes.size() > want:
			prizes.pop_back()
		while prizes.size() < want:
			prizes.append(_card_obj(m, "base1-97", "prize"))
	# Nothing used yet this turn, on either side.
	for prop in m.get_property_list():
		var nm := String(prop["name"])
		if (nm.begins_with("player_") or nm.begins_with("opponent_")) and nm.ends_with("_this_turn") \
				and typeof(m.get(nm)) == TYPE_BOOL:
			m.set(nm, false)
	if m.trainer_effects != null:
		m.trainer_effects.player_played_supporter_this_turn = false
		m.trainer_effects.opponent_played_supporter_this_turn = false
	if setup.has("stadium"):
		var st: Dictionary = setup["stadium"]
		var card := _card_obj(m, str(st["id"]), "stadium")
		m.current_stadium_card = card
		m.current_stadium_owner_is_opponent = str(st.get("owner", "cpu")) == "cpu"
		m.stadium_card_container.visible = true   # hidden until a Stadium is first played the normal way
		m.trainer_effects.display_stadium_card()
	for o in [false, true]:
		m.display_pokemon(o)
		m.display_active_pokemon_energies(o)
		m.display_prize_cards(o)
		m.update_discard_pile_display(o)
		m.update_deck_icon(o)
		var act: card_object = m.opponent_active_pokemon if o else m.player_active_pokemon
		if act != null:
			m.refresh_pokemon_hp_display(act, o)
			m.update_status_icons(act, o)
		for b in (m.opponent_bench if o else m.player_bench):
			m.update_status_icons(b, o)
	m.refresh_both_hands()
	m.refresh_board_labels()
	if m.cpu_ai != null and m.cpu_ai.has_method("invalidate_cpu_evaluation"):
		m.cpu_ai.invalidate_cpu_evaluation()


# ============================================================
# THE SCENARIO CARD (top left, F9 hides it)
# ============================================================

func _build_card() -> void:
	_card = CanvasLayer.new()
	_card.layer = 128
	add_child(_card)
	var panel := PanelContainer.new()
	var sb := DebugFormTheme.card_style(12)
	sb.bg_color = Color(DebugFormTheme.FIELD, 0.88)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	box.add_child(_line("Retest #%s  %s" % [_id, _sc.get("title", "")], DebugFormTheme.HEADING, CARD_FONT + 2))
	var steps = _sc.get("do", [])
	if steps is String:
		steps = [steps]
	for i in steps.size():
		box.add_child(_line("%d. %s" % [i + 1, steps[i]], DebugFormTheme.INK, CARD_FONT))
	if _sc.has("look"):
		box.add_child(_line("Look for: " + str(_sc["look"]), DebugFormTheme.SUCCESS, CARD_FONT))
	box.add_child(_line("F9 hides this card", DebugFormTheme.INK_FAINT, CARD_FONT - 3))


## A plain screen over the opening while the bot plays it, so all you see is the staged board.
func _show_cover(on: bool) -> void:
	if on and _cover == null:
		var layer := CanvasLayer.new()
		layer.layer = 127
		add_child(layer)
		_cover = ColorRect.new()
		_cover.color = DebugFormTheme.FIELD
		_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cover.mouse_filter = Control.MOUSE_FILTER_STOP
		layer.add_child(_cover)
		var l := _line("Setting up retest #%s..." % _id, DebugFormTheme.INK_DIM, 28)
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(800, 0)
		l.position = Vector2(-400, -20)
		_cover.add_child(l)
	elif not on and _cover != null:
		_cover.get_parent().queue_free()
		_cover = null


func _line(text: String, colour: Color, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_WIDTH - 24, 0)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

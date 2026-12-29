extends Node

# ============================================================
# GAME STATE - Autoload Singleton
# ============================================================

var current_opponent_name: String = ""

## Runtime only (never saved): was the last overworld map loaded an interior?
var last_map_was_interior: bool = false
## Runtime only: the time of day the player last saw a map in.
var last_seen_time: String = ""
## Where the overworld clock's hand last was, so it can sweep forward to the new time when a
## map loads (back from a match, say). -1 = nothing shown yet this session.
var last_seen_clock_hours: float = -1.0

## How an opponent's name reads on the battle screens: a trailing " 2" / " 3" that only
## tells repeat encounters apart ("Ellie 3", "Olly 2") is dropped, underscores become spaces.
static func battle_display_name(opponent_name: String) -> String:
	if opponent_name == MirrorMatch.OPPONENT:
		return GameState.get_player_name()
	if opponent_name == ExLeague.FIRST_PLAYER and SecondPlayer.is_active():
		return str(SecondPlayer.other().get("name", opponent_name))
	var shown := opponent_name.replace("_", " ").trim_suffix(ExLeague.IN_THE_FINAL).strip_edges()
	var cut := shown.length()
	while cut > 0 and shown[cut - 1] in "0123456789":
		cut -= 1
	if cut < shown.length() and cut > 0 and shown[cut - 1] == " ":
		shown = shown.substr(0, cut).strip_edges()
	return UITheme.accents(shown)

# Names are bare basenames, matching everything else in progress["sleeves"].
const STARTER_SLEEVES: Array = [
	"1_Default_English",
	"1_Default_Japanese_New",
	"1_Default_Japanese_Old",
]

# The "1_Default*" card backs are the freebies the player owns from first launch (STARTER_SLEEVES
# above).
const DEFAULT_SLEEVE_PREFIX := "1_Default"

# ── THEME DECK BATTLE ────────────────────────────────────────────
# The Theme Deck Man (Town Hall upstairs) opens Theme_Deck_Battle.tscn: both sides pick ANY
# theme deck, a prize count and a music track, and play a no-stakes match.
const THEME_BATTLE_SCENE := "res://Scenes/Main_Menu_Scenes/Theme_Deck_Battle.tscn"
const THEME_BATTLE_CPU_COIN := "Zzz Pokeball Red"
const THEME_BATTLE_OPPONENT := "Theme Deck Man"   # name on the VS / outro screens + his NPC entry
const THEME_BATTLE_CPU_SLEEVE := "Pokeball_2"
const THEME_BATTLE_FALLBACK_SPRITE := "Baoba"     # used only if his NPC entry has no sprite
const NPC_CONSTANT_DATA_PATH := "res://NPC_and_Opponent_Data/All_NPC_Constant_Data.json"
var theme_battle_active: bool = false
## {"name", "path", "set_id", "set_name"} for each side; set by the picker.
var theme_battle_player: Dictionary = {}
var theme_battle_cpu: Dictionary = {}
var theme_battle_prizes: int = 4
var theme_battle_music: String = ""

## Leaves theme-battle mode (the picker's Cancel).
func end_theme_battle() -> void:
	theme_battle_active = false
	test_match_mode = false
	returning_from_battle = false
	battle_result = ""

## Theme Deck Man's sprite comes straight from his NPC entry, so the VS / outro portrait
## (In_Battle_Sprites/<sprite>.webp) is always the one he wears in the overworld.
func _theme_battle_sprite() -> String:
	var f := FileAccess.open(NPC_CONSTANT_DATA_PATH, FileAccess.READ)
	if f != null:
		var data = JSON.parse_string(f.get_as_text())
		f.close()
		if data is Dictionary:
			var entry = (data.get("npcs", {}) as Dictionary).get(THEME_BATTLE_OPPONENT, {})
			if entry is Dictionary and str(entry.get("sprite", "")) != "":
				return str(entry["sprite"])
	return THEME_BATTLE_FALLBACK_SPRITE

func _build_theme_battle_opponent_data() -> Dictionary:
	var lines := "Good game! Pick another pair of decks and let's go again."
	return {
		"name": THEME_BATTLE_OPPONENT,
		"deck": str(theme_battle_cpu.get("name", "")),
		"sprite": _theme_battle_sprite(),
		"music": theme_battle_music,
		"prize_cards": clampi(theme_battle_prizes, 1, 6),
		"coin_reward": THEME_BATTLE_CPU_COIN,   # only the CPU's flip coin: theme battles grant nothing
		"cash_reward": 0,
		"sleeve": THEME_BATTLE_CPU_SLEEVE,
		"match_effects": [],
		"restrictions": {},
		"first_win_text": "Congrats, you won! " + lines,
		"rematch_win_text": "Congrats, you won! " + lines,
		"loss_text": "Unlucky, you lost! " + lines,
	}

# TEMP TESTING: synthetic opponent metadata used by the T-key TEST match so no
# NPC JSON needs to exist.
func build_test_opponent_data() -> Dictionary:
	if theme_battle_active:
		return _build_theme_battle_opponent_data()
	return {
		"name": "TEST OPPONENT",
		"deck": "TEST",
		"sprite": "",
		"music": "Olly Battle (PTCG Ronalds Theme)",
		"prize_cards": 6,
		"coin_reward": "",
		"sleeve": "",
		"match_effects": [],
		"restrictions": {},
	}

var current_opponent_map: String = ""   # character-file basename for the map the battle started on
var returning_from_battle: bool = false
## Not saved.
var coin_walk_hide: Array = []
var battle_result: String = ""  # "win" or "loss"

# ── The finished match's summary line ─────────────────────────────────────────
# Written once by Main_Match_Core_Gameplay_Script.game_end_logic() and read by the
# outro's stats row.
#
# `last_match_prizes_taken` counts the prizes the PLAYER took, so on a loss it is the
# honest partial figure rather than the winner's six.
var last_match_prizes_taken: int = 0
var last_match_prize_total: int = 6
var last_match_turns: int = 0
var player_position: Vector2 = Vector2.ZERO
var current_opponent_deck: String = ""

# Set by the overworld T-key debug launcher; cleared whenever a normal
# battle starts.
var test_match_mode: bool = false

# AUTOTEST: the CPU-vs-bot match runner (Scenes/Autotest/Autotest_Runner.tscn). Non-null only while it is
# running; it supplies both decks as deck-file paths and takes the result when a match ends, so the
# match never moves on to the outro. Always run alongside test_match_mode, which keeps the save untouched.
var autotest: Node = null
var autotest_player_deck_path: String = ""
var autotest_opponent_deck_path: String = ""
var autotest_opponent_data: Dictionary = {}   # AUTOTEST --real: the real opponent entry to load (empty = test opponent)

var return_to_scene: String = ""
var spawn_position: Vector2 = Vector2.ZERO
var use_spawn_position: bool = false
var entering_from: String = ""

var return_map_scene_path: String = ""
var last_battled_opponent_entry: Dictionary = {}
var last_interior_scene: String = ""
var current_shop_id: String = "card_mart"

# higher = faster. Read these wherever an animation/movement duration is computed so the whole game
# honours the player's preference.
#   card_match_animation_speed  — in-match animations: card placement, energy, retreat, damage
#                                 labels, coin flips, KOs, CPU thinking pauses.
#   item_animation_speed        — reward reveals: gift coin/card flips and costume fade-ins.
#   pack_animation_speed        — the pack opening sequence only.
#   overworld_walking_speed     — the player's default overworld walk/run speed multiplier.
#
# ── THREE SETTINGS BECAME ONE ────────────────────────────────────────
# They are now driven by ONE "Animation speed" row at slow / medium / fast, saved under
# "animation_speed".
#
# The three MULTIPLIER TABLES stayed separate, and that is the point: a match, a gift reveal and a
# pack tear are authored at different tempos, so "medium" still means 1.25 for a match and 0.75 for
# a pack.
#
# The old per-ladder "skip" presets are gone too. Skipping is now REDUCE MOTION — one switch that
# collapses all three at once, so the player cannot end up with a skipped pack opening and a slow
# match by accident. It is an accessibility control, not a fourth speed.
#
# Walking speed is deliberately NOT part of this.
#
# The match intro/outro has NO multiplier — see INTRO_OUTRO_OPTIONS below.
var card_match_animation_speed: float = 1.0
var item_animation_speed: float = 1.0
var pack_animation_speed: float = 0.75
var overworld_walking_speed: float = 1.1

# The one ladder the player picks from.
const ANIMATION_SPEED_OPTIONS := ["slow", "medium", "fast"]

# The three tables are deliberately separate and MUST all carry the same three keys as
# ANIMATION_SPEED_OPTIONS.
const MATCH_SPEED_PRESETS := {
	"slow": 0.9,
	"medium": 1.375,
	"fast": 2.42,
}
const ITEM_SPEED_PRESETS := {
	"slow": 0.9,
	"medium": 1.375,
	"fast": 2.42,
}
const PACK_SPEED_PRESETS := {
	"slow": 0.5,
	"medium": 0.75,
	"fast": 1.0,
}

# ── TEXT SPEED ──────────────────────────────────────────────────────────────────────────
# How fast a message box types its letters out, one at a time.
#
# TEXT_BASE_LETTER_DELAY is the authored reference pace of one letter every 0.05s.
#
# The three presets have been TRIPLED TWICE from their first pass (0.5 / 1.0 / 1.5) on play testing
# — the original "standard" 0.05s per letter read far too slowly in a match.
#
# At this end of the ladder the frame rate is the real limit: medium wants ~180 letters a second and a
# 60fps frame is 3 of them, so the reveal steps in small chunks rather than single letters.
#
# Tune the table, not the base delay: the base is what the ladder is expressed relative to.
#
# Reduce motion collapses this to 0.0, which DynamicMessageBox reads as "show the whole line at
# once" — the same accessibility switch that skips every other animation.
const TEXT_SPEED_OPTIONS := ["slow", "medium", "fast"]
const TEXT_SPEED_PRESETS := {
	"slow": 2.16,
	"medium": 5.4,
	"fast": 13.5,
}
const TEXT_BASE_LETTER_DELAY := 0.05   # seconds per letter at 1.0x
# The live value every message box reads. 0.0 means instant.
var text_letter_delay: float = TEXT_BASE_LETTER_DELAY / float(TEXT_SPEED_PRESETS[DEFAULT_TEXT_SPEED])

# The beat a message box holds after mid-line sentence punctuation ("Hey! <pause> Nice to see you.").
const TEXT_PUNCTUATION_PAUSES := {
	"slow": 0.7,
	"medium": 0.375, # 25% quicker than the old 0.5s
	"fast": 0.083,
}
var text_punctuation_pause: float = TEXT_PUNCTUATION_PAUSES[DEFAULT_TEXT_SPEED]

# Reduce motion.
#
# SKIP_MULTIPLIER is deliberately huge rather than infinite so scaled_duration() collapses every
# animation to about one frame INSTEAD of skipping the await chains outright — bypassing the awaits
# would desync the match engine.
#
# It also stops the chevron scroll and freezes the selection ring — see UITheme.motion_reduced(),
# which reads reduce_motion_setting directly.
const REDUCE_MOTION_OPTIONS := ["off", "where_possible"]
const SKIP_MULTIPLIER := 100.0

# The match intro/outro is a plain on/off, and stays its own row.
#
# NOTE the two are NOT the same control: "skip" here bypasses the intro/outro SCREEN entirely, while
# reduce motion keeps the screen and collapses its animations.
const INTRO_OUTRO_OPTIONS := ["play", "skip"]

const DEFAULT_TEXT_SPEED      := "medium"
const DEFAULT_ANIMATION_SPEED := "medium"
const DEFAULT_REDUCE_MOTION   := "off"
const DEFAULT_INTRO_OUTRO     := "play"

# The player's currently selected preset keys.
var animation_speed_setting: String   = DEFAULT_ANIMATION_SPEED
var text_speed_setting: String        = DEFAULT_TEXT_SPEED
var reduce_motion_setting: String     = DEFAULT_REDUCE_MOTION
var intro_outro_setting: String       = DEFAULT_INTRO_OUTRO

# The chosen colour theme, persisted alongside the rest.
var ui_theme_setting: String = ""

# Deck builder cards per row (its card size slider); 0 = never chosen, fit the screen.
const DECK_COLUMNS_MIN := 4
const DECK_COLUMNS_MAX := 12
var deck_card_columns: int = 0


# "Board labels": the small captions that name the parts of the match board ("Your
# hand", "Opponent's hand", the benches, Attacks, Energy cards / Tools, Stadium).
const BOARD_LABELS_OPTIONS := ["off", "on"]
const DEFAULT_BOARD_LABELS := "on"
var board_labels_setting: String = DEFAULT_BOARD_LABELS

func set_board_labels(choice: String, save: bool = true) -> void:
	if not choice in BOARD_LABELS_OPTIONS:
		push_warning("GameState: unknown board labels choice '" + choice + "'")
		return
	board_labels_setting = choice
	if save:
		_save_setting_field("board_labels", board_labels_setting)

func board_labels_on() -> bool:
	return board_labels_setting == "on"

# "Recent actions": the last few match messages listed under the opponent's Active.
const ACTION_FEED_OPTIONS := ["off", "on"]
const DEFAULT_ACTION_FEED := "on"
var action_feed_setting: String = DEFAULT_ACTION_FEED

func set_action_feed(choice: String, save: bool = true) -> void:
	if not choice in ACTION_FEED_OPTIONS:
		return
	action_feed_setting = choice
	if save:
		_save_setting_field("action_feed", action_feed_setting)

func action_feed_on() -> bool:
	return action_feed_setting == "on"

# "Message box": the dialogue box's own fill.
const MSGBOX_STYLE_OPTIONS := ["dark", "light"]
const DEFAULT_MSGBOX_STYLE := "dark"
var msgbox_style_setting: String = DEFAULT_MSGBOX_STYLE

func set_msgbox_style(choice: String, save: bool = true) -> void:
	if not choice in MSGBOX_STYLE_OPTIONS:
		push_warning("GameState: unknown message box style '" + choice + "'")
		return
	msgbox_style_setting = choice
	var ui := get_node_or_null("/root/UITheme")
	if ui != null:
		ui.theme_changed.emit()
	if save:
		_save_setting_field("msgbox_style", msgbox_style_setting)

# "Overworld clock": shows or hides the clock in the corner of the overworld.
const OVERWORLD_CLOCK_OPTIONS := ["off", "on"]
const DEFAULT_OVERWORLD_CLOCK := "on"
const OVERWORLD_CLOCK_OPTION_HIDDEN := true
var overworld_clock_setting: String = DEFAULT_OVERWORLD_CLOCK

func set_overworld_clock(choice: String, save: bool = true) -> void:
	if not choice in OVERWORLD_CLOCK_OPTIONS:
		push_warning("GameState: unknown overworld clock choice '" + choice + "'")
		return
	overworld_clock_setting = choice
	if save:
		_save_setting_field("overworld_clock", overworld_clock_setting)

func overworld_clock_on() -> bool:
	return overworld_clock_setting == "on"

# ─── Display ─────────────────────────────────────────────────────────────────
# "Display mode" and "Window size". The game lays itself out on a canvas that is
# never smaller than 1920x1080 and grows to the screen's shape (stretch aspect
# "expand" in project.godot), so ANY size works: a 16:10 laptop gets a taller
# canvas, an ultrawide a wider one. Screens read the live size from UIKit.screen_size().
#   fullscreen  exclusive fullscreen at the monitor's own resolution
#   borderless  a borderless window covering the monitor (alt-tab friendly)
#   windowed    a normal window at window_size_setting
const WINDOW_MODE_OPTIONS := ["fullscreen", "borderless", "windowed"]
const DEFAULT_WINDOW_MODE := "fullscreen"
var window_mode_setting: String = DEFAULT_WINDOW_MODE

## Windowed sizes, "WxH".
const WINDOW_SIZE_OPTIONS := ["1280x720", "1920x1080", "1920x1200", "2560x1080", "2560x1440",
	"3840x1080"]
const DEFAULT_WINDOW_SIZE := "1920x1080"
var window_size_setting: String = DEFAULT_WINDOW_SIZE

## Fullscreen / borderless "Screen area": the SHAPE of the picture on the monitor. "native"
## fills the monitor; any other "WxH" letterboxes the game to that shape (scaled to fit, black
## bars on the sides that don't match) - e.g. 2560x1080 on a 32:9 monitor plays at 21:9 with
## bars left and right.
const FULLSCREEN_SIZE_NATIVE := "native"
const DEFAULT_FULLSCREEN_SIZE := FULLSCREEN_SIZE_NATIVE

func fullscreen_size_options() -> Array:
	return [FULLSCREEN_SIZE_NATIVE] + WINDOW_SIZE_OPTIONS

var fullscreen_size_setting: String = DEFAULT_FULLSCREEN_SIZE

## The design canvas (project.godot viewport size), the minimum every screen lays out for.
const BASE_CANVAS := Vector2i(1920, 1080)

func set_window_mode(choice: String, save: bool = true) -> void:
	if not choice in WINDOW_MODE_OPTIONS:
		push_warning("GameState: unknown window mode '" + choice + "'")
		return
	window_mode_setting = choice
	if save:
		_save_setting_field("window_mode", window_mode_setting)
	apply_display()

func set_window_size(choice: String, save: bool = true) -> void:
	if not choice in WINDOW_SIZE_OPTIONS:
		push_warning("GameState: unknown window size '" + choice + "'")
		return
	window_size_setting = choice
	if save:
		_save_setting_field("window_size", window_size_setting)
	apply_display()

func set_fullscreen_size(choice: String, save: bool = true) -> void:
	if not choice in fullscreen_size_options():
		push_warning("GameState: unknown fullscreen size '" + choice + "'")
		return
	fullscreen_size_setting = choice
	if save:
		_save_setting_field("fullscreen_size", fullscreen_size_setting)
	apply_display()

func _canvas_for_shape(shape: Vector2i) -> Vector2i:
	if shape.x <= 0 or shape.y <= 0:
		return BASE_CANVAS
	var aspect := float(shape.x) / float(shape.y)
	var base_aspect := float(BASE_CANVAS.x) / float(BASE_CANVAS.y)
	if aspect >= base_aspect:
		return Vector2i(roundi(BASE_CANVAS.y * aspect), BASE_CANVAS.y)
	return Vector2i(BASE_CANVAS.x, roundi(BASE_CANVAS.x / aspect))

## Fullscreen / borderless with a Screen area picked: the root keeps that shape (black bars).
func _apply_canvas_shape(letterbox: bool) -> void:
	if not is_inside_tree():
		return
	# Godot re-emits root.size_changed when the stretch changes, so screens that follow the
	# canvas (UIKit.on_screen_resized / follow_screen) re-lay themselves out on their own.
	var root := get_tree().root
	if letterbox:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_size = _canvas_for_shape(_parse_window_size(fullscreen_size_setting))
	else:
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_size = BASE_CANVAS

## The windowed sizes that fit on the current monitor.
func window_size_options_fitting() -> Array:
	var usable := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var out: Array = []
	for opt in WINDOW_SIZE_OPTIONS:
		var s := _parse_window_size(opt)
		if s.x <= usable.x and s.y <= usable.y:
			out.append(opt)
	if out.is_empty():
		out.append(WINDOW_SIZE_OPTIONS[0])
	return out

func _parse_window_size(opt: String) -> Vector2i:
	var parts := opt.split("x")
	if parts.size() != 2:
		return Vector2i(1920, 1080)
	return Vector2i(int(parts[0]), int(parts[1]))

## Puts the window into the saved mode and size.
func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	match window_mode_setting:
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var want := _parse_window_size(window_size_setting)
			var screen := DisplayServer.window_get_current_screen()
			var usable := DisplayServer.screen_get_usable_rect(screen)
			var whole := Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
			var fits_usable: bool = want.x <= usable.size.x and want.y <= usable.size.y
			want = Vector2i(mini(want.x, whole.size.x), mini(want.y, whole.size.y))
			DisplayServer.window_set_size(want)
			if fits_usable:
				DisplayServer.window_set_position(usable.position + (usable.size - want) / 2)
			else:
				# The game area is pinned to the screen's top-left, nudged down just enough to keep the title
				# bar on screen; the bottom edge runs under the taskbar, which is what a full-size window
				# means.
				DisplayServer.window_set_position(whole.position)
				var deco: Vector2i = DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations()
				var pos := whole.position + Vector2i((whole.size.x - want.x) / 2, maxi(0, deco.y))
				DisplayServer.window_set_position(pos)
	_apply_canvas_shape(window_mode_setting != "windowed" and fullscreen_size_setting != FULLSCREEN_SIZE_NATIVE)

func _load_display() -> void:
	var data := _read_settings()
	var mode: String = str(data.get("window_mode", DEFAULT_WINDOW_MODE))
	window_mode_setting = mode if mode in WINDOW_MODE_OPTIONS else DEFAULT_WINDOW_MODE
	var wsize: String = str(data.get("window_size", DEFAULT_WINDOW_SIZE))
	window_size_setting = wsize if wsize in WINDOW_SIZE_OPTIONS else DEFAULT_WINDOW_SIZE
	var fsize: String = str(data.get("fullscreen_size", DEFAULT_FULLSCREEN_SIZE))
	fullscreen_size_setting = fsize if fsize in fullscreen_size_options() else DEFAULT_FULLSCREEN_SIZE
	# `-- --window=WxH` opens a plain window of that size for this run only (nothing is
	# saved), so a screen SHAPE can be tested on any monitor: 1280x800 is 16:10, 1720x720
	# is 21:9, 1920x540 is 32:9.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--window="):
			var want := _parse_window_size(a.trim_prefix("--window="))
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(want)
			return
	apply_display()

# "Tutorial messages for next match": "on" plays the generic tutorial messages in the NEXT match the player starts, whoever it is against, then turns
# itself back off once that match ends.
const TUTORIAL_NEXT_MATCH_OPTIONS := ["off", "on"]
var tutorial_next_match_setting: String = "off"
## Not saved -- Tutorial_Director sets and clears it.
var mandatory_tutorial_running: bool = false

func tutorial_option_locked() -> bool:
	return mandatory_tutorial_running or bool(progress.get(TUTORIAL_TIPS_KEY, false))


func set_tutorial_next_match(choice: String, save: bool = true) -> void:
	if not choice in TUTORIAL_NEXT_MATCH_OPTIONS:
		push_warning("GameState: unknown tutorial choice '" + choice + "'")
		return
	tutorial_next_match_setting = choice
	if save:
		_save_setting_field("tutorial_next_match", tutorial_next_match_setting)

# Applies a preset key to the live multiplier.
## Sets the one animation-speed preset.
func set_animation_speed(preset: String, save: bool = true) -> void:
	if not preset in ANIMATION_SPEED_OPTIONS:
		push_warning("GameState: unknown animation speed preset '" + preset + "'")
		return
	animation_speed_setting = preset
	_apply_animation_multipliers()
	if save:
		_save_setting_field("animation_speed", animation_speed_setting)


## Sets the message-box typing speed.
func set_text_speed(preset: String, save: bool = true) -> void:
	if not preset in TEXT_SPEED_OPTIONS:
		push_warning("GameState: unknown text speed preset '" + preset + "'")
		return
	text_speed_setting = preset
	_apply_animation_multipliers()
	if save:
		_save_setting_field("text_speed", text_speed_setting)


## Sets how many cards the deck builder shows per row.
func set_deck_card_columns(columns: int) -> void:
	deck_card_columns = clampi(columns, DECK_COLUMNS_MIN, DECK_COLUMNS_MAX)
	_save_setting_field("deck_card_columns", deck_card_columns)


## Reduce motion.
func set_reduce_motion(choice: String, save: bool = true) -> void:
	if not choice in REDUCE_MOTION_OPTIONS:
		push_warning("GameState: unknown reduce motion choice '" + choice + "'")
		return
	reduce_motion_setting = choice
	_apply_animation_multipliers()
	if save:
		_save_setting_field("reduce_motion", reduce_motion_setting)


## The single place the three live multipliers are computed.
func _apply_animation_multipliers() -> void:
	if reduce_motion_setting == "where_possible":
		card_match_animation_speed = SKIP_MULTIPLIER
		item_animation_speed = SKIP_MULTIPLIER
		pack_animation_speed = SKIP_MULTIPLIER
		# 0.0 is the message box's "no typing, show the whole line at once".
		text_letter_delay = 0.0
		text_punctuation_pause = 0.0
		return
	card_match_animation_speed = MATCH_SPEED_PRESETS[animation_speed_setting]
	item_animation_speed = ITEM_SPEED_PRESETS[animation_speed_setting]
	pack_animation_speed = PACK_SPEED_PRESETS[animation_speed_setting]
	text_letter_delay = TEXT_BASE_LETTER_DELAY / float(TEXT_SPEED_PRESETS[text_speed_setting])
	text_punctuation_pause = float(TEXT_PUNCTUATION_PAUSES[text_speed_setting])


func set_intro_outro(choice: String, save: bool = true) -> void:
	if not choice in INTRO_OUTRO_OPTIONS:
		push_warning("GameState: unknown intro/outro choice '" + choice + "'")
		return
	intro_outro_setting = choice
	if save:
		_save_setting_field("intro_outro_animation", intro_outro_setting)


## Sets the UI colour theme and persists it.
##
## Kept with the save (its own colours come back with it) and in the settings, for the title screen.
## An empty or unknown value falls back to UITheme.DEFAULT_THEME.
##
## Changing this does NOT repaint anything already on screen — UITheme emits
## theme_changed for the live chrome, but baked button art and every colour a
## screen read at build time only refresh when that screen is rebuilt.
func set_ui_theme(theme_name: String, save: bool = true) -> void:
	var ui := get_node_or_null("/root/UITheme")
	if ui == null:
		return
	var name := theme_name
	if not name in ui.PICKER_THEMES:
		name = ui.DEFAULT_THEME
	ui_theme_setting = name
	ui.set_theme(name)
	if save:
		_save_setting_field("ui_theme", ui_theme_setting)
		progress["ui_theme"] = ui_theme_setting
		save_progress()


# Reads every saved animation preset out of Player_Current_Data.json and applies it.
func _load_animation_speed() -> void:
	var data := _read_settings()

	# Reduce motion is read FIRST so the speed setter below computes the right multipliers on the
	# first pass rather than being immediately overwritten.
	var motion: String = str(data.get("reduce_motion", DEFAULT_REDUCE_MOTION))
	if not motion in REDUCE_MOTION_OPTIONS:
		motion = DEFAULT_REDUCE_MOTION
	reduce_motion_setting = motion

	var preset: String = str(data.get("animation_speed", DEFAULT_ANIMATION_SPEED))
	if not preset in ANIMATION_SPEED_OPTIONS:
		preset = DEFAULT_ANIMATION_SPEED
	set_animation_speed(preset, false)

	var text_preset: String = str(data.get("text_speed", DEFAULT_TEXT_SPEED))
	if not text_preset in TEXT_SPEED_OPTIONS:
		text_preset = DEFAULT_TEXT_SPEED
	set_text_speed(text_preset, false)

	var intro: String = str(data.get("intro_outro_animation", DEFAULT_INTRO_OUTRO))
	if not intro in INTRO_OUTRO_OPTIONS:
		intro = DEFAULT_INTRO_OUTRO
	set_intro_outro(intro, false)

	# The colour theme rides along here because this runs once on boot, before any
	# screen builds.
	set_ui_theme(str(data.get("ui_theme", "")), false)

	if data.has("deck_card_columns"):
		deck_card_columns = clampi(int(data["deck_card_columns"]), DECK_COLUMNS_MIN, DECK_COLUMNS_MAX)

	var box_style: String = str(data.get("msgbox_style", DEFAULT_MSGBOX_STYLE))
	set_msgbox_style(box_style if box_style in MSGBOX_STYLE_OPTIONS else DEFAULT_MSGBOX_STYLE, false)

	var labels: String = str(data.get("board_labels", DEFAULT_BOARD_LABELS))
	set_board_labels(labels if labels in BOARD_LABELS_OPTIONS else DEFAULT_BOARD_LABELS, false)

	var feed: String = str(data.get("action_feed", DEFAULT_ACTION_FEED))
	set_action_feed(feed if feed in ACTION_FEED_OPTIONS else DEFAULT_ACTION_FEED, false)

	var clock_choice: String = str(data.get("overworld_clock", DEFAULT_OVERWORLD_CLOCK))
	if OVERWORLD_CLOCK_OPTION_HIDDEN:
		clock_choice = DEFAULT_OVERWORLD_CLOCK
	set_overworld_clock(clock_choice if clock_choice in OVERWORLD_CLOCK_OPTIONS else DEFAULT_OVERWORLD_CLOCK, false)

	var tut: String = str(data.get("tutorial_next_match", "off"))
	set_tutorial_next_match(tut if tut in TUTORIAL_NEXT_MATCH_OPTIONS else "off", false)

const WALKING_SPEED_PRESETS := {
	"slow": 0.6,
	"normal": 1.1,
	"fast": 1.6,
}
const DEFAULT_WALKING_SPEED := "normal"

# The player's currently selected preset key.
var walking_speed_setting: String = DEFAULT_WALKING_SPEED

# Applies a preset key to the live walking multiplier.
func set_walking_speed(preset: String, save: bool = true) -> void:
	if not WALKING_SPEED_PRESETS.has(preset):
		push_warning("GameState: unknown walking speed preset '" + preset + "'")
		return
	walking_speed_setting = preset
	overworld_walking_speed = WALKING_SPEED_PRESETS[preset]
	if save:
		_save_walking_speed()

# Reads the saved preset out of Player_Current_Data.json and applies it.
func _load_walking_speed() -> void:
	var data := _read_settings()
	var preset: String = str(data.get("walking_speed", DEFAULT_WALKING_SPEED))
	if not WALKING_SPEED_PRESETS.has(preset):
		preset = DEFAULT_WALKING_SPEED
	set_walking_speed(preset, false)

func _save_walking_speed() -> void:
	_save_setting_field("walking_speed", walking_speed_setting)

# Each entry is the string stored in Player_Current_Data.json, and is copied into the match core's
# own burn_rules / confusion_rules at the start of every match.
const CONFUSION_RULE_OPTIONS := ["base_set_confusion_rules", "fairer_confusion_rules", "modern_era_confusion_rules"]
const BURN_RULE_OPTIONS      := ["base_set_burn_rules", "modern_era_burn_rules"]
const DEFAULT_CONFUSION_RULE := "base_set_confusion_rules"
const DEFAULT_BURN_RULE      := "base_set_burn_rules"

var confusion_rule_setting: String = DEFAULT_CONFUSION_RULE
var burn_rule_setting: String = DEFAULT_BURN_RULE

# Applies a rule choice.
func set_confusion_rule(rule: String, save: bool = true) -> void:
	if not rule in CONFUSION_RULE_OPTIONS:
		push_warning("GameState: unknown confusion rule '" + rule + "'")
		return
	confusion_rule_setting = rule
	if save:
		_save_setting_field("confusion_rules", rule)

func set_burn_rule(rule: String, save: bool = true) -> void:
	if not rule in BURN_RULE_OPTIONS:
		push_warning("GameState: unknown burn rule '" + rule + "'")
		return
	burn_rule_setting = rule
	if save:
		_save_setting_field("burn_rules", rule)

##
## Confusion and Burn rules only differ in the EX era, so the Options screen
## hides both rows until the player owns at least one card from this set (ex1
## is the first EX set they are ever granted).
const MATCH_RULES_UNLOCK_SET := "ex1"

func match_rule_options_unlocked() -> bool:
	return owns_any_card_in_set(MATCH_RULES_UNLOCK_SET)

## True when the player owns at least one copy of any card in `set_id`.
func owns_any_card_in_set(set_id: String) -> bool:
	var f := FileAccess.open(OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json", FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if not data is Dictionary:
		return false
	for entry in data.get("owned_cards", []):
		if int(entry.get("owned", 0)) > 0:
			return true
	return false

## "Unlocked" = the player owns at least one card from any neo set. Gates the type pickers (Buzzap,
## Conversion, Energy Converter...) so they don't offer types the player hasn't met yet.
const NEO_SET_IDS := ["neo1", "neo2", "neo3", "neo4", "np"]
func neo_unlocked() -> bool:
	for set_id in NEO_SET_IDS:
		if owns_any_card_in_set(set_id):
			return true
	return false

# Reads both saved rule choices out of Player_Current_Data.json.
func _load_rule_settings() -> void:
	var data := _read_settings()
	var confusion: String = str(data.get("confusion_rules", DEFAULT_CONFUSION_RULE))
	if not confusion in CONFUSION_RULE_OPTIONS:
		confusion = DEFAULT_CONFUSION_RULE
	set_confusion_rule(confusion, false)
	var burn: String = str(data.get("burn_rules", DEFAULT_BURN_RULE))
	if not burn in BURN_RULE_OPTIONS:
		burn = DEFAULT_BURN_RULE
	set_burn_rule(burn, false)

# NOTE: message box colour is deliberately NOT a setting here.

# ─── Audio volume ────────────────────────────────────────────────────────────
# Two independent 0.0 - 1.0 levels, one per audio bus.
#
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME   := 0.8
const DEFAULT_CRIES_VOLUME := 0.8

var music_volume_setting: float = DEFAULT_MUSIC_VOLUME
var sfx_volume_setting: float   = DEFAULT_SFX_VOLUME
var cries_volume_setting: float = DEFAULT_CRIES_VOLUME

# Applies a level to the Music bus.
func set_music_volume(value: float, save: bool = true) -> void:
	music_volume_setting = clampf(value, 0.0, 1.0)
	SoundManagerScript.set_bus_volume(SoundManagerScript.MUSIC_BUS, music_volume_setting)
	if save:
		_save_setting_field("music_volume", music_volume_setting)

func set_sfx_volume(value: float, save: bool = true) -> void:
	sfx_volume_setting = clampf(value, 0.0, 1.0)
	SoundManagerScript.set_bus_volume(SoundManagerScript.SFX_BUS, sfx_volume_setting)
	if save:
		_save_setting_field("sfx_volume", sfx_volume_setting)

# Overworld Pokémon cries ("cries_volume"), on their own bus.
func set_cries_volume(value: float, save: bool = true) -> void:
	cries_volume_setting = clampf(value, 0.0, 1.0)
	SoundManagerScript.set_bus_volume(SoundManagerScript.CRIES_BUS, cries_volume_setting)
	if save:
		_save_setting_field("cries_volume", cries_volume_setting)

# Reads both saved levels out of Player_Current_Data.json and applies them.
func _load_audio_volumes() -> void:
	var data := _read_settings()
	set_music_volume(_read_volume(data, "music_volume", DEFAULT_MUSIC_VOLUME), false)
	set_sfx_volume(_read_volume(data, "sfx_volume", DEFAULT_SFX_VOLUME), false)
	set_cries_volume(_read_volume(data, "cries_volume", DEFAULT_CRIES_VOLUME), false)

func _read_volume(data: Dictionary, key: String, fallback: float) -> float:
	var value = data.get(key, fallback)
	if value is float or value is int:
		return clampf(float(value), 0.0, 1.0)
	return fallback

# ─── Settings file ───────────────────────────────────────────────────────────
# Settings belong to the machine, not to a game: the title screen needs the volume, theme
# and reduce-motion choice before any slot has been picked, and switching slots must not
# change them.

# Writes a single key into Settings.json, leaving every other key untouched.
func _save_setting_field(key: String, value) -> void:
	var data := _read_settings()
	data[key] = value
	write_text_atomic(SETTINGS_PATH, JSON.stringify(data, "\t"))

func _read_settings() -> Dictionary:
	return _read_json_dict(SETTINGS_PATH)

## Player_Current_Data.json (name, costume, coin, sleeve, deck, last set...), {} if unreadable.
func current_data() -> Dictionary:
	return _read_json_dict(PLAYER_CURRENT_DATA_PATH)


## Saves these fields into Player_Current_Data.json, leaving the rest alone. False if it failed.
func update_current_data(fields: Dictionary) -> bool:
	var data := current_data()
	if data.is_empty():
		push_error("GameState: cannot read " + PLAYER_CURRENT_DATA_PATH)
		return false
	data.merge(fields, true)
	return write_text_atomic(PLAYER_CURRENT_DATA_PATH, JSON.stringify(data, "\t"))

## Any JSON file as a Dictionary, or empty if it is missing or malformed.
func _read_json_dict(path: String) -> Dictionary:
	if path.begins_with("user://"):
		var got = read_json_with_recovery(path)
		return got if got is Dictionary else {}
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}

# Scales an animation DURATION by a speed multiplier (duration / multiplier), clamped so a zero or
# negative multiplier can never divide by zero or invert the animation.
func scaled_duration(base_seconds: float, multiplier: float) -> float:
	if multiplier <= 0.05:
		multiplier = 0.05
	return base_seconds / multiplier

# Prefer these over calling scaled_duration() with an explicit multiplier — they keep call sites
# short enough that wrapping a hardcoded duration stays a drop-in edit: await
# get_tree().create_timer(0.5).timeout await
# get_tree().create_timer(GameState.match_time(0.5)).timeout match_time() — anything inside a card
# match item_time()  — gift coin/card flips and costume fade-ins pack_time()  — the pack opening
# sequence The match intro/outro scenes use plain literal durations; they are governed by an on/off
# choice, not a multiplier. Do NOT use any of these for loading throttles or asset-streaming waits —
# at a "skip" preset they collapse to ~0 and would spin those loops.
func match_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, card_match_animation_speed)

func item_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, item_animation_speed)

func pack_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, pack_animation_speed)

# True when the player has turned the match intro/outro ceremony OFF.
#
# This is NOT reduce motion.
func is_transition_skipped() -> bool:
	return intro_outro_setting == "skip"

# True when the player has asked for reduced motion.
func is_motion_reduced() -> bool:
	return reduce_motion_setting == "where_possible"

# True when the pack opening animation should be bypassed entirely — the buy press jumps straight to
# the finished row of cards.
#
# It is reduce motion now, so a player who wants to stop watching pack tears turns off one switch
# rather than hunting three rows.
func is_pack_skipped() -> bool:
	return is_motion_reduced()

# Unlike the three tables above these are DIVISORS turned the other way up: the numbers authored
# into those screens are the FAST timings, and a slower preset stretches them.
#
# Every duration AND every delay on those screens goes through transition_time(), so the ratio
# between elements is identical at all three settings — there is no per-element hand-tuning.
const TRANSITION_SPEED_PRESETS := {
	"slow": 2.0,
	"medium": 1.5,
	"fast": 1.0,
}

# Duration for a transition-screen tween — the match intro, outro and best-of-3 screens.
#
# The authored numbers are the "fast" timings; medium stretches them by 1.5 and slow by 2, from
# the one Animation speed row in Options.
#
# Under reduce motion the screen still APPEARS and every duration collapses to zero, so each
# element is already at rest on the first frame.
func transition_time(base_seconds: float) -> float:
	if is_motion_reduced():
		return 0.0
	return base_seconds * float(TRANSITION_SPEED_PRESETS.get(animation_speed_setting, 1.0))

var sleep_wakeup_fade: bool = false
## True from the moment the player agrees to sleep until the next map loads.
var going_to_bed: bool = false

var reopen_menu_overlay: bool = false

# Sub-menus are then opened/closed as overlays on top of the still-loaded map, so returning to the
# main menu is instant instead of triggering a full world reload (the long black screen).
var menu_overlay_host: Node = null

func open_sub_menu(scene_path: String) -> bool:
	if menu_overlay_host != null and is_instance_valid(menu_overlay_host) and menu_overlay_host.has_method("open_submenu_overlay"):
		menu_overlay_host.open_submenu_overlay(scene_path)
		return true
	return false

func close_sub_menu() -> bool:
	if menu_overlay_host != null and is_instance_valid(menu_overlay_host) and menu_overlay_host.has_method("close_submenu_overlay"):
		menu_overlay_host.close_submenu_overlay(true)
		return true
	return false

# ============================================================
# MATCH SERIES (best-of-N support)
# ============================================================
# Ephemeral — never saved to disk.
var series_active: bool = false
var series_format: String = ""
var series_opponent_name: String = ""
var series_wins: int = 0
var series_losses: int = 0
var series_required_to_win: int = 0
var series_total_games: int = 0
var series_round_results: Array = []
## Each game's result ("win"/"loss") in the series that just ended, kept because
## clear_match_series() wipes series_round_results.
var last_series_results: Array = []
## The match just ended by the player forfeiting.
var last_match_forfeited: bool = false
## Whether the last match or series was won.
var last_match_won: bool = false

func start_match_series(opponent_name: String, match_format: String) -> void:
	last_series_results = []
	last_match_forfeited = false
	series_opponent_name = opponent_name
	series_format = match_format
	series_wins = 0
	series_losses = 0
	series_round_results = []
	match match_format:
		"best_of_3":
			series_total_games = 3
			series_required_to_win = 2
		_:
			# Unknown format — fall back to a single match.
			clear_match_series()
			return
	series_active = true

func clear_match_series() -> void:
	series_active = false
	series_format = ""
	series_opponent_name = ""
	series_wins = 0
	series_losses = 0
	series_total_games = 0
	series_required_to_win = 0
	series_round_results = []

# ============================================================
# CURRENT SCENE PERSISTENCE Tracks the player's current map and
# position so that the splash-screen entry point can resume
# them at the right place after the game restarts.
# ============================================================

const DEFAULT_START_SCENE := "res://Scenes/Map_Scenes/Player_House_Upstairs.tscn"

func save_current_location(scene_path: String, pos: Vector2) -> void:
	progress["current_scene_path"] = scene_path
	progress["current_player_position"] = {"x": pos.x, "y": pos.y}
	save_progress()

func get_saved_scene_path() -> String:
	return progress.get("current_scene_path", DEFAULT_START_SCENE)

func get_saved_player_position() -> Vector2:
	var data = progress.get("current_player_position", null)
	if data is Dictionary and data.has("x") and data.has("y"):
		return Vector2(float(data["x"]), float(data["y"]))
	return Vector2.ZERO

func has_saved_player_position() -> bool:
	return progress.has("current_player_position")

# Captures the live player position from whichever map scene is active and
# writes it to disk.
func _save_live_player_position_on_quit() -> void:
	var current_scene = get_tree().current_scene
	if current_scene == null:
		return
	var scene_path := String(current_scene.scene_file_path)
	var player = current_scene.get_node_or_null("Player")
	if player == null:
		return
	if not (player is Node2D):
		return
	save_current_location(scene_path, player.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_live_player_position_on_quit()
		get_tree().quit()

# ============================================================
# MENU RETURN STATE Set by a map scene before opening the main
# menu so the player can be restored to the exact spot when the
# menu closes.
# ============================================================

var has_menu_return_state: bool = false
var menu_return_scene_path: String = ""
var menu_return_position: Vector2 = Vector2.ZERO
var menu_return_direction: String = "down"

func save_menu_return_state(scene_path: String, pos: Vector2, direction: String) -> void:
	has_menu_return_state = true
	menu_return_scene_path = scene_path
	menu_return_position = pos
	menu_return_direction = direction

func clear_menu_return_state() -> void:
	has_menu_return_state = false
	menu_return_scene_path = ""

## Set by the pause menu's "Quit to Main Menu" just before it changes to the boot
## splash.
var skip_title_intro: bool = false

# Progress tracking
var progress: Dictionary = {}

# ============================================================
# SAVE SLOTS
# ============================================================
#
# The paths below are properties, not consts: they always point into the slot in
# `current_slot`, so every caller that reads GameState.PROGRESS_PATH and friends
# follows the slot without knowing slots exist. Pick a slot with load_slot() or
# start_new_game(); never assign current_slot by hand, the in-memory progress has
# to be reloaded with it (see the save-file invariant on reset_new_game below).
#
# Options are NOT in a slot — see SETTINGS_PATH.
#
# A slot counts as a SAVE only once its first-launch setup is finished
# (first_launch_complete).
const SAVE_SLOT_COUNT := 3
const SETTINGS_PATH := "user://Settings.json"

var current_slot: int = 1

func slot_folder(slot: int) -> String:
	return "user://Save_Slot_%d/" % slot

## The second player's own save inside the slot (SecondPlayer), and the file that says who is active.
const SECOND_PLAYER := "Second_Player/"
const ACTIVE_PERSON := "Active_Player.json"
var second_player: bool = false

func person_folder(slot: int, second: bool) -> String:
	return slot_folder(slot) + (SECOND_PLAYER if second else "")

func save_folder() -> String:
	return person_folder(current_slot, second_player)

func _second_is_active(slot: int) -> bool:
	return bool(_read_json_dict(slot_folder(slot) + ACTIVE_PERSON).get("second", false))

var PROGRESS_PATH: String:
	get: return save_folder() + "Player_Game_Progress.json"
var PLAYER_CURRENT_DATA_PATH: String:
	get: return save_folder() + "Player_Current_Data.json"
var OWNED_CARDS_FOLDER: String:
	get: return save_folder() + "Player_Owned_Cards/"
var PLAYER_DECKS_FOLDER: String:
	get: return save_folder() + "Player_Decks/"
var NATURE_GUIDE_PATH: String:
	get: return save_folder() + "Nature_guide.json"

# The shipped seeds a new slot is copied from. Never written back.
const PROGRESS_SEED_PATH = "res://Player_Data/Player_Game_Progress.json"
const PLAYER_CURRENT_DATA_SEED_PATH = "res://Player_Data/Player_Current_Data.json"
const OWNED_CARDS_SEED_FOLDER = "res://Player_Data/Player_Owned_Cards/"
const PLAYER_DECKS_SEED_FOLDER = "res://Player_Data/Player_Decks/"
const NATURE_GUIDE_SEED_PATH = "res://Player_Data/Nature_guide.json"

# ============================================================
# INTERIOR SCENE TRANSITIONS
# ============================================================

var last_player_direction: String = "down"

func save_player_direction(direction: String):
	last_player_direction = direction

func get_player_direction() -> String:
	return last_player_direction


# ============================================================
# ============================================================
# There WAS a global `_input` here that swallowed any mouse press arriving within
# 260ms of the last accepted one.
#
# Why the whole idea was wrong: a time window can only ever say "that click came
# too soon", and the symptom the player actually sees - a button that keeps
# firing after they have stopped clicking - is a SLOW SCREEN, not a fast player.
#
# The fix that does work is per-screen and is the opposite shape: a control that
# starts something is held DISABLED until the thing it started is on screen.


func _ready():
	FrostGlass.watch_buttons(get_tree())
	_load_animation_speed()
	_load_display()
	_load_walking_speed()
	_load_rule_settings()
	_load_audio_volumes()     # apply the saved Options music / SFX volume levels to the audio buses

	# The LAST slot played is loaded on boot, before the title screen has asked.
	current_slot = clampi(int(_read_settings().get("last_slot", 1)), 1, SAVE_SLOT_COUNT)
	second_player = _second_is_active(current_slot)
	_ensure_user_data_exists()
	load_progress()

# ============================================================
# ============================================================

func _ensure_user_data_exists():
	DirAccess.make_dir_recursive_absolute(save_folder())
	recover_save_folder(slot_folder(current_slot))


	# Copy Player_Game_Progress.json
	_copy_seed_file(PROGRESS_SEED_PATH, PROGRESS_PATH)

	# Copy Player_Current_Data.json
	_copy_seed_file(PLAYER_CURRENT_DATA_SEED_PATH, PLAYER_CURRENT_DATA_PATH)

	# Copy Player_Owned_Cards folder
	_copy_seed_folder(OWNED_CARDS_SEED_FOLDER, OWNED_CARDS_FOLDER)

	# Player_Decks starts EMPTY (the starter decks are granted, see STARTER DECKS), but
	# the folder must exist for the deck builder to save into.
	DirAccess.make_dir_recursive_absolute(PLAYER_DECKS_FOLDER)
	_copy_seed_folder(PLAYER_DECKS_SEED_FOLDER, PLAYER_DECKS_FOLDER)

	# Copy Nature_guide.json (the Field Guide record)
	_copy_seed_file(NATURE_GUIDE_SEED_PATH, NATURE_GUIDE_PATH)


func _copy_seed_file(seed_path: String, dest_path: String):
	if FileAccess.file_exists(dest_path):
		return
	if not FileAccess.file_exists(seed_path):
		return
	var file = FileAccess.open(seed_path, FileAccess.READ)
	var content = file.get_as_text()
	file.close()
	var write_file = FileAccess.open(dest_path, FileAccess.WRITE)
	write_file.store_string(content)
	write_file.close()


func _copy_seed_folder(seed_folder: String, dest_folder: String):
	if not DirAccess.dir_exists_absolute(seed_folder):
		return
	if not DirAccess.dir_exists_absolute(dest_folder):
		DirAccess.make_dir_recursive_absolute(dest_folder)
	var dir = DirAccess.open(seed_folder)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and not file_name.ends_with(".import"):
			var dest_file = dest_folder + file_name
			if not FileAccess.file_exists(dest_file):
				_copy_seed_file(seed_folder + file_name, dest_file)
		file_name = dir.get_next()
	dir.list_dir_end()

# ============================================================
# SLOT SELECTION — load, new game, delete, summary
# ============================================================
# Called from the title screen's save select.
#
# ── WHY EVERY SWITCH RELOADS ─────────────────────────────────
# `progress` is held in memory for the whole session and save_progress() writes
# the WHOLE dictionary.

## Makes `slot` the live save: seeds anything missing, re-reads it, and remembers it
## as the slot to boot into next time.
func load_slot(slot: int) -> void:
	current_slot = clampi(slot, 1, SAVE_SLOT_COUNT)
	_save_setting_field("last_slot", current_slot)
	second_player = _second_is_active(current_slot)
	_load_person()


## Makes the first or the second player of this slot the live save. The caller saves the one who was active.
func switch_person(second: bool) -> void:
	second_player = second
	write_text_atomic(slot_folder(current_slot) + ACTIVE_PERSON, JSON.stringify({"second": second}))
	_load_person()


func _load_person() -> void:
	# Another save's clock: no banner or hand sweep from the slot played before it.
	last_seen_time = ""
	last_seen_clock_hours = -1.0

	# The guide is cached in memory like `progress` is, so the same rule applies:
	# drop the cache or the next catch writes the other slot's record into this one.
	_nature_guide = {}
	_nature_guide_loaded = false

	_ensure_user_data_exists()
	# Quit part-way through Olly's intro: back to its checkpoint (see INTRO CHECKPOINT).
	_restore_intro_checkpoint()
	load_progress()
	set_ui_theme(str(progress.get("ui_theme", "")))

	# Session state that outlived the slot it described.
	clear_menu_return_state()
	player_position = Vector2.ZERO
	last_interior_scene = ""
	last_player_direction = "down"


## Wipes `slot` back to the shipped seed and makes it the live save.
func start_new_game(slot: int) -> void:
	_delete_folder_recursive(slot_folder(clampi(slot, 1, SAVE_SLOT_COUNT)))
	load_slot(slot)
	progress["trainer_since"] = today_string()
	save_progress()


## Deletes a slot outright.
func delete_slot(slot: int) -> void:
	_delete_folder_recursive(slot_folder(slot))
	if slot == current_slot:
		load_slot(slot)


## True when `slot` holds a game that has been through first-launch setup.
func slot_has_save(slot: int) -> bool:
	var prog := _read_json_dict(slot_folder(slot) + "Player_Game_Progress.json")
	return bool(prog.get("first_launch_complete", false))


## What the save select draws for one slot, read straight off its files without
## loading it.
func get_slot_summary(slot: int) -> Dictionary:
	if not slot_has_save(slot):
		return {}
	return person_summary(slot, _second_is_active(slot))


func person_summary(slot: int, second: bool) -> Dictionary:
	var folder := person_folder(slot, second)
	var prog := _read_json_dict(folder + "Player_Game_Progress.json")
	var current := _read_json_dict(folder + "Player_Current_Data.json")
	return {
		"name":          String(current.get("name", "")),
		"deck":          String(current.get("deck", "")),
		"sprite":        String(current.get("sprite", "")),
		"sleeve":        String(current.get("sleeve", "")),
		"coin":          String(current.get("coin", "")),
		"cash":          prog.get("cash", 0),
		"trainer_since": String(prog.get("trainer_since", "")),
		"map":           String(prog.get("current_scene_path", DEFAULT_START_SCENE)).get_file().get_basename(),
	}


## Today's date as dd/mm/yyyy, from the system clock.
func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%02d/%02d/%04d" % [d["day"], d["month"], d["year"]]


func _delete_folder_recursive(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub in dir.get_directories():
		_delete_folder_recursive(folder + sub + "/")
	for fname in dir.get_files():
		DirAccess.remove_absolute(folder + fname)
	DirAccess.remove_absolute(folder)


# ============================================================
# PROGRESS FILE I/O
# ============================================================

func load_progress():
	# Now the last good copy is recovered.
	var parsed = read_json_with_recovery(PROGRESS_PATH)
	if parsed is Dictionary:
		progress = parsed
	else:
		progress = {"opponents_beaten": [], "cash": 0, "coins": [], "costumes": []}
		save_progress()

	if not progress.has("cash"):
		progress["cash"] = 0
	if not progress.has("coins"):
		progress["coins"] = []
	if not progress.has("costumes"):
		progress["costumes"] = []
	if not progress.has("gifts_received"):
		progress["gifts_received"] = []
	if not progress.has("time_points"):
		progress["time_points"] = 0
	if not progress.has("opponents_beaten_count_total"):
		progress["opponents_beaten_count_total"] = 0
	if not progress.has("time"):
		progress["time"] = "Morning"
	elif progress.get("time") == "Day":
		progress["time"] = "Morning"
	if not progress.has("date"):
		progress["date"] = 1

	if not progress.has("gym_challenge_audience"):
		progress["gym_challenge_audience"] = {}
	if not progress.has("gym_challenge_audience_time"):
		progress["gym_challenge_audience_time"] = ""
	if not progress.has("gym_challenge_audience_date"):
		progress["gym_challenge_audience_date"] = 0
	if not progress.has("gym_challenge_audience_from_plaza"):
		progress["gym_challenge_audience_from_plaza"] = false

	# Story flags are seeded so they are visible in the save file rather than only existing
	# once raised.
	for unlock_opponent in OPPONENT_FLAG_UNLOCKS:
		var unlock_flag: String = OPPONENT_FLAG_UNLOCKS[unlock_opponent]
		if not progress.has(unlock_flag):
			progress[unlock_flag] = unlock_opponent in progress.get("opponents_beaten", [])

	# False when missing: this flag is what makes a slot count as a save on the title
	# screen (slot_has_save), so a progress file without it must read as unfinished.
	if not progress.has("first_launch_complete"):
		progress["first_launch_complete"] = false

	# Migrate old met_npcs dict to npc_interactions array
	if not progress.has("npc_interactions"):
		var old = progress.get("met_npcs", {})
		progress["npc_interactions"] = old.keys()
		progress.erase("met_npcs")

	# Kept in step with the "sleeves" array in Player_Data/Player_Game_Progress.json, which is
	# what a brand-new save actually copies -- this branch only catches a save made before the
	# key existed.
	if not progress.has("sleeves"):
		progress["sleeves"] = STARTER_SLEEVES.duplicate()

	save_progress()

## MEDALS: set whenever something that could earn a medal was written (progress saved, cards given or
## opened).
var medals_dirty: bool = true

func save_progress():
	medals_dirty = true
	if _save_hold > 0:
		_save_pending = true   # written once, by the release_saves() that ends the batch
		return
	write_text_atomic(PROGRESS_PATH, JSON.stringify(progress, "\t"))


var _save_hold: int = 0
var _save_pending: bool = false

func hold_saves() -> void:
	_save_hold += 1

func release_saves() -> void:
	_save_hold = maxi(_save_hold - 1, 0)
	if _save_hold == 0 and _save_pending:
		_save_pending = false
		save_progress()


## Writes `text` to `path` so a crash, power cut or full disk part-way through can never leave a half-written file:
## the new text goes to "<path>.tmp" first and is only swapped in once it is complete; the copy it replaces is kept
## as "<path>.bak" (one save old). read_json_with_recovery() reads them back.
func write_text_atomic(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("GameState: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(text)
	f.close()
	var bak := path + ".bak"
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("GameState: cannot move %s into place (%s)" % [tmp, error_string(err)])
		return false
	return true


## Only files with a backup beside them are parsed.
func recover_save_folder(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub in dir.get_directories():
		recover_save_folder(folder.path_join(sub) + "/")
	var mains: Dictionary = {}
	for fname in dir.get_files():
		if fname.ends_with(".json.bak") or fname.ends_with(".json.tmp"):
			mains[fname.substr(0, fname.length() - 4)] = true
	for main_name in mains:
		read_json_with_recovery(folder.path_join(main_name))

## An unreadable file is set aside as "<path>.corrupt" rather than lost, and the recovered copy is put back in its
## place. null when nothing usable exists.
func read_json_with_recovery(path: String) -> Variant:
	var main_exists := FileAccess.file_exists(path)
	if main_exists:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary or parsed is Array:   # deck files are Arrays
			return parsed
	for alt in [path + ".tmp", path + ".bak"]:
		if not FileAccess.file_exists(alt):
			continue
		var text := FileAccess.get_file_as_string(alt)
		var recovered = JSON.parse_string(text)
		if recovered is Dictionary or recovered is Array:
			push_warning("GameState: %s was %s - recovered the save from %s" % [path, "unreadable" if main_exists else "missing", alt.get_file()])
			if main_exists:
				var corrupt := path + ".corrupt"
				if FileAccess.file_exists(corrupt):
					DirAccess.remove_absolute(corrupt)
				DirAccess.rename_absolute(path, corrupt)
			var w := FileAccess.open(path, FileAccess.WRITE)
			if w != null:
				w.store_string(text)
				w.close()
			return recovered
	if main_exists:
		push_error("GameState: %s is unreadable and no backup exists" % path)
		DirAccess.copy_absolute(path, path + ".corrupt")
	return null

# ============================================================
# NEW-GAME ANSWERS — familiarity + Hard Mode
# ============================================================
# Asked once, on the new-game setup screen, and locked for the life of the save.
# Each familiarity answer picks an INTRO PROFILE: everything about how this save's
# story opens.
#   call_id       the taxi-ride phone call (Phone_Calls.json id)
#   start_date    the day the taxi brings the player home, and start_time when: Bedtime
#   start_time    (then the bed is the only way forward, and only the late-night cast is
#                 out) or Evening ("rules", where Olly comes straight round). HIDDEN from
#                 the player.
#   wake_time     what the first sleep wakes up to
#   olly_meets    "door": Olly runs up when the player first leaves the house the next
#                 day; "taxi": he runs up the moment the taxi call ends, outside the house
#   sleep_prompt  the bed's question on the arrival night ("" = the usual prompt)
#   deck_kind     what Olly hands over: "basic" (Basic Starter Deck), "starter"
#                 (a pick of "<pair> Starter Deck"), "advanced" (a pick of "<pair> Deck")
#                 or "packs" (Hard Mode: draft packs and build a deck)
#   olly_deck     Olly's deck against the player's pick: "weak", "strong", or a deck name
#   tutorial      the tutorial mode of Olly's match: "newby", "rules" or "" (none)
#   olly_cash     Olly's cash reward (the usual x3 first-win multiplier applies, except
#                 in Hard Mode, which never multiplies)
#   olly_coin     the coin Olly gives, "" for none
#   olly_prizes   prize cards in Olly's match
#   olly_retry    true = a loss restarts the match until the player wins
#   olly_stack    true = Olly's opening is fixed (Tutorial_Director "OLLY'S OPENING")
#   board_labels  the Options "Board labels" default this answer starts with
# Hard Mode is only offered with "expert" and swaps in HARD_MODE_PROFILE's fields.

const FAMILIARITY_NEW    := "new"      # I'm completely new
const FAMILIARITY_RULES  := "rules"    # I know the rules a bit
const FAMILIARITY_PLAYED := "played"   # I've played a Pokémon TCG game before
const FAMILIARITY_EXPERT := "expert"   # I'm an experienced player

const SLEEP_PROMPT_TOURNAMENT := "I should definitely go to sleep now, the tournament was so good I can't wait to get my hands on some cards myself tomorrow."

const INTRO_PROFILES := {
	FAMILIARITY_NEW: {
		"call_id": "intro_call_new", "start_date": 0, "start_time": "Bedtime", "wake_time": "Morning",
		"olly_meets": "door",
		"sleep_prompt": SLEEP_PROMPT_TOURNAMENT, "deck_kind": "basic",
		"olly_deck": "Basic Battle Deck", "tutorial": "newby", "board_labels": true,
		"olly_cash": 50, "olly_coin": "Eevee Silver 2", "olly_prizes": 4, "olly_retry": true,
	},
	FAMILIARITY_RULES: {
		"call_id": "intro_call_rules", "start_date": 1, "start_time": "Evening", "wake_time": "Morning",
		"olly_meets": "taxi",
		"sleep_prompt": "", "deck_kind": "starter",
		"olly_deck": "weak", "tutorial": "rules", "board_labels": true,
		"olly_cash": 100, "olly_coin": "Eevee Silver 2", "olly_prizes": 4, "olly_retry": true,
	},
	FAMILIARITY_PLAYED: {
		"call_id": "intro_call_played", "start_date": 1, "start_time": "Bedtime", "wake_time": "Morning",
		"olly_meets": "door",
		"sleep_prompt": SLEEP_PROMPT_TOURNAMENT, "deck_kind": "advanced",
		"olly_deck": "weak", "tutorial": "", "board_labels": false,
		"olly_cash": 150, "olly_coin": "", "olly_prizes": 4, "olly_retry": false, "olly_stack": true,
	},
	FAMILIARITY_EXPERT: {
		"call_id": "intro_call_expert", "start_date": 2, "start_time": "Bedtime", "wake_time": "Morning",
		"olly_meets": "door",
		"sleep_prompt": "", "deck_kind": "advanced",
		"olly_deck": "strong", "tutorial": "", "board_labels": false,
		"olly_cash": 150, "olly_coin": "", "olly_prizes": 4, "olly_retry": false, "olly_stack": true,
	},
}
const HARD_MODE_PROFILE := {
	"call_id": "intro_call_hard", "deck_kind": "packs", "olly_deck": "Let me test ya",
	"olly_cash": 500, "olly_coin": "", "olly_prizes": 6, "olly_retry": false, "olly_stack": false,
}


func get_familiarity() -> String:
	return progress.get("familiarity", FAMILIARITY_NEW)


func is_hard_mode() -> bool:
	return progress.get("hard_mode", false)


## This save's intro profile (see INTRO_PROFILES), with Hard Mode's fields applied.
func get_intro_profile() -> Dictionary:
	var profile: Dictionary = (INTRO_PROFILES.get(get_familiarity(),
		INTRO_PROFILES[FAMILIARITY_NEW]) as Dictionary).duplicate()
	if is_hard_mode():
		profile.merge(HARD_MODE_PROFILE, true)
	return profile


## Records the new-game answers and sets the clock to the arrival night.
func apply_new_game_answers(familiarity: String, hard_mode: bool) -> void:
	progress["familiarity"] = familiarity
	# Hard Mode is only ever offered to the "experienced" answer.
	progress["hard_mode"] = hard_mode and familiarity == FAMILIARITY_EXPERT
	var profile := get_intro_profile()
	progress["date"] = profile["start_date"]
	progress["time"] = profile["start_time"]
	# Board labels default from the answer: on for the two learning profiles, off for
	# the two that already know the game.
	set_board_labels("on" if bool(profile.get("board_labels", true)) else "off")
	# Only a bedtime arrival is shut in until bed; an evening one is out with Olly at once.
	if profile["start_time"] == "Bedtime":
		progress[ARRIVAL_NIGHT_KEY] = true


# ============================================================
# THE ARRIVAL NIGHT — from the taxi to the first sleep
# ============================================================
# True from the new game until the player first goes to bed.
const ARRIVAL_NIGHT_KEY := "arrival_night"
const ARRIVAL_DOOR_TEXT := "I'm too tired and it's way too late to go back out now! I really need to go to bed..."

const BED_SLEEP_PROMPT_DEFAULT := "Should I go to sleep now?"
# Added to the usual prompt on the night of that date.
const BED_SLEEP_PROMPT_NIGHT_EXTRAS: Dictionary = {
	1: "Hopefully the beach is open tomorrow.",
	2: "The SS Anne docks tomorrow. I've never seen it with my own eyes!",
	3: "Hopefully the forest will be open again in the morning.",
	8: "The Gym Plaza opens in the morning, and I can finally register for the Gym Hero Challenge.",
	12: "The Gym Hero Challenge starts tomorrow!"
}


func is_arrival_night() -> bool:
	return bool(progress.get(ARRIVAL_NIGHT_KEY, false))


## What the bed asks tonight.
func sleep_prompt_text() -> String:
	if is_arrival_night():
		var custom: String = get_intro_profile().get("sleep_prompt", "")
		if custom != "":
			return custom
	if GymChampionCutscene.credits_due():
		return GymChampionCutscene.BED_PROMPT
	var extra: String = BED_SLEEP_PROMPT_NIGHT_EXTRAS.get(get_date(), "") if Travel.in_harbour() else ""
	if extra != "":
		return BED_SLEEP_PROMPT_DEFAULT + " " + extra
	return BED_SLEEP_PROMPT_DEFAULT


## Sleeps through to the next day.
func sleep_until_next_day() -> void:
	var wake := "Morning"
	if is_arrival_night():
		wake = str(get_intro_profile().get("wake_time", "Morning"))
		progress.erase(ARRIVAL_NIGHT_KEY)
	advance_time("Morning")
	if wake != "Morning":
		progress["time"] = wake
		save_progress()


# ============================================================
# OLLY'S INTRO — the decks he hands over and the deck he plays
# ============================================================
# The decks ship in res://Player_Data/Starter_Decks/ (a new save owns no deck until
# Olly gives one).

const STARTER_DECKS_FOLDER := "res://Player_Data/Starter_Decks/"
const STARTER_DECK_BASIC   := "Basic Starter Deck"
# The three pair decks, by name stem.
const STARTER_DECK_PAIRS: Array = ["Water Fight", "Grass Psy", "Fire Shock"]
# Olly's pick against the player's: "weak" is the one the player's deck beats.
const OLLY_DECK_WEAK := {"Fire Shock": "Grass Psy", "Water Fight": "Fire Shock", "Grass Psy": "Water Fight"}
const OLLY_DECK_STRONG := {"Fire Shock": "Water Fight", "Water Fight": "Grass Psy", "Grass Psy": "Fire Shock"}
const HARD_MODE_DRAFT_PACKS := [
	"base1_a", "base1_b", "base1_c", "base1_a",
	"base2_a", "base2_b", "base2_c", "base2_a",
	"base3_a", "base3_b", "base3_c", "base3_a",
]

# The one-off bonus packs Olly hands over after the match.
const FIXED_PACKS := {
	# Newby: Farfetch'd x2, Starmie x2, Dugtrio x2, Raticate x2, Bulbasaur x2, Ivysaur, Abra x2,
	# Kadabra, Maintenance, Pokedex, Energy Retrieval, Double Colorless Energy.
	"starter1_a": ["base1-27", "base1-27", "base1-64", "base1-64", "base1-19", "base1-19",
		"base1-40", "base1-40", "base1-44", "base1-44", "base1-30", "base1-43", "base1-43",
		"base1-32", "base1-83", "base1-87", "base1-81", "base1-96"],
	# "rules", by the pair picked: the evolutions the Starter Deck is missing next to the full Deck.
	"bonus1_a": ["base1-46", "base1-24", "base1-24", "base1-28", "base1-23", "base1-23",
		"base1-58", "base1-14", "base1-14", "base1-53", "base1-9", "base1-9"],
	# Water Fight: Squirtle, Wartortle x2, Staryu, Starmie x2, Machop, Machoke x2, Diglett, Dugtrio x2.
	"bonus1_b": ["base1-63", "base1-42", "base1-42", "base1-65", "base1-64", "base1-64",
		"base1-52", "base1-34", "base1-34", "base1-47", "base1-19", "base1-19"],
	# Grass Psy: Bulbasaur, Ivysaur x2, Nidoran M, Nidorino x2, Abra, Kadabra x2, Drowzee, Tangela x2.
	"bonus1_c": ["base1-44", "base1-30", "base1-30", "base1-55", "base1-37", "base1-37",
		"base1-43", "base1-32", "base1-32", "base1-49", "base1-66", "base1-66"],
}
# Which bonus pack goes with which pair ("rules" only; "new" always gets starter1_a).
const BONUS_PACK_FOR_PAIR := {"Fire Shock": "bonus1_a", "Water Fight": "bonus1_b", "Grass Psy": "bonus1_c"}

## Set by Olly's Hard Mode intro before it opens the deck builder: the map to go back to
## once the drafted deck is saved.
var draft_deck_return_scene: String = ""

## The Marker2D (at the scene root) the next map puts the player on, for arrivals that come through
## no door: Travel.gd.
var arrive_at_marker: String = ""

## Overlaid on the opponent's character-file entry by the match intro, the match and the
## outro, so a story battle can change its deck, prizes and rewards for one fight (Olly's
## intro).
var forced_opponent_overrides: Dictionary = {}

## Set when the newby player wins Olly's scripted match: their NEXT match plays the key
## tips (Tutorial_Director "tips" mode), which clears it when that match ends.
const TUTORIAL_TIPS_KEY := "tutorial_tips_next_match"

## "Fire Shock" etc. -- the player's pair, once Olly's deck choice is made.
const INTRO_PAIR_KEY := "intro_deck_pair"
## Raised when Olly's match is over.
const INTRO_DONE_FLAG := "olly_intro_done"


func intro_deck_suffix() -> String:
	return " Starter Deck" if get_intro_profile().get("deck_kind", "") == "starter" else " Deck"


## The deck Olly plays in his intro match, for the pair the player picked.
func olly_intro_deck() -> String:
	var profile := get_intro_profile()
	var spec: String = profile.get("olly_deck", "")
	var pair: String = progress.get(INTRO_PAIR_KEY, "")
	match spec:
		"weak":
			return OLLY_DECK_WEAK.get(pair, "Fire Shock") + intro_deck_suffix()
		"strong":
			return OLLY_DECK_STRONG.get(pair, "Fire Shock") + intro_deck_suffix()
	return spec


## Olly's own pair as the full Deck once the intro is over: the one he played against the
## player's pair (the strong one when his intro deck wasn't a pair), Water Fight if the
## player never picked a pair.
func olly_pair_deck() -> String:
	var pair: String = progress.get(INTRO_PAIR_KEY, "")
	if not OLLY_DECK_STRONG.has(pair):
		return "Water Fight Deck"
	var table: Dictionary = OLLY_DECK_WEAK if get_intro_profile().get("olly_deck", "") == "weak" else OLLY_DECK_STRONG
	return str(table[pair]) + " Deck"


## Story opponents whose deck depends on the save: the constants file holds a stand-in
## (MapManager swaps it in when they spawn and passes it to the match).
const OLLY_PAIR_OPPONENTS := ["Olly 4"]

func story_deck(opponent_name: String, deck: String) -> String:
	if opponent_name in OLLY_PAIR_OPPONENTS:
		return olly_pair_deck()
	if opponent_name == SilverMorningCutscene.ELLIE:
		return SilverMorningCutscene.ellie_deck()
	return deck


## The deck's cards as a give_cards() string, basic Energy left out: no owned-cards
## file tracks basic Energy (it is unlimited, from the deck builder's energy section).
func starter_deck_card_csv(deck_name: String) -> String:
	return _deck_file_csv(STARTER_DECKS_FOLDER + deck_name + ".json")


func is_basic_energy_id(card_id: String) -> bool:
	return ENERGY_STYLES.values().any(func(ids: Array) -> bool: return card_id in ids)


func _deck_file_csv(path: String) -> String:
	var deck = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not deck is Array:
		push_error("GameState: no deck " + path)
		return ""
	var ids: PackedStringArray = []
	for entry in deck:
		var id := String(entry.get("id", ""))
		if id == "" or is_basic_energy_id(id):
			continue
		for i in int(entry.get("count", 0)):
			ids.append(id)
	return ", ".join(ids)


## Gives the deck's cards, saves the deck into this slot and makes it the active one.
func grant_starter_deck(deck_name: String) -> void:
	if grant_deck_file(STARTER_DECKS_FOLDER + deck_name + ".json", deck_name):
		update_current_data({"deck": deck_name})


## The story can't turn a match down: a deck a trade has left short is swapped for one that can be played.
func pick_up_a_playable_deck() -> void:
	var playable := func(deck_name: String) -> bool:
		return DeckValidationHelper.deck_problem(PLAYER_DECKS_FOLDER + deck_name + ".json") == ""
	if playable.call(str(current_data().get("deck", ""))):
		return
	for file_name in DirAccess.get_files_at(PLAYER_DECKS_FOLDER):
		if file_name.ends_with(".json") and playable.call(file_name.get_basename()):
			update_current_data({"deck": file_name.get_basename()})
			return
	var spare := str(progress.get(SilverMorningCutscene.DECK_KEY, "Fire Shock Starter Deck"))
	write_text_atomic(PLAYER_DECKS_FOLDER + spare + ".json", FileAccess.get_file_as_string(STARTER_DECKS_FOLDER + spare + ".json"))
	update_current_data({"deck": spare})


## Gives the cards of the deck file at `path` and saves it into this slot as `deck_name`,
## unless the player already has a deck of that name.
func grant_deck_file(path: String, deck_name: String) -> bool:
	var csv := _deck_file_csv(path)
	if csv == "":
		return false
	give_cards(csv)
	DirAccess.make_dir_recursive_absolute(PLAYER_DECKS_FOLDER)
	var target := PLAYER_DECKS_FOLDER + deck_name + ".json"
	if not FileAccess.file_exists(target):
		var out := FileAccess.open(target, FileAccess.WRITE)
		if out != null:
			out.store_string(FileAccess.get_file_as_string(path))
			out.close()
	return true


# ============================================================
# INTRO CHECKPOINT — quitting Olly's intro part-way puts it back
# ============================================================
# The intro has two checkpoints and nothing in between counts: stepping outside to meet
# Olly (OllyIntroCutscene start), and the match being decided (won, or lost for good).
#
# A checkpoint is a COPY of the slot's save files -- progress (which holds the map and
# position), current data, owned cards and decks -- in INTRO_CHECKPOINT_DIR.

const INTRO_CHECKPOINT_DIR := "_intro_checkpoint/"
## Set in a checkpoint's copy of progress: Olly runs up again on load, wherever the
## player stands (see OllyIntroCutscene.should_run).
const INTRO_RESTART_KEY := "olly_intro_restart"


func _intro_checkpoint_folder() -> String:
	return save_folder() + INTRO_CHECKPOINT_DIR


## Snapshots the slot as it stands now.
func save_intro_checkpoint(restart_scene: bool) -> void:
	save_progress()
	var cp := _intro_checkpoint_folder()
	_delete_folder_recursive(cp)
	DirAccess.make_dir_recursive_absolute(cp + "Player_Owned_Cards")
	DirAccess.make_dir_recursive_absolute(cp + "Player_Decks")
	var snapshot: Dictionary = progress.duplicate(true)
	if restart_scene:
		snapshot[INTRO_RESTART_KEY] = true
	var f := FileAccess.open(cp + "Player_Game_Progress.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(snapshot, "	"))
	f.close()
	DirAccess.copy_absolute(PLAYER_CURRENT_DATA_PATH, cp + "Player_Current_Data.json")
	for pair in [[OWNED_CARDS_FOLDER, cp + "Player_Owned_Cards/"], [PLAYER_DECKS_FOLDER, cp + "Player_Decks/"]]:
		_copy_folder_files(pair[0], pair[1])


## The match is decided: the checkpoint is spent.
func clear_intro_checkpoint() -> void:
	_delete_folder_recursive(_intro_checkpoint_folder())


func has_intro_checkpoint() -> bool:
	return FileAccess.file_exists(_intro_checkpoint_folder() + "Player_Game_Progress.json")


## Puts the checkpoint's files back over the slot (called before load_progress()).
func _restore_intro_checkpoint() -> void:
	if not has_intro_checkpoint():
		return
	var cp := _intro_checkpoint_folder()
	DirAccess.copy_absolute(cp + "Player_Game_Progress.json", PROGRESS_PATH)
	DirAccess.copy_absolute(cp + "Player_Current_Data.json", PLAYER_CURRENT_DATA_PATH)
	for pair in [[cp + "Player_Owned_Cards/", OWNED_CARDS_FOLDER], [cp + "Player_Decks/", PLAYER_DECKS_FOLDER]]:
		_delete_folder_recursive(pair[1])
		DirAccess.make_dir_recursive_absolute(pair[1])
		_copy_folder_files(pair[0], pair[1])


func _copy_folder_files(from: String, to: String) -> void:
	var dir := DirAccess.open(from)
	if dir == null:
		return
	for f in dir.get_files():
		DirAccess.copy_absolute(from + f, to + f)


## True once this slot has at least one saved deck.
func has_saved_deck() -> bool:
	var dir := DirAccess.open(PLAYER_DECKS_FOLDER)
	if dir == null:
		return false
	for f in dir.get_files():
		if f.ends_with(".json"):
			return true
	return false


# ============================================================
# TIME ADVANCE — the points that move the clock on
# ============================================================
# Every slot has a points target (time_points_to_advance).
#
# The clock face: a slot is 4 hours, so a 40-point slot is 10 points an hour.
#
# Days 1 and 2: only a FIRST win scores.
#
# Best of 3: each game won scores +10 against an opponent not yet beaten or +6 against one
# already beaten, each game lost scores +4, then the series result scores the same as a single
# match (first win +10, rematch win +6, loss +4).

const TIME_POINTS_DAY_1 := 20               # 2 first wins
const TIME_POINTS_DAY_2 := 30               # 3 first wins
const TIME_POINTS_PER_SLOT := 40            # day 3 on: 4 first wins, 7 rematches or 10 losses

const TIME_POINTS_FIRST_WIN := 10
const TIME_POINTS_REMATCH_WIN := 6
const TIME_POINTS_LOSS := 4
const TIME_POINTS_FORFEIT := 3              # 14 forfeits a slot
const TIME_POINTS_FISH := 1
const TIME_POINTS_PACK := 1                 # each pack opened, weighted or not
const TIME_POINTS_SERIES_NEW_GAME_WIN := 10 # each game won in a best of 3 against a new opponent
const TIME_POINTS_SERIES_GAME_WIN := 6      # each game won in a best of 3 against a beaten opponent
const TIME_POINTS_SERIES_GAME_LOSS := 4     # each game lost in a best of 3

func time_points_to_advance(date: int = -1) -> int:
	if date < 0:
		date = get_date()
	if date <= 1:
		return TIME_POINTS_DAY_1
	if date == 2:
		return TIME_POINTS_DAY_2
	return TIME_POINTS_PER_SLOT


func get_time_points() -> int:
	return int(progress.get("time_points", 0))


## Nothing scores on the café morning (fish, packs, anything): see score_cafe_morning_battle().
func add_time_points(amount: int) -> void:
	if CafeBreakfastCutscene.is_active() or ForestReopening.holding() or SilverStory.holding():
		return
	var total: int = get_time_points() + amount
	# Registration morning (day 3) before the TCG Tracker App: the clock stops at
	# TownHallTrioCutscene.MORNING_POINTS_CAP (10am) - the Town Hall is the only way on.
	if TownHallTrioCutscene.morning_locked():
		total = maxi(get_time_points(), mini(total, TownHallTrioCutscene.MORNING_POINTS_CAP))
	progress["time_points"] = total
	save_progress()


# ---- The café morning (day 2, every start but Expert) -----------------------------------------
## Olly + Ellie + Alexander = 30 = the whole day-2 slot.
const TIME_POINTS_CAFE_BATTLE := 10
const CAFE_MORNING_BATTLERS := ["Olly", "Ellie", "Alexander"]

## The outro's scoring call for a finished match on the café morning: Olly (outside the house on
## "played", or at the café), Ellie or Alexander score TIME_POINTS_CAFE_BATTLE, anyone else nothing.
func score_cafe_morning_battle() -> void:
	if not CafeBreakfastCutscene.is_active():
		return
	if not (battle_display_name(current_opponent_name) in CAFE_MORNING_BATTLERS):
		return
	progress["time_points"] = mini(get_time_points() + TIME_POINTS_CAFE_BATTLE, time_points_to_advance())
	save_progress()


## From day 3, like fish.
func add_pack_opened_time() -> void:
	if extras_advance_time():
		add_time_points(TIME_POINTS_PACK)


## Until the player registers on morning 3 everything is still capped at
## TownHallTrioCutscene.MORNING_POINTS_CAP by add_time_points().
func extras_advance_time() -> bool:
	return every_match_advances_time()


## True when enough points have built up to move into the next slot. Never on the café morning:
## only the café scene moves that morning on, straight to the afternoon with the points zeroed.
func time_slot_change_due() -> bool:
	if CafeBreakfastCutscene.is_active() or TownHallTrioCutscene.morning_locked() \
			or ForestReopening.holding() or SilverStory.holding():
		return false
	return get_time() != "Bedtime" and get_time_points() >= time_points_to_advance()


## Moves through as many slots as the points pay for and keeps what is left over. Returns true
## if the slot changed. A big best of 3 at the end of a slot lands part-way into the next one.
func settle_time_points() -> bool:
	var moved := false
	while time_slot_change_due():
		var spare: int = get_time_points() - time_points_to_advance()
		advance_time()   # zeroes the points, so they go back on afterwards
		progress["time_points"] = spare
		moved = true
	if moved:
		save_progress()
	return moved


# ---- The clock face -----------------------------------------------------------------------
## The hour each slot starts, counted from midnight of the day it began: 24 = 12am, 26 = 2am.
const CLOCK_SLOT_START := {"Morning": 8.0, "Afternoon": 12.0, "Evening": 16.0, "Night": 20.0, "Bedtime": 24.0}
const CLOCK_HOURS_PER_SLOT := 4.0
const CLOCK_LATEST_HOUR := 31.9
const FISHING_LAST_HOUR := 26.0


## The time right now in hours (9.8 = 9:48am, 25.0 = 1am).
func clock_hours() -> float:
	var time := get_time()
	var start: float = CLOCK_SLOT_START.get(time, 8.0)
	var hours: float = start + CLOCK_HOURS_PER_SLOT * float(get_time_points()) / float(time_points_to_advance())
	if time == "Bedtime":
		return minf(hours, CLOCK_LATEST_HOUR)
	return minf(hours, start + CLOCK_HOURS_PER_SLOT)


## The most whole time points that do not pass `hours` in the slot it falls in.
func points_at(hours: float) -> int:
	var slot := clock_slot_at(hours)
	var target := time_points_to_advance()
	var points := maxi(int(floor((hours - float(CLOCK_SLOT_START[slot])) / CLOCK_HOURS_PER_SLOT * float(target) + 0.0001)), 0)
	return points if slot == "Bedtime" else mini(points, target - 1)   # never the next slot's first point


## Puts the day and the clock straight to `date` at `hours`.
func set_clock(date: int, hours: float) -> void:
	progress["date"] = date
	progress["time"] = clock_slot_at(hours)
	progress["time_points"] = points_at(hours)
	save_progress()


## The slot an hour value falls in.
static func clock_slot_at(hours: float) -> String:
	if hours >= 24.0:
		return "Bedtime"
	if hours >= 20.0:
		return "Night"
	if hours >= 16.0:
		return "Evening"
	if hours >= 12.0:
		return "Afternoon"
	return "Morning"


## "8am", "12pm", "12am", "1am".
static func clock_label(hours: float) -> String:
	var hour: int = int(floor(hours)) % 24
	var suffix := "am" if hour < 12 else "pm"
	var shown: int = hour % 12
	return "%d%s" % [12 if shown == 0 else shown, suffix]


func fishing_too_late() -> bool:
	return clock_hours() >= FISHING_LAST_HOUR


## True from day 3, when fish and every match result start to score.
func every_match_advances_time(date: int = -1) -> bool:
	if date < 0:
		date = get_date()
	return date >= 3


## Called by the outro once per finished match or series.
func score_match_for_time(won: bool, new_opponent: bool, forfeited: bool, series_results: Array) -> void:
	var points: int = _match_time_points(won, new_opponent, forfeited, series_results)
	if points > 0:
		add_time_points(points)


func _match_time_points(won: bool, new_opponent: bool, forfeited: bool, series_results: Array) -> int:
	var first_win: bool = won and new_opponent
	if not every_match_advances_time():
		return TIME_POINTS_FIRST_WIN if first_win else 0
	if forfeited:
		return _series_games_points(series_results, new_opponent) + TIME_POINTS_FORFEIT
	var result_points: int = TIME_POINTS_FIRST_WIN if is_hard_mode() else TIME_POINTS_LOSS
	if first_win:
		result_points = TIME_POINTS_FIRST_WIN
	elif won:
		result_points = TIME_POINTS_REMATCH_WIN
	return _series_games_points(series_results, new_opponent) + result_points


func _series_games_points(series_results: Array, new_opponent: bool) -> int:
	var game_win: int = TIME_POINTS_SERIES_NEW_GAME_WIN if new_opponent else TIME_POINTS_SERIES_GAME_WIN
	var total := 0
	for result in series_results:
		total += game_win if result == "win" else TIME_POINTS_SERIES_GAME_LOSS
	return total


func mark_first_launch_complete() -> void:
	progress["first_launch_complete"] = true
	_reset_all_owned_cards()
	progress["packs_unlocked"] = []
	save_progress()

func _reset_all_owned_cards() -> void:
	var dir := DirAccess.open(OWNED_CARDS_FOLDER)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with("_player_owned_cards.json"):
			var path := OWNED_CARDS_FOLDER + fname
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				var data = JSON.parse_string(f.get_as_text())
				f.close()
				if data is Dictionary and data.has("owned_cards"):
					for entry in data["owned_cards"]:
						entry["owned"] = 0
					write_text_atomic(path, JSON.stringify(data, "\t"))
		fname = dir.get_next()
	dir.list_dir_end()


# ============================================================
# CASH
# ============================================================

func get_cash() -> int:
	return progress.get("cash", 1000)

## `earned` false for cheats / debug sets so they don't count toward the Fat Wallet medal.
func add_cash(amount: int, earned: bool = true) -> void:
	progress["cash"] = get_cash() + amount
	if amount > 0 and earned and not test_match_mode:
		progress["cash_earned_total"] = int(progress.get("cash_earned_total", 0)) + amount   # MedalData: cash earned
	save_progress()

## MEDALS: a lifetime counter (coin_flips_total, prizes_taken_total ...).
func bump_counter(key: String, amount: int = 1) -> void:
	if test_match_mode or autotest != null:
		return
	progress[key] = int(progress.get(key, 0)) + amount

## MEDALS: called once per finished match (each game of a Best-of-3) with what the match proved: { "archetypes":
## ["type:Fire", "leader:Brock"], "flawless": bool, "deckout": bool, "stats": MatchStats.to_dict }.
func record_medal_match(won: bool, info: Dictionary) -> void:
	if test_match_mode or autotest != null or not won:
		return
	record_match_feats(info.get("stats", {}))
	var tallies: Dictionary = progress.get("archetype_wins", {})
	for key in info.get("archetypes", []):
		tallies[String(key)] = int(tallies.get(String(key), 0)) + 1
	progress["archetype_wins"] = tallies
	if bool(info.get("flawless", false)):
		progress["flawless_wins_total"] = int(progress.get("flawless_wins_total", 0)) + 1
	if bool(info.get("deckout", false)):
		progress["deckout_wins_total"] = int(progress.get("deckout_wins_total", 0)) + 1
	save_progress()

## Flawless Victories medal: both players must start with at least this many Prize cards.
const FLAWLESS_MIN_PRIZES := 4
const BONUS_COUNTS_KEY := "bonus_counts" # progress: "<bonus id>:<tier>" -> how many WON games reached that tier
const MATCH_BEST_KEY := "match_best"     # progress: stat -> best single WON game (flips_heads, flips_tails)
const MATCH_TOTALS_KEY := "match_totals" # progress: stat -> running total over WON games

## MATCH FEATS medals (Medals.json group "Match Feats", read by MedalData "bonus:" / "best:" / "total:" stats).
func record_match_feats(stats: Dictionary) -> void:
	if stats.is_empty():
		return
	var counts: Dictionary = progress.get(BONUS_COUNTS_KEY, {})
	for b in League.game_bonuses(stats):
		for tier in range(1, int(b["tier"]) + 1):
			var key := "%s:%d" % [String(b["id"]), tier]
			counts[key] = int(counts.get(key, 0)) + 1
	progress[BONUS_COUNTS_KEY] = counts
	var heads := int(stats.get("flips_heads", 0))
	var tails := int(stats.get("flips_total", 0)) - heads
	var mb: Dictionary = progress.get(MATCH_BEST_KEY, {})
	mb["flips_heads"] = maxi(int(mb.get("flips_heads", 0)), heads)
	mb["flips_tails"] = maxi(int(mb.get("flips_tails", 0)), tails)
	progress[MATCH_BEST_KEY] = mb
	var inflicted := 0
	for v in (stats.get("inflicts", {}) as Dictionary).values():
		inflicted += int(v)
	var tot: Dictionary = progress.get(MATCH_TOTALS_KEY, {})
	var add := {"healed": int(stats.get("healed", 0)), "multi_ko_points": League.multi_ko_points(stats),
			"evolutions": League.evolutions(stats), "sniper_kos": int(stats.get("sniper_kos", 0)),
			"poison_kos": int(stats.get("poison_kos", 0)), "burn_kos": int(stats.get("burn_kos", 0)),
			"inflicts": inflicted}
	for k in add.keys():
		tot[k] = int(tot.get(k, 0)) + int(add[k])
	progress[MATCH_TOTALS_KEY] = tot

# ============================================================
# LEAGUE POINTS (see League.gd / League_Config.json)
# ============================================================
# One wallet per league id, in progress["leagues"][id]: lp = SPENDABLE League Points, xp = lifetime LP earned
# (drives the League Rank; spending never lowers it), rank_claimed = the highest rank whose Town Hall reward has
# been handed over.

#
# Celeste Harbour plays in the "base" league, Port Silver in "neo", Goldridge in "gold" and Southern Island in "island"; "" in the calls below = the one of the
# region the player is in.

## The league is live (points paid, shown, spent) once the player has registered with it.
func league_active() -> bool:
	match League.current():
		League.ISLAND:
			return IslandStory.entered()
		League.NEO:
			return has_flag(League.NEO_FLAG)
		League.GOLD:
			return has_flag(League.GOLD_FLAG)
		League.EX:
			return has_flag(League.EX_FLAG)
	return has_item("Map")   # MapManager.TRACKER_ITEM

func _league_wallet(league_id: String = "") -> Dictionary:
	if league_id == "":
		league_id = League.current()
	var all: Dictionary = progress.get("leagues", {})
	if not all.has(league_id):
		all[league_id] = {"lp": 0, "xp": 0, "rank_claimed": 1}
	progress["leagues"] = all
	return all[league_id]

func league_lp(league_id: String = "") -> int:
	return int(_league_wallet(league_id).get("lp", 0))

func league_xp(league_id: String = "") -> int:
	return int(_league_wallet(league_id).get("xp", 0))

func league_rank(league_id: String = "") -> int:
	return League.rank_for_xp(league_xp(league_id))

## Adds earned LP (spendable AND toward the rank).
func league_add(amount: int, league_id: String = "") -> int:
	var before := league_rank(league_id)
	if amount > 0:
		var w := _league_wallet(league_id)
		w["lp"] = int(w.get("lp", 0)) + amount
		w["xp"] = int(w.get("xp", 0)) + amount
		save_progress()
	return before

## Spends LP (a shop).
func league_spend(amount: int, league_id: String = "") -> bool:
	var w := _league_wallet(league_id)
	if int(w.get("lp", 0)) < amount:
		return false
	w["lp"] = int(w["lp"]) - amount
	save_progress()
	return true

## Highest rank whose Town Hall reward has been claimed (rank-up rewards are claimed by returning to the Town Hall).
func league_rank_claimed(league_id: String = "") -> int:
	return int(_league_wallet(league_id).get("rank_claimed", 1))

func league_set_rank_claimed(rank: int, league_id: String = "") -> void:
	_league_wallet(league_id)["rank_claimed"] = rank
	save_progress()

## Raw MatchStats of every game finished (not forfeited) in the current match / best-of series; the outro turns them into bonus rows
## (League.compute_final) and clears them.
var league_game_stats: Array = []

# ============================================================
# FISH COINS
# ============================================================
# The fishing currency. Never shown anywhere else.

func get_fish_coins() -> int:
	return int(progress.get("fish_coins", 0))

func add_fish_coins(amount: int) -> void:
	progress["fish_coins"] = maxi(0, get_fish_coins() + amount)
	save_progress()

# ============================================================
# FISH SHOP RECORD
# ============================================================
# What Olly and Alexander have told the player, and which "can now be purchased"
# notices have played (see FishShopDialogue). progress["fish_shop"]:
#   heard    keeper id ("olly" / "alexander") -> milestone ids that keeper has said
#   reveals  milestone ids whose shop-unlock notice has played -- it plays ONCE, from
#            whichever keeper gets there first, and is what puts the item on the shelf
#   sent     species -> how many of it have been SENT TO FISH (beamed into a tank)
#   sent_total  every fish ever sent -- what the expansions, phone calls and fishing
#            unlocks all count (NOT fish_caught, which also counts ones sent back)
#   calls    milestone numbers whose phone call has rung (FishShopCalls)
# The opening scene itself is the story flag FISH_SHOP_INTRO_FLAG.

const FISH_SHOP_INTRO_FLAG := "fish_shop_intro_done"

func _fish_shop_record() -> Dictionary:
	var rec = progress.get("fish_shop", null)
	if not rec is Dictionary:
		rec = {}
	if not rec.get("heard") is Dictionary:
		rec["heard"] = {}
	if not rec.get("reveals") is Array:
		rec["reveals"] = []
	if not rec.get("sent") is Dictionary:
		rec["sent"] = {}
	if not rec.get("calls") is Array:
		rec["calls"] = []
	progress["fish_shop"] = rec
	return rec

## Every fish ever sent to FISH.
func fish_sent_total() -> int:
	return int(_fish_shop_record().get("sent_total", 0))

## How many of one species have been sent to FISH.
func fish_sent_count(species: String) -> int:
	return int(_fish_shop_record()["sent"].get(species, 0))

## One fish beamed into the tanks.
func record_fish_sent(species: String) -> void:
	var rec := _fish_shop_record()
	rec["sent"][species] = fish_sent_count(species) + 1
	rec["sent_total"] = fish_sent_total() + 1
	save_progress()

## DEBUG (DEL menu): overwrite the sent tally.
func debug_set_fish_sent(total: int, per_species = null, rung: Array = [],
		reveal_on: Array = [], reveal_off: Array = []) -> void:
	var rec := _fish_shop_record()
	rec["sent_total"] = maxi(0, total)
	if per_species is Dictionary:
		rec["sent"] = per_species.duplicate()
	rec["calls"] = rung.duplicate()
	var reveals: Array = rec["reveals"]
	for id in reveal_on:
		if id not in reveals:
			reveals.append(id)
	for id in reveal_off:
		reveals.erase(id)
	save_progress()

func fish_shop_call_rung(milestone: int) -> bool:
	for n in _fish_shop_record()["calls"]:
		if int(n) == milestone:
			return true
	return false

func mark_fish_shop_call_rung(milestone: int) -> void:
	if not fish_shop_call_rung(milestone):
		_fish_shop_record()["calls"].append(milestone)
		save_progress()

func fish_shop_heard(keeper: String) -> Array:
	var heard: Dictionary = _fish_shop_record()["heard"]
	var list = heard.get(keeper, [])
	return list if list is Array else []

func mark_fish_shop_heard(keeper: String, milestone_ids: Array) -> void:
	var heard: Dictionary = _fish_shop_record()["heard"]
	var list: Array = fish_shop_heard(keeper).duplicate()
	for id in milestone_ids:
		if String(id) not in list:
			list.append(String(id))
	heard[keeper] = list
	save_progress()

func fish_shop_revealed(milestone_id: String) -> bool:
	return milestone_id in _fish_shop_record()["reveals"]

func mark_fish_shop_revealed(milestone_id: String) -> void:
	var reveals: Array = _fish_shop_record()["reveals"]
	if milestone_id not in reveals:
		reveals.append(milestone_id)
		save_progress()

# ============================================================
# OPPONENT TRACKING
# ============================================================

func has_beaten_opponent(opponent_name: String) -> bool:
	return opponent_name in progress.get("opponents_beaten", [])

func mark_opponent_beaten(opponent_name: String):
	if not has_beaten_opponent(opponent_name):
		progress["opponents_beaten"].append(opponent_name)
		progress["opponents_beaten_count_total"] = progress.get("opponents_beaten_count_total", 0) + 1
		if OPPONENT_FLAG_UNLOCKS.has(opponent_name):
			progress[OPPONENT_FLAG_UNLOCKS[opponent_name]] = true
		# The last of the three Card Elders: the Medal of Elders, announced back in the hall.
		if opponent_name in CARD_ELDERS and card_elders_beaten() == CARD_ELDERS.size() \
				and not has_item(MEDAL_OF_ELDERS_ITEM):
			var items: Array = progress.get("items", [])
			items.append(MEDAL_OF_ELDERS_ITEM)
			progress["items"] = items
			progress[MEDAL_OF_ELDERS_UNSEEN] = true
		save_progress()


# ── HEAD-TO-HEAD RECORD ──────────────────────────────────────────────────────
# One wins/losses pair per opponent, keyed by the same name every other opponent
# call uses.
#
# This is a SERIES-LEVEL tally, not a game-level one: a best-of-three counts once,
# when it is decided, because that is what the player would call a match.
#
# `opponents_beaten` is a set and cannot answer this — it knows whether you have
# ever won, not how many times, and nothing at all about losses.
const OPPONENT_RECORD_KEY := "opponent_records"

## The pair for one opponent as [wins, losses].
func get_opponent_record(opponent_name: String) -> Array:
	var records: Dictionary = progress.get(OPPONENT_RECORD_KEY, {})
	var entry: Dictionary = records.get(opponent_name, {})
	return [int(entry.get("w", 0)), int(entry.get("l", 0))]


## Adds one finished MATCH to an opponent's record.
func record_opponent_result(opponent_name: String, won: bool) -> void:
	if test_match_mode or opponent_name == "":
		return
	if not progress.has(OPPONENT_RECORD_KEY):
		progress[OPPONENT_RECORD_KEY] = {}
	var records: Dictionary = progress[OPPONENT_RECORD_KEY]
	var entry: Dictionary = records.get(opponent_name, {"w": 0, "l": 0})
	entry["w" if won else "l"] = int(entry.get("w" if won else "l", 0)) + 1
	records[opponent_name] = entry
	Tournament.note_result(opponent_name, won)
	ExLeague.note_result(opponent_name, won)
	save_progress()

# ============================================================
# STORY FLAGS
# ============================================================
# One-way global switches for milestones the whole game keys off.

## Raised the first time the player beats Gym Challenge Giovanni, i.e. the whole Gym
## Challenge is complete.
const GYM_CHALLENGE_COMPLETE_FLAG := "gym_challenge_complete"
## Bought from the Town Hall Receptionist ($50) once the Gym Challenge is complete.
## The card club upstairs opens the morning after the Gym Challenge is won.
const TOWN_HALL_CLUB_OPEN_FLAG := "town_hall_club_open"
const TOWN_HALL_CLUB_FLAG := "town_hall_club_member"
## Paid at the Gym Challenge Reception ($100, Gym Receptionist 1) by showing the Medal of
## Elders.
const GYM_CHALLENGE_ENTRY_FLAG := "gym_challenge_entered"

# ── THE WINDMILL ──────────────────────────────────────────────────────────────
## The key item (bag art: Image_Assets/Assorted_Extras/Windmill_Key.png), from the camper who
## is in Verdant Forest at Bedtime. It snaps in the windmill's lock.
const WINDMILL_KEY_ITEM := "Windmill_Key"
const WINDMILL_KEY_LABEL := "Mysterious Key"
const WINDMILL_KEY_FOUND_FLAG := "windmill_key_found"
## "won" / "lost" once the Mewtwo match is over; he is never fought again.
const MEWTWO_RESULT_KEY := "mewtwo_result"
## He has teleported away for good; the windmill door is sealed.
const MEWTWO_VANISHED_FLAG := "mewtwo_vanished"

# ── CARD ELDER CHALLENGE ──────────────────────────────────────────────────────
## The three Town Hall Card Elders.
const CARD_ELDERS := ["Card Elder Hamish", "Card Elder Rayne", "Card Elder Waverly"]
## The key item (bag art: Image_Assets/Assorted_Extras/Medal_of_Elders.png).
const MEDAL_OF_ELDERS_ITEM := "Medal_of_Elders"
const MEDAL_OF_ELDERS_LABEL := "Medal of Elders"
## Set with the medal; Town_Hall.gd shows the "You received" notice and clears it.
const MEDAL_OF_ELDERS_UNSEEN := "medal_of_elders_unseen"

func card_elders_beaten() -> int:
	var n := 0
	for elder in CARD_ELDERS:
		if has_beaten_opponent(elder):
			n += 1
	return n

## opponent name -> flag raised by their first defeat.
const OPPONENT_FLAG_UNLOCKS := {
	"Gym Challenge Giovanni": GYM_CHALLENGE_COMPLETE_FLAG,
	"Neo Challenge Clair": "neo_tournament_complete",
}

func has_flag(flag_name: String) -> bool:
	return bool(progress.get(flag_name, false))

func set_flag(flag_name: String, value: bool = true) -> void:
	if bool(progress.get(flag_name, false)) == value:
		return
	progress[flag_name] = value
	save_progress()

# ============================================================
# MATCH RECORD
# ============================================================

# Lifetime tally of individual MATCHES — a different number from the opponent counters above,
# which only move the first time each opponent falls.
## Runtime: prize cards the PLAYER took in the match being played (take_prize_card bumps it).
var match_prizes_taken: int = 0

func record_match_result(won: bool) -> void:
	var prizes := match_prizes_taken
	match_prizes_taken = 0
	# AFFECTION: any match with your Pokémon following you, +1 per prize card you took, and +5
	# for a win (first, so an evolution that needs affection sees it).
	if not test_match_mode:
		PokemonAffection.on_match_result(won, prizes)
	# EVOLUTION: the DEL "evolve after the next win" test also works off the T-key test match.
	if won:
		PokemonEvolution.check_after_win(test_match_mode)
	if test_match_mode:
		return  # the T-key debug match isn't a real match — keep it out of the trainer card
	progress["matches_played"] = int(progress.get("matches_played", 0)) + 1
	if won:
		progress["matches_won"] = int(progress.get("matches_won", 0)) + 1
	save_progress()
	CardMartDuoCutscene.on_match_played()
	RegistrationReminders.note_battle()   # morning 3: Ellie's / Alexander's nudges

# ============================================================
# TIME / DATE SYSTEM
# ============================================================

## The five time slots in order. Bedtime is the late hours after Night: matches move
## the clock into it but never out of it, nobody is about unless their schedule says
## "B", and the shops are shut.
const TIMES_OF_DAY := ["Morning", "Afternoon", "Evening", "Night", "Bedtime"]

## Returns the current time of day string ("Morning", "Afternoon", "Evening", "Night", "Bedtime")
func get_time() -> String:
	return progress.get("time", "Morning")


## Night or Bedtime: dark outside, lamps on, and the bed lets you sleep.
func is_night_time(time: String = "") -> bool:
	if time == "":
		time = get_time()
	return time == "Night" or time == "Bedtime"

## Returns the player's chosen trainer name, or "" if the save has none yet.
func get_player_name() -> String:
	return String(current_data().get("name", "")).strip_edges()


## Returns the current date as an integer (1, 2, 3, ...)
func get_date() -> int:
	return int(progress.get("date", 1))

## Sets the time to a specific value.
func advance_time(new_time: String = "") -> void:
	if new_time == "":
		# Auto-step to next time period
		match get_time():
			"Morning":
				new_time = "Afternoon"
			"Afternoon":
				new_time = "Evening"
			"Evening":
				new_time = "Night"
			"Night":
				new_time = "Bedtime"
			"Bedtime":
				new_time = "Morning"
				progress["date"] = get_date() + 1
			_:
				new_time = "Morning"
	elif new_time == "Morning" and is_night_time():
		# If explicitly moving from Night or Bedtime to Morning, also increment date
		progress["date"] = get_date() + 1

	progress["time"] = new_time
	progress["time_points"] = 0
	_unlock_card_mart_packs()
	save_progress()


# ── SETS UNLOCKED: the ONE check ─────────────────────────────────────────────────────────────
# A set is unlocked when its pack has been unlocked (progress["packs_unlocked"]: the Card Mart / gifts / the
# trainer card's "Sets unlocked") OR the player has ever held one of its cards (the owned-cards file's
# `set_unlocked`, which lets the deck builder browse it).
var _set_unlock_files: Dictionary = {}       # set_id -> true, from the owned-cards files
var _set_unlock_files_ok: bool = false

func invalidate_set_unlocks() -> void:
	_set_unlock_files_ok = false
	medals_dirty = true

func _load_set_unlock_files() -> void:
	_set_unlock_files = {}
	var dir := DirAccess.open(OWNED_CARDS_FOLDER)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if fname.ends_with("_player_owned_cards.json"):
				var f := FileAccess.open(OWNED_CARDS_FOLDER + fname, FileAccess.READ)
				if f != null:
					var parsed = JSON.parse_string(f.get_as_text())
					f.close()
					if parsed is Dictionary and bool(parsed.get("set_unlocked", false)):
						_set_unlock_files[fname.trim_suffix("_player_owned_cards.json")] = true
			fname = dir.get_next()
		dir.list_dir_end()
	_set_unlock_files_ok = true

func is_set_unlocked(set_id: String) -> bool:
	if set_id in (progress.get("packs_unlocked", []) as Array):
		return true
	if not _set_unlock_files_ok:
		_load_set_unlock_files()
	return _set_unlock_files.has(set_id)

func get_unlocked_set_ids() -> Array:
	if not _set_unlock_files_ok:
		_load_set_unlock_files()
	var out: Array = (progress.get("packs_unlocked", []) as Array).duplicate()
	for k in _set_unlock_files.keys():
		if not (k in out):
			out.append(k)
	return out

## A set counts as unlocked (the trainer card's "Card sets unlocked") from the first day
## the Card Mart sells it: Base Set from day 2, Jungle and Fossil from day 3.
func _unlock_card_mart_packs() -> void:
	var sets: Array = []
	if get_date() >= 2:
		sets.append("base1")
	if get_date() >= 3:
		sets.append_array(["base2", "base3"])
	var unlocked: Array = progress.get("packs_unlocked", [])
	for set_id in sets:
		if set_id not in unlocked:
			unlocked.append(set_id)
	progress["packs_unlocked"] = unlocked

# ============================================================
# NPC INTERACTION TRACKING
# ============================================================

func has_met_npc(npc_name: String) -> bool:
	return npc_name in progress.get("npc_interactions", [])

func mark_npc_met(npc_name: String) -> void:
	if not has_met_npc(npc_name):
		if not progress.has("npc_interactions"):
			progress["npc_interactions"] = []
		progress["npc_interactions"].append(npc_name)
		save_progress()

# ============================================================
# ============================================================
# progress["npc_reactions"]  {npc_name: [rule id, ...]}  an IF->THEN rule that has fired at least once.
# A "once" rule stays on for good after that; any rule uses it to pick its first-time line vs its every-
# time-after line. progress["npc_trades"] {npc_name: [trade key, ...]} "default" or a rule id - that
# trade is done. progress["npcs_gone"] [npc_name, ...] despawned by a rule; never spawned again on any
# map.

func has_reaction_fired(npc_name: String, rule_id: String) -> bool:
	return rule_id in (progress.get("npc_reactions", {}) as Dictionary).get(npc_name, [])

func mark_reaction_fired(npc_name: String, rule_id: String) -> void:
	if has_reaction_fired(npc_name, rule_id):
		return
	var all: Dictionary = progress.get("npc_reactions", {})
	var ids: Array = all.get(npc_name, [])
	ids.append(rule_id)
	all[npc_name] = ids
	progress["npc_reactions"] = all
	save_progress()

func has_traded(npc_name: String, trade_key: String) -> bool:
	return trade_key in (progress.get("npc_trades", {}) as Dictionary).get(npc_name, [])

func mark_traded(npc_name: String, trade_key: String) -> void:
	if has_traded(npc_name, trade_key):
		return
	var all: Dictionary = progress.get("npc_trades", {})
	var keys: Array = all.get(npc_name, [])
	keys.append(trade_key)
	all[npc_name] = keys
	progress["npc_trades"] = all
	save_progress()

func is_npc_gone(npc_name: String) -> bool:
	return npc_name in progress.get("npcs_gone", [])

func mark_npc_gone(npc_name: String) -> void:
	if is_npc_gone(npc_name):
		return
	var gone: Array = progress.get("npcs_gone", [])
	gone.append(npc_name)
	progress["npcs_gone"] = gone
	save_progress()

## Copies of one card in the collection ("base2-68" -> 2).
func owned_card_count(card_id: String) -> int:
	var dash := card_id.find("-")
	if dash <= 0:
		return 0
	var set_id := card_id.substr(0, dash).to_lower()
	var f := FileAccess.open(OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json", FileAccess.READ)
	if f == null:
		return 0
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if not data is Dictionary:
		return 0
	for entry in data.get("owned_cards", []):
		if entry is Dictionary and str(entry.get("card_id", "")) == card_id:
			return int(entry.get("owned", 0))
	return 0

func trade_cards(give: Dictionary, receive: Dictionary) -> void:
	remove_cards(give)
	var csv: Array = []
	for cid in receive:
		for i in int(receive[cid]):
			csv.append(str(cid))
	if not csv.is_empty():
		give_cards(", ".join(csv))
	trim_decks_to_owned(give.keys())

## Cap each saved deck's count of these cards at the copies owned (dropping a row at 0).
func trim_decks_to_owned(card_ids: Array) -> void:
	if card_ids.is_empty():
		return
	var owned: Dictionary = {}
	for cid in card_ids:
		owned[str(cid)] = owned_card_count(str(cid))
	var dir := DirAccess.open(PLAYER_DECKS_FOLDER)
	if dir == null:
		return
	for fname in dir.get_files():
		if not fname.ends_with(".json"):
			continue
		var path: String = PLAYER_DECKS_FOLDER + fname
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Array:
			continue
		var changed := false
		var kept: Array = []
		for row in parsed:
			if row is Dictionary and owned.has(str(row.get("id", ""))):
				var cap: int = int(owned[str(row["id"])])
				if int(row.get("count", 0)) > cap:
					changed = true
					if cap <= 0:
						continue
					row["count"] = cap
			kept.append(row)
		if changed:
			write_text_atomic(path, JSON.stringify(kept, "\t"))

# ============================================================
# GIFT TRACKING
# ============================================================

func has_received_gift(npc_name: String) -> bool:
	return npc_name in progress.get("gifts_received", [])

func mark_gift_received(npc_name: String):
	if not has_received_gift(npc_name):
		progress["gifts_received"].append(npc_name)
		save_progress()

# ============================================================
# COSMETIC ASSET UNIVERSES
# ============================================================

const COIN_ASSET_FOLDER    := "res://Image_Assets/Coins"
const COIN_BACK_IMAGE      := "Back Basic.webp"   # placeholder art for unowned coins, not a collectible
const COSTUME_ASSET_FOLDER := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const SLEEVE_ASSET_FOLDER  := "res://Image_Assets/Sleeves"

# Lists the real asset files in a res:// folder.
func list_asset_files(folder: String) -> Dictionary:
	var out: Dictionary = {}
	var dir := DirAccess.open(folder)
	if dir == null:
		push_error("GameState: cannot open folder " + folder)
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean := fname
			if clean.ends_with(".import"):
				clean = clean.trim_suffix(".import")
			elif clean.ends_with(".remap"):
				clean = clean.trim_suffix(".remap")
			out[clean] = true
		fname = dir.get_next()
	dir.list_dir_end()
	return out

# progress["coins"] holds filenames: "Pikachu Gold.webp"
func get_coin_universe() -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(COIN_ASSET_FOLDER):
		if fname != COIN_BACK_IMAGE:
			out[fname] = true
	return out

## Costume keys are stored lower-cased ("1ash.webp") but the files are capitalised ("1Ash.webp");
## NTFS hides that in the editor, the exported PCK does not.
func costume_path(costume_name: String) -> String:
	var base := costume_name.strip_edges()
	if base.to_lower().ends_with(".webp"):
		base = base.substr(0, base.length() - 5)
	return AssetLookup.resolve(COSTUME_ASSET_FOLDER, base, ".webp")

## The costume / battle portrait texture (case-insensitive, see costume_path), or null.
func costume_texture(costume_name: String) -> Texture2D:
	var path := costume_path(costume_name)
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

# progress["costumes"] holds lowercased filenames: "1ash.webp"
func get_costume_universe() -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(COSTUME_ASSET_FOLDER):
		out[String(fname).to_lower()] = true
	return out

# progress["sleeves"] holds bare basenames: "Ditto".
func get_sleeve_universe(include_defaults: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(SLEEVE_ASSET_FOLDER):
		if not include_defaults and String(fname).begins_with(DEFAULT_SLEEVE_PREFIX):
			continue
		out[String(fname).get_basename()] = true
	return out


# ============================================================
# NATURE GUIDE  (the Field Guide record)
# ============================================================
# Its own file rather than a key in Player_Game_Progress.json because it is a
# per-species table that will grow to hundreds of rows as more ways of meeting a
# Pokémon are added, and it has nothing to do with campaign progress.
#
#   met          species basename -> how many times it has been met
#   fish_caught  every fish ever landed, new species or not
#
# "Met" is currently only ever set by fishing.
#
# Same invariant as `progress`: the dictionary is held in memory for the session
# and the whole thing is written on every save, so nothing may edit the file
# directly — go through these wrappers.

var _nature_guide: Dictionary = {}
var _nature_guide_loaded: bool = false


func _load_nature_guide() -> void:
	if _nature_guide_loaded:
		return
	_nature_guide_loaded = true
	_nature_guide = {"met": {}, "fish_caught": 0}
	if not FileAccess.file_exists(NATURE_GUIDE_PATH):
		return
	var file = FileAccess.open(NATURE_GUIDE_PATH, FileAccess.READ)
	if file == null:
		return
	var raw = file.get_as_text()
	file.close()
	var data = JSON.parse_string(raw)
	if not data is Dictionary:
		push_error("GameState: Nature_guide.json is malformed")
		return
	if data.get("met") is Dictionary:
		_nature_guide["met"] = data["met"]
	_nature_guide["fish_caught"] = int(data.get("fish_caught", 0))
	if data.get("fish_species") is Dictionary:
		_nature_guide["fish_species"] = data["fish_species"]


func save_nature_guide() -> void:
	_load_nature_guide()
	write_text_atomic(NATURE_GUIDE_PATH, JSON.stringify(_nature_guide, "\t"))


## species basename -> met count, for every species the player has met.
func get_met_pokemon() -> Dictionary:
	_load_nature_guide()
	return _nature_guide["met"]


func get_met_species_total() -> int:
	return get_met_pokemon().size()


## Records one meeting and saves.
func record_pokemon_met(species: String) -> bool:
	species = OverworldPokemonData.species_of(species)   # one of your Pokémon's IDs ("..#2")
	if species == "":
		return false
	_load_nature_guide()
	var met: Dictionary = _nature_guide["met"]
	var is_new: bool = not met.has(species)
	met[species] = int(met.get(species, 0)) + 1
	save_nature_guide()
	return is_new


func get_fish_caught() -> int:
	_load_nature_guide()
	return int(_nature_guide.get("fish_caught", 0))


## MEDALS: species ever LANDED as a fish (not merely met on land), for the Marine Biologist medal.
func record_fish_species(species: String) -> void:
	if species == "":
		return
	_load_nature_guide()
	var d: Dictionary = _nature_guide.get("fish_species", {})
	d[species] = int(d.get(species, 0)) + 1
	_nature_guide["fish_species"] = d
	save_nature_guide()

func get_fish_species_caught() -> Dictionary:
	_load_nature_guide()
	return _nature_guide.get("fish_species", {})


func add_fish_caught(amount: int = 1) -> void:
	_load_nature_guide()
	_nature_guide["fish_caught"] = get_fish_caught() + amount
	save_nature_guide()
	# It takes effect when the fish is let go (MapManager.finish_fishing); the clock is hidden
	# until then anyway.
	if extras_advance_time():
		add_time_points(TIME_POINTS_FISH * amount)


# ============================================================
# ENERGY STYLE COLLECTION
# ============================================================
# Which printing of the six basic Energy a deck uses.
#
# Key   = the style name, exactly as it is stored in progress["energy_styles"].
# Value = that style's six basic Energy card ids, in the order
#         Grass, Fire, Water, Lightning, Psychic, Fighting.
# Adding a style is one entry here and nothing else.
const ENERGY_STYLES : Dictionary = {
	"Base1":  ["base1-99",  "base1-98",  "base1-102", "base1-100", "base1-101", "base1-97"],
	"Ecard1": ["ecard1-162","ecard1-161","ecard1-165","ecard1-163","ecard1-164","ecard1-160"],
	"ex1":    ["ex1-104",   "ex1-108",   "ex1-106",   "ex1-109",   "ex1-107",   "ex1-105"],
	"ex9":    ["ex9-101",   "ex9-102",   "ex9-103",   "ex9-104",   "ex9-105",   "ex9-106"],
	"ex13":   ["ex13-105",  "ex13-106",  "ex13-107",  "ex13-108",  "ex13-109",  "ex13-110"],
	"ex16":   ["ex16-103",  "ex16-104",  "ex16-105",  "ex16-106",  "ex16-107",  "ex16-108"],
}


## Every style that exists, whether or not the player has it.
func get_energy_style_universe() -> Array:
	return ENERGY_STYLES.keys()


## The styles the player has unlocked.
func get_energy_styles() -> Array:
	var styles : Array = progress.get("energy_styles", [])
	if styles.is_empty():
		return ["Base1"]
	return styles


# One save at the end, the same reasoning as add_coins_to_collection().
func add_energy_styles_to_collection(style_names: Array) -> int:
	var styles : Array = progress.get("energy_styles", [])
	var added := 0
	for raw in style_names:
		var style_name := String(raw)
		if style_name not in styles:
			styles.append(style_name)
			added += 1
	if added > 0:
		progress["energy_styles"] = styles
		save_progress()
	return added


# ============================================================
# COIN COLLECTION
# ============================================================

func add_coin_to_collection(coin_name: String):
	var coins = progress.get("coins", [])
	var coin_filename = coin_name if coin_name.ends_with(".webp") else coin_name + ".webp"
	if coin_filename not in coins:
		coins.append(coin_filename)
		progress["coins"] = coins
		save_progress()

func has_coin(coin_name: String) -> bool:
	var coins = progress.get("coins", [])
	var coin_filename = coin_name if coin_name.ends_with(".webp") else coin_name + ".webp"
	return coin_filename in coins

func get_coins() -> Array:
	return progress.get("coins", [])

# Saves ONCE at the end rather than once per coin — add_coin_to_collection() writes the whole
# progress file every call, which over 400+ coins would be 400+ disk writes.
func add_coins_to_collection(coin_names: Array) -> int:
	var coins: Array = progress.get("coins", [])
	var added := 0
	for raw in coin_names:
		var coin_filename := String(raw)
		if not coin_filename.ends_with(".webp"):
			coin_filename += ".webp"
		if coin_filename not in coins:
			coins.append(coin_filename)
			added += 1
	if added > 0:
		progress["coins"] = coins
		save_progress()
	return added

# ============================================================
# COSTUME COLLECTION
# ============================================================

func has_costume(battle_sprite: String) -> bool:
	var costumes = progress.get("costumes", [])
	var costume_filename = battle_sprite.to_lower() + ".webp"
	return costume_filename in costumes

func add_costume_to_collection(battle_sprite: String) -> void:
	var costumes = progress.get("costumes", [])
	var costume_filename = battle_sprite.to_lower() + ".webp"
	if costume_filename not in costumes:
		costumes.append(costume_filename)
		progress["costumes"] = costumes
		save_progress()

func get_costumes() -> Array:
	return progress.get("costumes", [])

# One save at the end, same reasoning as add_coins_to_collection().
func add_costumes_to_collection(battle_sprites: Array) -> int:
	var costumes: Array = progress.get("costumes", [])
	var added := 0
	for raw in battle_sprites:
		var costume_filename := String(raw).to_lower()
		if not costume_filename.ends_with(".webp"):
			costume_filename += ".webp"
		if costume_filename not in costumes:
			costumes.append(costume_filename)
			added += 1
	if added > 0:
		progress["costumes"] = costumes
		save_progress()
	return added

# ============================================================
# SLEEVE COLLECTION
# ============================================================

func has_sleeve(sleeve_name: String) -> bool:
	return sleeve_name in progress.get("sleeves", [])


func add_sleeve_to_collection(sleeve_name: String) -> void:
	var sleeves = progress.get("sleeves", [])
	if sleeve_name not in sleeves:
		sleeves.append(sleeve_name)
		progress["sleeves"] = sleeves
		save_progress()

func get_sleeves() -> Array:
	return progress.get("sleeves", [])


# ============================================================
# ITEM COLLECTION
# ============================================================
# Bought things that are neither a card, a coin nor a cosmetic -- the fishing rods
# from the Fish Shop are the first of them.

func has_item(item_name: String) -> bool:
	return String(item_name) in progress.get("items", [])

func add_item_to_collection(item_name: String) -> void:
	var items: Array = progress.get("items", [])
	if String(item_name) not in items:
		items.append(String(item_name))
		progress["items"] = items
		save_progress()

func remove_item_from_collection(item_name: String) -> void:
	var items: Array = progress.get("items", [])
	if String(item_name) in items:
		items.erase(String(item_name))
		progress["items"] = items
		save_progress()


# ============================================================
# ============================================================
# progress["follower"]   the ID of the Pokémon walking behind the player ("019_Rattata", or
# "019_Rattata#2" for a second one - PokemonHome.new_id), "" for none.

func get_follower() -> String:
	return str(progress.get("follower", ""))

func set_follower(species_key: String) -> void:
	progress["follower"] = species_key
	if species_key != "":
		var friends: Array = progress.get("befriended", [])
		var species := OverworldPokemonData.species_of(species_key)
		if species not in friends:
			friends.append(species)
			progress["befriended"] = friends
	save_progress()

func clear_follower() -> void:
	set_follower("")


func get_foods() -> Dictionary:
	var foods = progress.get("foods", {})
	return (foods as Dictionary).duplicate() if foods is Dictionary else {}

func food_count(food_name: String) -> int:
	return int(get_foods().get(food_name, 0))

## {food name: amount}, in one save.
func add_foods(amounts: Dictionary) -> void:
	var foods := get_foods()
	for food_name in amounts:
		foods[food_name] = int(foods.get(food_name, 0)) + int(amounts[food_name])
	progress["foods"] = foods
	save_progress()

func add_food(food_name: String, amount: int = 1) -> void:
	var foods := get_foods()
	foods[food_name] = maxi(0, int(foods.get(food_name, 0)) + amount)
	if int(foods[food_name]) == 0:
		foods.erase(food_name)
	progress["foods"] = foods
	save_progress()

## Stackable and consumable like foods -- use_evo_item() is what the evolution rules will call
## once they exist.
func get_evo_items() -> Dictionary:
	var items = progress.get("evo_items", {})
	return (items as Dictionary).duplicate() if items is Dictionary else {}

func evo_item_count(item_id: String) -> int:
	return int(get_evo_items().get(EvoItems.normalise(item_id), 0))

func has_evo_item(item_id: String) -> bool:
	return evo_item_count(item_id) > 0

func add_evo_item(item_id: String, amount: int = 1) -> void:
	var id := EvoItems.normalise(item_id)
	if id == "":
		push_warning("GameState.add_evo_item: unknown item '%s'" % item_id)
		return
	var items := get_evo_items()
	items[id] = maxi(0, int(items.get(id, 0)) + amount)
	if int(items[id]) == 0:
		items.erase(id)
	progress["evo_items"] = items
	save_progress()

## Takes one out of the bag.
func use_evo_item(item_id: String) -> bool:
	if evo_item_count(item_id) <= 0:
		return false
	add_evo_item(item_id, -1)
	return true

## Debug: `amount` of every evolution item, one save.
func add_all_evo_items(amount: int = 1) -> void:
	var items := get_evo_items()
	for id in EvoItems.ids():
		items[id] = int(items.get(id, 0)) + amount
	progress["evo_items"] = items
	save_progress()

## POKÉMON AT HOME (PokemonHome has the rules).
##   progress["home_pokemon"] = the befriended Pokémon living in the house that are NOT
##                              following you, oldest first (the order beds are handed out in).
##   progress["bed_slots"]    = the bed in each of the bedroom's spaces, "" for empty.
##   progress["spare_beds"]   = {name: count}, beds owned but not placed.
func get_home_pokemon() -> Array:
	var list = progress.get("home_pokemon", [])
	return (list as Array).duplicate() if list is Array else []

func set_home_pokemon(list: Array) -> void:
	progress["home_pokemon"] = list.duplicate()
	save_progress()

func get_bed_slots() -> Array:
	var list = progress.get("bed_slots", [])
	return (list as Array).duplicate() if list is Array else []

func set_bed_slots(list: Array) -> void:
	progress["bed_slots"] = list.duplicate()
	save_progress()

func get_spare_beds() -> Dictionary:
	var spare = progress.get("spare_beds", {})
	return (spare as Dictionary).duplicate() if spare is Dictionary else {}

func add_spare_bed(bed_name: String, amount: int = 1) -> void:
	var spare := get_spare_beds()
	spare[bed_name] = maxi(0, int(spare.get(bed_name, 0)) + amount)
	if int(spare[bed_name]) == 0:
		spare.erase(bed_name)
	progress["spare_beds"] = spare
	save_progress()

## YOUR POKÉMON'S OWN FLAGS (follower or at home), keyed by its ID (the species key, or
## "019_Rattata#2" etc. for a second one of a species - PokemonHome.new_id):
## progress["pokemon_flags"] = {id: {"species": "forretress", "shiny": false, "name": "Sir
## Spikes", "pets": 4, "meals": 2}} Written when it joins you (PokemonHome.make_follower) and
## wiped when it goes back to the wild.
func get_pokemon_flags(species_key: String) -> Dictionary:
	var all = progress.get("pokemon_flags", {})
	if not (all is Dictionary):
		return {}
	var mine = (all as Dictionary).get(species_key, {})
	return (mine as Dictionary).duplicate() if mine is Dictionary else {}

func set_pokemon_flags(species_key: String, flags: Dictionary) -> void:
	if species_key == "":
		return
	var all = progress.get("pokemon_flags", {})
	if not (all is Dictionary):
		all = {}
	all[species_key] = flags.duplicate()
	progress["pokemon_flags"] = all
	save_progress()

func set_pokemon_flag(species_key: String, key: String, value: Variant) -> void:
	if species_key == "":
		return
	var all = progress.get("pokemon_flags", {})
	if not (all is Dictionary):
		all = {}
	var mine := get_pokemon_flags(species_key)
	mine[key] = value
	all[species_key] = mine
	progress["pokemon_flags"] = all
	save_progress()

## Several flags at once, one save (PokemonCare's hunger count runs often).
func set_pokemon_flag_values(species_key: String, values: Dictionary) -> void:
	if species_key == "" or values.is_empty():
		return
	var all = progress.get("pokemon_flags", {})
	if not (all is Dictionary):
		all = {}
	var mine := get_pokemon_flags(species_key)
	mine.merge(values, true)
	all[species_key] = mine
	progress["pokemon_flags"] = all
	save_progress()

## Pokémon that left the house while you were out (PokemonCare): [{"name", "species"}], told
## the next time you are home.
func get_pokemon_left_notices() -> Array:
	var notes = progress.get("pokemon_left_notices", [])
	return (notes as Array).duplicate(true) if notes is Array else []

func set_pokemon_left_notices(notes: Array) -> void:
	progress["pokemon_left_notices"] = notes.duplicate(true)
	save_progress()

## +1 on a count flag ("pets", "meals"); returns the new count.
func bump_pokemon_flag(species_key: String, key: String) -> int:
	var n := int(get_pokemon_flags(species_key).get(key, 0)) + 1
	set_pokemon_flag(species_key, key, n)
	return n

func clear_pokemon_flags(species_key: String) -> void:
	var all = progress.get("pokemon_flags", {})
	if all is Dictionary and (all as Dictionary).has(species_key):
		(all as Dictionary).erase(species_key)
		progress["pokemon_flags"] = all
		save_progress()

func get_pokemon_nickname(species_key: String) -> String:
	return str(get_pokemon_flags(species_key).get("name", ""))

func set_pokemon_nickname(species_key: String, nickname: String) -> void:
	set_pokemon_flag(species_key, "name", nickname.strip_edges())


## Takes one `food_name` out of the bag.
func use_food(food_name: String) -> bool:
	if food_count(food_name) <= 0:
		return false
	add_food(food_name, -1)
	return true


# One save at the end, same reasoning as add_coins_to_collection().
func add_sleeves_to_collection(sleeve_names: Array) -> int:
	var sleeves: Array = progress.get("sleeves", [])
	var added := 0
	for raw in sleeve_names:
		var sleeve_name := String(raw).get_basename()
		if sleeve_name not in sleeves:
			sleeves.append(sleeve_name)
			added += 1
	if added > 0:
		progress["sleeves"] = sleeves
		save_progress()
	return added


# ============================================================
# CARD GIVING (Global)
# ============================================================
# Accepts a comma-separated string of card IDs, e.g.: "base1-1,
# base2-5, base5-20" Duplicates are fine — each occurrence increments
# owned count by 1.

func give_cards(card_ids_csv: String) -> void:
	invalidate_set_unlocks()
	var ids: Array = []
	for raw in card_ids_csv.split(","):
		var trimmed = raw.strip_edges()
		if trimmed != "":
			# Only the prefix is lowered: numbers can be upper case ("ex10-A", "ecard3-H29").
			var dash: int = trimmed.find("-")
			if dash > 0:
				trimmed = trimmed.substr(0, dash).to_lower() + trimmed.substr(dash)
			ids.append(trimmed)

	if ids.is_empty():
		push_error("GameState.give_cards: No valid card IDs in: " + card_ids_csv)
		return

	# Group by set name so we only read/write each file once
	var by_set: Dictionary = {}
	for card_id in ids:
		var parts = card_id.split("-")
		if parts.size() < 2:
			push_error("GameState.give_cards: Invalid card_id format: " + card_id)
			continue
		var set_name = parts[0]
		if not by_set.has(set_name):
			by_set[set_name] = []
		by_set[set_name].append(card_id)

	for set_name in by_set.keys():
		var json_path = OWNED_CARDS_FOLDER + set_name + "_player_owned_cards.json"
		var file = FileAccess.open(json_path, FileAccess.READ)
		if file == null:
			push_error("GameState.give_cards: Cannot open: " + json_path)
			continue
		var data = JSON.parse_string(file.get_as_text())
		file.close()

		for card_id in by_set[set_name]:
			var found = false
			for entry in data["owned_cards"]:
				if entry["card_id"] == card_id:
					entry["owned"] = entry["owned"] + 1
					found = true
					break
			if not found:
				data["owned_cards"].append({"card_id": card_id, "owned": 1})

		data["set_unlocked"] = true
		write_text_atomic(json_path, JSON.stringify(data, "\t"))


# ============================================================
# CARD REMOVING (Global)
# ============================================================
# The counterpart to give_cards(), written for the Card Buyer's bulk-sell screen.
#
# Batches per set file exactly as give_cards() does, so a 200-card sale spanning
# seven sets is seven reads and seven writes rather than 400.
#
# NEVER goes below zero and never removes a card the file does not list: the sell
# screen only ever offers copies it read out of these same files, so a mismatch
# means something else has already changed them and the safe move is to leave the
# entry alone rather than invent a negative.
#
# set_unlocked is deliberately NOT touched — selling every spare copy of a set's
# cards does not re-lock the set.

func remove_cards(counts: Dictionary) -> int:
	if counts.is_empty():
		return 0

	# Group by set name so we only read/write each file once
	var by_set: Dictionary = {}
	for card_id in counts.keys():
		var amount: int = int(counts[card_id])
		if amount <= 0:
			continue
		var parts = String(card_id).split("-")
		if parts.size() < 2:
			push_error("GameState.remove_cards: Invalid card_id format: " + str(card_id))
			continue
		var set_name = parts[0]
		if not by_set.has(set_name):
			by_set[set_name] = {}
		by_set[set_name][card_id] = amount

	var removed_total: int = 0

	for set_name in by_set.keys():
		var json_path = OWNED_CARDS_FOLDER + set_name + "_player_owned_cards.json"
		var file = FileAccess.open(json_path, FileAccess.READ)
		if file == null:
			push_error("GameState.remove_cards: Cannot open: " + json_path)
			continue
		var data = JSON.parse_string(file.get_as_text())
		file.close()
		if not (data is Dictionary and data.has("owned_cards")):
			push_error("GameState.remove_cards: Unexpected format in: " + json_path)
			continue

		var wanted: Dictionary = by_set[set_name]
		for entry in data["owned_cards"]:
			var cid = entry.get("card_id", "")
			if not wanted.has(cid):
				continue
			var have: int = int(entry.get("owned", 0))
			var take: int = mini(int(wanted[cid]), have)
			if take <= 0:
				continue
			entry["owned"] = have - take
			removed_total += take

		if not write_text_atomic(json_path, JSON.stringify(data, "\t")):
			push_error("GameState.remove_cards: Cannot write: " + json_path)
			continue

	return removed_total

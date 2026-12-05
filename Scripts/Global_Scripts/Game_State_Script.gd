extends Node

# ============================================================
# GAME STATE - Autoload Singleton
# ============================================================

var current_opponent_name: String = ""

## Runtime only (never saved): was the last overworld map loaded an interior? Lets the next map
## tell "just stepped outside" (the café reminder count, the time-of-day banner).
var last_map_was_interior: bool = false
## Runtime only: the time of day the player last saw a map in. "" until the first map loads.
## BaseMapScene shows TimeOfDayBanner when this differs on any map load.
var last_seen_time: String = ""
## Where the overworld clock's hand last was, so it can sweep forward to the new time when a
## map loads (back from a match, say). -1 = nothing shown yet this session. Not saved.
var last_seen_clock_hours: float = -1.0

## How an opponent's name reads on the battle screens: a trailing " 2" / " 3" that only
## tells repeat encounters apart ("Ellie 3", "Olly 2") is dropped, underscores become spaces.
static func battle_display_name(opponent_name: String) -> String:
	var shown := opponent_name.replace("_", " ").strip_edges()
	var cut := shown.length()
	while cut > 0 and shown[cut - 1] in "0123456789":
		cut -= 1
	if cut < shown.length() and cut > 0 and shown[cut - 1] == " ":
		shown = shown.substr(0, cut).strip_edges()
	return shown

# ISSUE #131: granted on game initialisation; 1_Default_English is also the equipped sleeve a
# new save starts with (see the "sleeve" key in Player_Data/Player_Current_Data.json). Names are
# bare basenames, matching everything else in progress["sleeves"].
const STARTER_SLEEVES: Array = [
	"1_Default_English",
	"1_Default_Japanese_New",
	"1_Default_Japanese_Old",
]

# The "1_Default*" card backs are the freebies the player owns from first launch (STARTER_SLEEVES
# above). ISSUE #141: they DO count towards the trainer card's "collected" total now — the Info
# screen asks for the universe with include_defaults = true, so they appear on both sides of the
# fraction. The flag is kept because get_sleeve_universe() still needs to be able to answer
# "which sleeves had to be earned". See get_sleeve_universe().
const DEFAULT_SLEEVE_PREFIX := "1_Default"

# ── THEME DECK BATTLE (2026-12-02) ────────────────────────────────────────────
# The Theme Deck Man (Town Hall upstairs) opens Theme_Deck_Battle.tscn: both sides pick ANY
# theme deck, a prize count and a music track, and play a no-stakes match. It rides on
# test_match_mode (no saves, records, rewards, medals, affection or respawn), and the flag
# below tells the few test-mode spots that differ: real decks from Theme_Decks/, the CPU's
# hand stays hidden, no rewards row, the clock stands still, and the outro goes back to the
# picker instead of the map. Runtime only - the picks are remembered while the game runs.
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

## Leaves theme-battle mode (the picker's Cancel). The picks themselves are kept for next time.
func end_theme_battle() -> void:
	theme_battle_active = false
	test_match_mode = false
	returning_from_battle = false
	battle_result = ""

## Theme Deck Man's sprite comes straight from his NPC entry, so the VS / outro portrait
## (In_Battle_Sprites/<sprite>.png) is always the one he wears in the overworld.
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
# NPC JSON needs to exist. Sprite is left blank (intro skips a missing sprite).
func build_test_opponent_data() -> Dictionary:
	if theme_battle_active:
		return _build_theme_battle_opponent_data()
	return {
		"name": "TEST OPPONENT",
		"deck": "TEST",
		"sprite": "",
		"music": "fast_battle (PTCG Ronalds Theme)",
		"prize_cards": 6,
		"coin_reward": "",
		"sleeve": "",
		"match_effects": [],
		"restrictions": {},
	}

var current_opponent_map: String = ""   # character-file basename for the map the battle started on
var returning_from_battle: bool = false
## ISSUE #470: coin files the coin case builds invisible (Olly's walkthrough flies them in). Not saved.
var coin_walk_hide: Array = []
var battle_result: String = ""  # "win" or "loss"

# ── The finished match's summary line ─────────────────────────────────────────
# Written once by Main_Match_Core_Gameplay_Script.game_end_logic() and read by the
# outro's stats row. Deliberately three plain numbers rather than a dictionary: the
# outro is the only reader, and a missing key there would be a crash on the screen
# the player sees least often.
#
# `last_match_prizes_taken` counts the prizes the PLAYER took, so on a loss it is the
# honest partial figure rather than the winner's six. On a best-of-three these hold
# the DECIDING round only — the stats row describes the game just played, and the
# round tracker is what describes the series.
var last_match_prizes_taken: int = 0
var last_match_prize_total: int = 6
var last_match_turns: int = 0
var player_position: Vector2 = Vector2.ZERO
var current_opponent_deck: String = ""

# TEMP TESTING: when true, both the player AND the opponent draw from the
# "TEST" deck in user://Player_Decks/, and opponent metadata is synthesized
# (no NPC JSON is read). Set by the overworld T-key debug launcher; cleared
# whenever a normal battle starts.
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

# ISSUE #35: global game-speed multipliers. 1.0 plays an animation at exactly its authored duration;
# higher = faster. Read these wherever an animation/movement duration is computed so the whole game
# honours the player's preference.
#   card_match_animation_speed  — in-match animations: card placement, energy, retreat, damage
#                                 labels, coin flips, KOs, CPU thinking pauses.
#   item_animation_speed        — reward reveals: gift coin/card flips and costume fade-ins.
#   pack_animation_speed        — the pack opening sequence only.
#   overworld_walking_speed     — the player's default overworld walk/run speed multiplier.
#
# ── UI OVERHAUL 2026-08-30: THREE SETTINGS BECAME ONE ────────────────────────────────────────
# The first three used to be three separate Options rows with three separate saved keys, each on
# its own five-step ladder. They are now driven by ONE "Animation speed" row at slow / medium /
# fast, saved under "animation_speed".
#
# The three MULTIPLIER TABLES stayed separate, and that is the point: a match, a gift reveal and a
# pack tear are authored at different tempos, so "medium" still means 1.25 for a match and 0.75 for
# a pack. One preset key, three ladders. Tune each table on its own.
#
# The old per-ladder "skip" presets are gone too. Skipping is now REDUCE MOTION — one switch that
# collapses all three at once, so the player cannot end up with a skipped pack opening and a slow
# match by accident. It is an accessibility control, not a fourth speed.
#
# Walking speed is deliberately NOT part of this. It affects play, not presentation.
#
# The match intro/outro has NO multiplier — see INTRO_OUTRO_OPTIONS below.
var card_match_animation_speed: float = 1.0
var item_animation_speed: float = 1.0
var pack_animation_speed: float = 0.5    # PACK_SPEED_PRESETS["slow"], the boot default
var overworld_walking_speed: float = 0.6

# The one ladder the player picks from. Three steps, in this order — the Options row is built from
# this array, so adding a step here adds the button.
const ANIMATION_SPEED_OPTIONS := ["slow", "medium", "fast"]

# TWEAKABLE — raising a number speeds that preset up. The three tables are deliberately separate
# and MUST all carry the same three keys as ANIMATION_SPEED_OPTIONS. "medium" does not have to mean
# the same multiplier in each, and does not: a pack tear is a set-piece and runs slower than the
# match it paid for.
# ISSUE #370: slow 10% slower (1.0 -> 0.9), medium and fast 10% faster (1.25 -> 1.375, 2.2 -> 2.42).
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
# ISSUE #98's relabel is preserved: "fast" is the straight 1.0 passthrough where the base durations
# written into Pack_Opening_Manager.gd play exactly as authored, and the default sits one notch
# under it.
const PACK_SPEED_PRESETS := {
	"slow": 0.5,
	"medium": 0.75,
	"fast": 1.0,
}

# ── TEXT SPEED ──────────────────────────────────────────────────────────────────────────
# How fast a message box types its letters out, one at a time. Its own Options row and its own
# saved key ("text_speed"), deliberately separate from the animation ladder: reading pace is a
# different preference from watching pace, and a player who wants a brisk match may still want to
# read at their own speed.
#
# TEXT_BASE_LETTER_DELAY is the authored reference pace of one letter every 0.05s. The multiplier
# DIVIDES it, so a higher number is faster, exactly like the animation tables.
#
# The three presets have been TRIPLED TWICE from their first pass (0.5 / 1.0 / 1.5) on play testing
# — the original "standard" 0.05s per letter read far too slowly in a match. Medium went to 9.0 and
# slow to 4.5; on 2026-10-21 both were eased back (medium 25% slower, slow 40% slower).
#
# At this end of the ladder the frame rate is the real limit: medium wants ~180 letters a second and
# a 60fps frame is 3 of them, so the reveal steps in small chunks rather than single letters. That is
# expected and is what _process() accumulating FRACTIONAL letters is for — nothing is dropped. Push
# much past this and the three presets stop being distinguishable from instant.
#
# Tune the table, not the base delay: the base is what the ladder is expressed relative to.
#
# Reduce motion collapses this to 0.0, which DynamicMessageBox reads as "show the whole line at
# once" — the same accessibility switch that skips every other animation.
const TEXT_SPEED_OPTIONS := ["slow", "medium", "fast"]
# TWEAKABLE — must carry the same three keys as TEXT_SPEED_OPTIONS.
const TEXT_SPEED_PRESETS := {
	"slow": 2.16,    # 4.5 -> 2.7 -> 2.16 (40% then 20% slower, 2026-10-21)
	"medium": 5.4,   # 9.0 -> 6.75 -> 5.4 (25% then 20% slower, 2026-10-21)
	"fast": 13.5,
}
const TEXT_BASE_LETTER_DELAY := 0.05   # seconds per letter at 1.0x
# The live value every message box reads. 0.0 means instant. Derived from the default
# preset rather than from the 1.0x base, so it matches DEFAULT_TEXT_SPEED on a first run.
var text_letter_delay: float = TEXT_BASE_LETTER_DELAY / float(TEXT_SPEED_PRESETS[DEFAULT_TEXT_SPEED])

# The beat a message box holds after mid-line sentence punctuation ("Hey! <pause> Nice to see you.").
# TWEAKABLE — seconds per text speed preset (same keys as TEXT_SPEED_PRESETS). Set directly per
# preset rather than derived from the letter speed, so pause and typing pace tune independently.
# Reduce motion collapses it to 0.0 with the typing.
const TEXT_PUNCTUATION_PAUSES := {
	"slow": 0.7,     # 1.0 -> 1.4 -> 0.7 (2026-10-21)
	"medium": 0.375, # 25% quicker than the old 0.5s
	"fast": 0.083,   # ~0.33 -> 0.167 -> 0.083 (2026-10-21)
}
var text_punctuation_pause: float = TEXT_PUNCTUATION_PAUSES[DEFAULT_TEXT_SPEED]

# Reduce motion. An accessibility switch, not a fourth speed.
#
# SKIP_MULTIPLIER is deliberately huge rather than infinite so scaled_duration() collapses every
# animation to about one frame INSTEAD of skipping the await chains outright — bypassing the awaits
# would desync the match engine. This is the same trick the old per-ladder "skip" presets used; it
# now lives in one place and drives all three domains together.
#
# It also stops the chevron scroll and freezes the selection ring — see UITheme.motion_reduced(),
# which reads reduce_motion_setting directly.
const REDUCE_MOTION_OPTIONS := ["off", "where_possible"]
const SKIP_MULTIPLIER := 100.0

# The match intro/outro is a plain on/off, and stays its own row. Everything in those scenes is
# already click-to-skip and the only thing a multiplier changed was how long the screen sat there —
# so the choice that actually matters is "play it" or "don't".
#
# NOTE the two are NOT the same control: "skip" here bypasses the intro/outro SCREEN entirely, while
# reduce motion keeps the screen and collapses its animations. See is_transition_skipped().
const INTRO_OUTRO_OPTIONS := ["play", "skip"]

const DEFAULT_TEXT_SPEED      := "slow"
const DEFAULT_ANIMATION_SPEED := "slow"
const DEFAULT_REDUCE_MOTION   := "off"
const DEFAULT_INTRO_OUTRO     := "play"

# The player's currently selected preset keys. Persisted in Player_Current_Data.json.
var animation_speed_setting: String   = DEFAULT_ANIMATION_SPEED
var text_speed_setting: String        = DEFAULT_TEXT_SPEED
var reduce_motion_setting: String     = DEFAULT_REDUCE_MOTION
var intro_outro_setting: String       = DEFAULT_INTRO_OUTRO

# The chosen colour theme, persisted alongside the rest. There is deliberately no
# DEFAULT_THEME const here — UITheme owns the list and the default, and a second
# copy of the name would be one more thing to drift. See set_ui_theme().
var ui_theme_setting: String = ""

# SCRAPPED AS AN OPTION (2026-10-26): the bars are now ALWAYS hidden - see
# UITheme.BARS_ALWAYS_HIDDEN. Kept so the feature can be switched back on; while
# that const is true this setting is read by nothing.
#
# Hides the PAINT of the header and footer bars, and nothing else. The bars keep
# their space and every title, chip and button inside them keeps drawing exactly
# where it was, so the contents appear to float over the field. See
# UIKit.ChromeBar._refresh_bar_paint() for why this cannot be plain `visible`.
const HIDE_BARS_OPTIONS := ["no", "yes"]
const DEFAULT_HIDE_BARS := "no"
var hide_bars_setting: String = DEFAULT_HIDE_BARS

# "Board labels": the small captions that name the parts of the match board ("Your
# hand", "Opponent's hand", the benches, Attacks, Energy cards / Tools, Stadium). Its
# own row now rather than part of the tutorial; a new game sets it from the intro
# profile's "board_labels" (on for new / rules, off for played / expert).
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

# "Message box": the dialogue box's own fill. "dark" is the standard deep box with
# light text; "light" swaps ONLY the box for a pale see-through one with dark text.
# Nothing else in the game changes - the field, the chrome and the pills stay put.
# UITheme.msgbox_col("fill") / ("ink") read it; DynamicMessageBox repaints on the
# theme_changed this emits.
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

# "Overworld clock": shows or hides the clock in the corner of the overworld. The clock
# keeps time either way; this only decides whether it is drawn.
const OVERWORLD_CLOCK_OPTIONS := ["off", "on"]
const DEFAULT_OVERWORLD_CLOCK := "on"
# The Options row for this is hidden (2026-11-14), so a saved "off" is ignored on load - otherwise a
# player who had hidden the clock could never get it back.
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

## Windowed sizes, "WxH". Any aspect is fine. Options only lists the ones that fit
## the monitor (window_size_options_fitting()). TWEAKABLE: add or remove entries freely.
const WINDOW_SIZE_OPTIONS := ["1280x720", "1920x1080", "1920x1200", "2560x1080", "2560x1440",
	"3840x1080"]
const DEFAULT_WINDOW_SIZE := "1920x1080"
var window_size_setting: String = DEFAULT_WINDOW_SIZE

## Fullscreen / borderless "Screen area": the SHAPE of the picture on the monitor. "native"
## fills the monitor; any other "WxH" letterboxes the game to that shape (scaled to fit, black
## bars on the sides that don't match) - e.g. 2560x1080 on a 32:9 monitor plays at 21:9 with
## bars left and right. Not filtered by the monitor: a too-wide shape just bars top and bottom.
## TWEAKABLE: the list (it follows WINDOW_SIZE_OPTIONS) and the default.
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

## The canvas stretch "expand" would give a monitor of this shape, so a letterboxed screen lays
## out exactly as a real monitor of that shape would: wider than 16:9 keeps 1080 high and grows
## wide, narrower keeps 1920 wide and grows tall. 2560x1080 -> 2560x1080, 3840x1080 -> 3840x1080,
## 1920x1200 -> 1920x1200, 1280x720 / 2560x1440 -> 1920x1080.
func _canvas_for_shape(shape: Vector2i) -> Vector2i:
	if shape.x <= 0 or shape.y <= 0:
		return BASE_CANVAS
	var aspect := float(shape.x) / float(shape.y)
	var base_aspect := float(BASE_CANVAS.x) / float(BASE_CANVAS.y)
	if aspect >= base_aspect:
		return Vector2i(roundi(BASE_CANVAS.y * aspect), BASE_CANVAS.y)
	return Vector2i(BASE_CANVAS.x, roundi(BASE_CANVAS.x / aspect))

## Fullscreen / borderless with a Screen area picked: the root keeps that shape (black bars).
## Anything else: the project's own expand-to-the-window behaviour.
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
## ISSUE #456: measured against the WHOLE screen, not the usable rect - the taskbar made a 1080p
## monitor's usable area ~1920x1040, so 1920x1080 windowed was never offered on a 1080p screen.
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

## Puts the window into the saved mode and size. Safe to call any time; a no-op
## headless (the autotester) where there is no window to change.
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
				# ISSUE #456: a window the size of the monitor (1920x1080 on a 1080p screen). The game area
				# is pinned to the screen's top-left, nudged down just enough to keep the title bar on screen;
				# the bottom edge runs under the taskbar, which is what a full-size window means.
				DisplayServer.window_set_position(whole.position)
				var deco: Vector2i = DisplayServer.window_get_position() - DisplayServer.window_get_position_with_decorations()
				var pos := whole.position + Vector2i((whole.size.x - want.x) / 2, maxi(0, deco.y))
				DisplayServer.window_set_position(pos)
				print("ISSUE #456 FIX ACTIVE: full-screen-sized window ", want, " placed at ", pos, " (title bar ", deco.y, "px)")
	_apply_canvas_shape(window_mode_setting != "windowed" and fullscreen_size_setting != FULLSCREEN_SIZE_NATIVE)
	print("DISPLAY: ", window_mode_setting, " ", window_size_setting, " screen area ", fullscreen_size_setting,
		" -> canvas ", get_tree().root.get_visible_rect().size if is_inside_tree() else Vector2.ZERO)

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
	# is 21:9, 1920x540 is 32:9. Godot's own --windowed does not beat the project's
	# exclusive-fullscreen mode, hence our own flag.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--window="):
			var want := _parse_window_size(a.trim_prefix("--window="))
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(want)
			print("DISPLAY: --window=", want, " for this run")
			return
	apply_display()

# "Tutorial messages for next match": "on" plays the generic tutorial messages in the NEXT match the player starts, whoever it is against, then turns
# itself back off once that match ends. See Tutorial_Director.gd.
const TUTORIAL_NEXT_MATCH_OPTIONS := ["off", "on"]
var tutorial_next_match_setting: String = "off"
## ISSUE #344: true while a tutorial the player must finish is running (Olly's newby / rules match,
## the newby's follow-up match). Not saved -- Tutorial_Director sets and clears it.
var mandatory_tutorial_running: bool = false

## ISSUE #344: the tutorial row is shown On and can't be changed while a must-finish tutorial is
## running or the newby's follow-up match is still to come.
func tutorial_option_locked() -> bool:
	return mandatory_tutorial_running or bool(progress.get(TUTORIAL_TIPS_KEY, false))


func set_tutorial_next_match(choice: String, save: bool = true) -> void:
	if not choice in TUTORIAL_NEXT_MATCH_OPTIONS:
		push_warning("GameState: unknown tutorial choice '" + choice + "'")
		return
	tutorial_next_match_setting = choice
	if save:
		_save_setting_field("tutorial_next_match", tutorial_next_match_setting)

# Applies a preset key to the live multiplier. Pass save = false to set it without touching the
# save file (used on boot).
## Sets the one animation-speed preset. All three domains follow it through
## _apply_animation_multipliers(), each from its own table.
func set_animation_speed(preset: String, save: bool = true) -> void:
	if not preset in ANIMATION_SPEED_OPTIONS:
		push_warning("GameState: unknown animation speed preset '" + preset + "'")
		return
	animation_speed_setting = preset
	_apply_animation_multipliers()
	if save:
		_save_setting_field("animation_speed", animation_speed_setting)


## Sets the message-box typing speed. The live delay is recomputed in
## _apply_animation_multipliers() so reduce motion always wins while it is on.
func set_text_speed(preset: String, save: bool = true) -> void:
	if not preset in TEXT_SPEED_OPTIONS:
		push_warning("GameState: unknown text speed preset '" + preset + "'")
		return
	text_speed_setting = preset
	_apply_animation_multipliers()
	if save:
		_save_setting_field("text_speed", text_speed_setting)


## Reduce motion. Overrides the speed preset for as long as it is on, so turning it off must
## recompute rather than restore — which is exactly what _apply_animation_multipliers() does.
func set_reduce_motion(choice: String, save: bool = true) -> void:
	if not choice in REDUCE_MOTION_OPTIONS:
		push_warning("GameState: unknown reduce motion choice '" + choice + "'")
		return
	reduce_motion_setting = choice
	_apply_animation_multipliers()
	if save:
		_save_setting_field("reduce_motion", reduce_motion_setting)


## The single place the three live multipliers are computed. Called by both setters, so the pair of
## settings can never disagree with the numbers the game is actually animating at.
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


## Sets the UI colour theme and persists it. Pass save = false on boot.
##
## UITheme owns the list of valid names and the default, so an empty or unknown
## value falls back to UITheme.DEFAULT_THEME rather than to a const copied here.
## That means adding a theme is still a one-file change.
##
## Changing this does NOT repaint anything already on screen — UITheme emits
## theme_changed for the live chrome, but baked button art and every colour a
## screen read at build time only refresh when that screen is rebuilt. The
## Options screen re-enters itself after saving for exactly this reason.
func set_ui_theme(theme_name: String, save: bool = true) -> void:
	var ui := get_node_or_null("/root/UITheme")
	if ui == null:
		return
	var name := theme_name
	# ISSUE #482: themes are hidden - a save that picked another one is put back on the default.
	if ui.THEME_PICKER_HIDDEN and name != ui.DEFAULT_THEME:
		print("ISSUE #482 FIX ACTIVE: theme '", name, "' ignored, picker hidden -> ", ui.DEFAULT_THEME)
		name = ui.DEFAULT_THEME
	if name == "" or not ui.THEMES.has(name):
		if name != "":
			push_warning("GameState: unknown UI theme '" + name + "'")
		name = ui.DEFAULT_THEME
	ui_theme_setting = name
	ui.set_theme(name)
	if save:
		_save_setting_field("ui_theme", ui_theme_setting)


## Shows or hides the chrome bars' paint. Pass save = false on boot.
##
## Emits theme_changed so any bar already on screen picks it up — the Options
## screen is sometimes an overlay with the map still loaded behind it, and that
## map's bars are never rebuilt.
func set_hide_bars(choice: String, save: bool = true) -> void:
	if not choice in HIDE_BARS_OPTIONS:
		push_warning("GameState: unknown hide bars choice '" + choice + "'")
		return
	hide_bars_setting = choice
	var ui := get_node_or_null("/root/UITheme")
	if ui != null:
		ui.theme_changed.emit()
	if save:
		_save_setting_field("hide_bars", hide_bars_setting)

# Reads every saved animation preset out of Player_Current_Data.json and applies it. Called once on
# boot. An unknown value falls back to the default rather than erroring, so a wiped or hand-edited
# save still boots cleanly.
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
	# screen builds. It MUST be applied before the first screen reads a colour or
	# the boot splash paints itself in the default theme and everything after it
	# disagrees. An unknown name falls back inside set_ui_theme().
	set_ui_theme(str(data.get("ui_theme", "")), false)

	var bars: String = str(data.get("hide_bars", DEFAULT_HIDE_BARS))
	if not bars in HIDE_BARS_OPTIONS:
		bars = DEFAULT_HIDE_BARS
	set_hide_bars(bars, false)

	var box_style: String = str(data.get("msgbox_style", DEFAULT_MSGBOX_STYLE))
	set_msgbox_style(box_style if box_style in MSGBOX_STYLE_OPTIONS else DEFAULT_MSGBOX_STYLE, false)

	var labels: String = str(data.get("board_labels", DEFAULT_BOARD_LABELS))
	set_board_labels(labels if labels in BOARD_LABELS_OPTIONS else DEFAULT_BOARD_LABELS, false)

	var clock_choice: String = str(data.get("overworld_clock", DEFAULT_OVERWORLD_CLOCK))
	if OVERWORLD_CLOCK_OPTION_HIDDEN:
		clock_choice = DEFAULT_OVERWORLD_CLOCK
	set_overworld_clock(clock_choice if clock_choice in OVERWORLD_CLOCK_OPTIONS else DEFAULT_OVERWORLD_CLOCK, false)

	var tut: String = str(data.get("tutorial_next_match", "off"))
	set_tutorial_next_match(tut if tut in TUTORIAL_NEXT_MATCH_OPTIONS else "off", false)

# ISSUE #35: the overworld walking-speed presets offered by the Options screen, keyed by the value
# stored in Player_Current_Data.json under "walking_speed". TWEAKABLE — raising a number speeds that
# preset up. Shift-to-run stacks on top of this (run_multiplier in Player_Object_Script.gd), so the
# gap between slow and fast reads more clearly while walking than while sprinting.
const WALKING_SPEED_PRESETS := {
	"slow": 0.6,
	"normal": 1.1,
	"fast": 1.6,
}
const DEFAULT_WALKING_SPEED := "slow"

# The player's currently selected preset key. Persisted in Player_Current_Data.json.
var walking_speed_setting: String = DEFAULT_WALKING_SPEED

# Applies a preset key to the live walking multiplier. Pass save = true to also persist it.
func set_walking_speed(preset: String, save: bool = true) -> void:
	if not WALKING_SPEED_PRESETS.has(preset):
		push_warning("GameState: unknown walking speed preset '" + preset + "'")
		return
	walking_speed_setting = preset
	overworld_walking_speed = WALKING_SPEED_PRESETS[preset]
	if save:
		_save_walking_speed()

# Reads the saved preset out of Player_Current_Data.json and applies it. Called once on boot.
func _load_walking_speed() -> void:
	var data := _read_settings()
	var preset: String = str(data.get("walking_speed", DEFAULT_WALKING_SPEED))
	if not WALKING_SPEED_PRESETS.has(preset):
		preset = DEFAULT_WALKING_SPEED
	set_walking_speed(preset, false)

func _save_walking_speed() -> void:
	_save_setting_field("walking_speed", walking_speed_setting)

# ISSUE #35: the two match-rule variants offered by the Options screen. Each entry is the string
# stored in Player_Current_Data.json, and is copied into the match core's own burn_rules /
# confusion_rules at the start of every match.
#   Confusion — base_set:   retreat flip AFTER paying the energy; tails = energy still discarded
#                           and the Pokemon stays put.
#               fairer:     retreat flip BEFORE paying the energy; tails = 20 self-damage and the
#                           retreat is cancelled, but the energy is kept. (House rule.)
#               modern_era: confusion doesn't affect retreat at all (ex-era rules).
#   Burn      — base_set:   flip between turns; tails = 20 burn damage, and burn never self-cures.
#               modern_era: 20 burn damage every turn, then flip — heads cures the burn.
const CONFUSION_RULE_OPTIONS := ["base_set_confusion_rules", "fairer_confusion_rules", "modern_era_confusion_rules"]
const BURN_RULE_OPTIONS      := ["base_set_burn_rules", "modern_era_burn_rules"]
const DEFAULT_CONFUSION_RULE := "base_set_confusion_rules"
const DEFAULT_BURN_RULE      := "base_set_burn_rules"

var confusion_rule_setting: String = DEFAULT_CONFUSION_RULE
var burn_rule_setting: String = DEFAULT_BURN_RULE

# Applies a rule choice. Pass save = false to set it without touching the save file (used on boot).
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

## ISSUE #298: THE MATCH-RULE ROWS UNLOCK WITH THE FIRST EX CARD.
##
## Confusion and Burn rules only differ in the EX era, so the Options screen
## hides both rows until the player owns at least one card from this set (ex1
## is the first EX set they are ever granted). Change the set here if that
## ever moves. TWEAKABLE.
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

## ISSUE #394: Darkness and Metal Energy arrive with the neo sets. "Unlocked" = the player owns at least
## one card from any neo set. Gates the type pickers (Buzzap, Conversion, Energy Converter...) so they
## don't offer types the player hasn't met yet. Read live (a pack opened mid-session counts at once).
const NEO_SET_IDS := ["neo1", "neo2", "neo3", "neo4", "np"]
func neo_unlocked() -> bool:
	for set_id in NEO_SET_IDS:
		if owns_any_card_in_set(set_id):
			return true
	print("ISSUE #394 FIX ACTIVE: no neo card owned - Darkness/Metal hidden from type pickers")
	return false

# Reads both saved rule choices out of Player_Current_Data.json. Called once on boot.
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

# NOTE: message box colour is deliberately NOT a setting here. Each NPC/opponent carries its own
# `message_colour` in All_NPC_Constant_Data.json and the box is themed per speaker — see
# MessageBoxTheme.

# ─── Audio volume ────────────────────────────────────────────────────────────
# Two independent 0.0 - 1.0 levels, one per audio bus. Unlike every other Options row these are
# continuous rather than a preset key, because they are driven by sliders. The actual decibel
# conversion and the bus wiring live in Sound_Manager_Script.gd; GameState only owns the value and
# its persistence in Player_Current_Data.json ("music_volume" / "sfx_volume").
#
# TWEAKABLE — the level a fresh save boots on. 0.8 rather than 1.0 so there is headroom to turn the
# game UP, which is the more useful direction when the default mix already sits near the ceiling.
const DEFAULT_MUSIC_VOLUME := 0.8
const DEFAULT_SFX_VOLUME   := 0.8
const DEFAULT_CRIES_VOLUME := 0.8

var music_volume_setting: float = DEFAULT_MUSIC_VOLUME
var sfx_volume_setting: float   = DEFAULT_SFX_VOLUME
var cries_volume_setting: float = DEFAULT_CRIES_VOLUME

# Applies a level to the Music bus. Pass save = false while a slider is being dragged so the player
# hears the change immediately without a disk write per pixel of travel — the Options screen commits
# it once, on Save.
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

# Reads both saved levels out of Player_Current_Data.json and applies them. Called once on boot. A
# missing or non-numeric value falls back to the default rather than erroring.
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
# Every Options value lives in user://Settings.json, NOT in a save slot. Settings belong to
# the machine, not to a game: the title screen needs the volume, theme and reduce-motion
# choice before any slot has been picked, and switching slots must not change them.
# The file is not seeded — a missing key falls back to its default in each loader.

# Writes a single key into Settings.json, leaving every other key untouched.
func _save_setting_field(key: String, value) -> void:
	var data := _read_settings()
	data[key] = value
	write_text_atomic(SETTINGS_PATH, JSON.stringify(data, "\t"))   # AUDIT 2026-11-24: safe save

func _read_settings() -> Dictionary:
	return _read_json_dict(SETTINGS_PATH)

func _read_current_data() -> Dictionary:
	return _read_json_dict(PLAYER_CURRENT_DATA_PATH)

## Any JSON file as a Dictionary, or empty if it is missing or malformed.
func _read_json_dict(path: String) -> Dictionary:
	# AUDIT 2026-11-24: save files (user://) fall back to the copy write_text_atomic() keeps, so an unreadable
	# Settings.json / Player_Current_Data.json comes back from its backup instead of reading as empty.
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

# ISSUE #35: shorthands for the three animation multipliers. Prefer these over calling
# scaled_duration() with an explicit multiplier — they keep call sites short enough that wrapping a
# hardcoded duration stays a drop-in edit:
#     await get_tree().create_timer(0.5).timeout
#     await get_tree().create_timer(GameState.match_time(0.5)).timeout
#   match_time() — anything inside a card match
#   item_time()  — gift coin/card flips and costume fade-ins
#   pack_time()  — the pack opening sequence
# The match intro/outro scenes use plain literal durations; they are governed by an on/off choice,
# not a multiplier. Do NOT use any of these for loading throttles or asset-streaming waits — at a
# "skip" preset they collapse to ~0 and would spin those loops.
func match_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, card_match_animation_speed)

func item_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, item_animation_speed)

func pack_time(base_seconds: float) -> float:
	return scaled_duration(base_seconds, pack_animation_speed)

# True when the player has turned the match intro/outro ceremony OFF. Callers bypass whole sequences
# (and their sound) rather than playing them fast — see Match_Start_Intro_Script.gd and
# Match_End_Outro_Script.gd. Note this never suppresses a REWARD reveal: those follow item speed.
#
# This is NOT reduce motion. Reduce motion keeps the intro/outro screen and collapses its
# animations; this removes the screen. Both can be on, and then the screen never appears at all.
func is_transition_skipped() -> bool:
	return intro_outro_setting == "skip"

# True when the player has asked for reduced motion. Read it for anything decorative that a
# multiplier cannot express — the chevron scroll, the selection ring spin, a purely cosmetic drift.
func is_motion_reduced() -> bool:
	return reduce_motion_setting == "where_possible"

# True when the pack opening animation should be bypassed entirely — the buy press jumps straight to
# the finished row of cards. See Pack_Opening_Manager._start_pack_opening().
#
# This used to be its own "skip" preset on the pack speed ladder. It is reduce motion now, so a
# player who wants to stop watching pack tears turns off one switch rather than hunting three rows.
func is_pack_skipped() -> bool:
	return is_motion_reduced()

# TWEAKABLE — how long the intro / outro / best-of-three entrance takes, per Animation speed
# preset. Unlike the three tables above these are DIVISORS turned the other way up: the numbers
# authored into those screens are the FAST timings, and a slower preset stretches them. So a
# higher number here means a SLOWER screen, the opposite of MATCH_SPEED_PRESETS.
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
# element is already at rest on the first frame. That is the difference the player asked for:
# they want to stop the sliding and the fading, not to stop being told who they are about to
# fight. Removing the screen outright is what the separate intro/outro row does.
func transition_time(base_seconds: float) -> float:
	if is_motion_reduced():
		return 0.0
	return base_seconds * float(TRANSITION_SPEED_PRESETS.get(animation_speed_setting, 1.0))

var sleep_wakeup_fade: bool = false
## True from the moment the player agrees to sleep until the next map loads. The overworld
## clock stays hidden and keeps the night's time drawn meanwhile, so it only peeks (and sweeps
## to the morning) once the player has woken up. Cleared at the top of BaseMapScene._ready.
var going_to_bed: bool = false

# ISSUE #53: when a sub-menu (deck/costume/coin/sleeves/options/info) closes back to the standalone
# Main Menu, the menu redirects to the saved map scene with this flag set so the map is reloaded and
# the main menu is reopened as a transparent overlay on top of it (rather than showing black behind).
var reopen_menu_overlay: bool = false

# ISSUE #53 (retest): the live map scene registers itself here while its main-menu overlay is open.
# Sub-menus are then opened/closed as overlays on top of the still-loaded map, so returning to the
# main menu is instant instead of triggering a full world reload (the long black screen). Both
# helpers return false when there is no host (e.g. the menu was reached from a non-map scene), so
# every caller can fall back to the old change_scene behaviour.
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
# Ephemeral — never saved to disk. Quitting the app mid-series
# resets the player to challenging the opponent fresh.
# Driven by an opponent's optional "match_format" field
# (e.g. "best_of_3"). Mid-series rematches bypass the outro and
# route straight to the intro; only the deciding game shows
# the outro/rewards.
var series_active: bool = false
var series_format: String = ""
var series_opponent_name: String = ""
var series_wins: int = 0
var series_losses: int = 0
var series_required_to_win: int = 0
var series_total_games: int = 0
var series_round_results: Array = []
## Each game's result ("win"/"loss") in the series that just ended, kept because
## clear_match_series() wipes series_round_results. Written by the Best_Of_3 transition as it
## hands a decided series to the outro, and by a forfeit. Empty for a single match. The outro
## reads it for the clock (score_match_for_time) and clears it.
var last_series_results: Array = []
## The match just ended by the player forfeiting. Read and cleared with last_series_results.
var last_match_forfeited: bool = false
## Whether the last match or series was won. Set by the outro for the overworld, because
## battle_result is cleared on the way back (the late goodbye picks its line from this).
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
# CURRENT SCENE PERSISTENCE
# Tracks the player's current map and position so that the
# splash-screen entry point can resume them at the right place
# after the game restarts. Updated whenever the player moves
# between map scenes.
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
# writes it to disk. Called on window close so a quit-mid-walk doesn't lose
# the player's actual position.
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
# MENU RETURN STATE
# Set by a map scene before opening the main menu so the player
# can be restored to the exact spot when the menu closes.
# Survives navigation through sub-menus (deck builder, options,
# coin case, trainer card) and is consumed by the destination
# map scene's _ready.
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
## splash. The splash reads and clears it: no loading animation, straight to
## "Press any key", fading in from the black the game faded out to.
var skip_title_intro: bool = false

# Progress tracking
var progress: Dictionary = {}

# ============================================================
# SAVE SLOTS
# ============================================================
# Every per-game file lives in its own slot folder, user://Save_Slot_<n>/:
#   Player_Game_Progress.json, Player_Current_Data.json, Nature_guide.json,
#   Player_Owned_Cards/, Player_Decks/
# Decks are PER SLOT — a new game starts with only the seeded starter deck.
#
# The paths below are properties, not consts: they always point into the slot in
# `current_slot`, so every caller that reads GameState.PROGRESS_PATH and friends
# follows the slot without knowing slots exist. Pick a slot with load_slot() or
# start_new_game(); never assign current_slot by hand, the in-memory progress has
# to be reloaded with it (see the save-file invariant on reset_new_game below).
#
# Options are NOT in a slot — see SETTINGS_PATH. Match logs and autotest output
# stay at the user:// root too; they are dev tools, not save data.
#
# A slot counts as a SAVE only once its first-launch setup is finished
# (first_launch_complete). A slot that was seeded but abandoned during setup shows
# as Empty and is wiped by the next New Game in it.
const SAVE_SLOT_COUNT := 3
const SETTINGS_PATH := "user://Settings.json"

var current_slot: int = 1

func slot_folder(slot: int) -> String:
	return "user://Save_Slot_%d/" % slot

var PROGRESS_PATH: String:
	get: return slot_folder(current_slot) + "Player_Game_Progress.json"
var PLAYER_CURRENT_DATA_PATH: String:
	get: return slot_folder(current_slot) + "Player_Current_Data.json"
var OWNED_CARDS_FOLDER: String:
	get: return slot_folder(current_slot) + "Player_Owned_Cards/"
var PLAYER_DECKS_FOLDER: String:
	get: return slot_folder(current_slot) + "Player_Decks/"
var NATURE_GUIDE_PATH: String:
	get: return slot_folder(current_slot) + "Nature_guide.json"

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
# ISSUE #254 - CLICK QUEUEING
# ============================================================
# REVERTED at the user's request (01/09/2026 retest 2). There WAS a global
# `_input` here that swallowed any mouse press arriving within 260ms of the last
# accepted one. It is gone, and deliberately not coming back.
#
# Why the whole idea was wrong: a time window can only ever say "that click came
# too soon", and the symptom the player actually sees - a button that keeps
# firing after they have stopped clicking - is a SLOW SCREEN, not a fast player.
# When a handler takes 300ms to redraw, every one of the player's clicks is
# hundreds of ms apart and every one of them is legitimate, so no window catches
# them; meanwhile the window is busy eating deliberate clicks on every fast
# screen in the game. It cost real input and bought nothing.
#
# The fix that does work is per-screen and is the opposite shape: a control that
# starts something is held DISABLED until the thing it started is on screen. See
# Pack_Purchase_Script._step_to_current_set for the worked example, and
# UIKit.hold_buttons() for the helper to do it on any other screen that shows the
# same symptom.


func _ready():
	_load_animation_speed()   # ISSUE #35: apply the saved Options animation-speed preset
	_load_display()
	_load_walking_speed()     # ISSUE #35: apply the saved Options overworld walking-speed preset
	_load_rule_settings()     # ISSUE #35: apply the saved Options confusion / burn rule choices
	_load_audio_volumes()     # apply the saved Options music / SFX volume levels to the audio buses

	# The LAST slot played is loaded on boot, before the title screen has asked. That is
	# what keeps a map scene run straight from the editor, and the autotester, working:
	# they never pass through the save select. The title screen calls load_slot() /
	# start_new_game() again for whichever slot the player actually picks.
	current_slot = clampi(int(_read_settings().get("last_slot", 1)), 1, SAVE_SLOT_COUNT)
	_ensure_user_data_exists()
	load_progress()

# ============================================================
# SLOT SEEDING (res:// → user://Save_Slot_<n>/)
# ============================================================

func _ensure_user_data_exists():
	DirAccess.make_dir_recursive_absolute(slot_folder(current_slot))
	# AUDIT 2026-11-24: put back anything a crash mid-save left unreadable BEFORE seeding, which would otherwise
	# copy a fresh seed over a missing file (a blank collection).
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
	print("Copied seed file: ", seed_path, " -> ", dest_path)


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
# Called from the title screen's save select. Nothing else should switch slots.
#
# ── WHY EVERY SWITCH RELOADS ─────────────────────────────────
# `progress` is held in memory for the whole session and save_progress() writes
# the WHOLE dictionary. Pointing current_slot somewhere else without reloading
# would leave the old slot sitting in RAM, and the very next add_cash() would
# write all of it into the new slot — see the save-file invariant note above.

## Makes `slot` the live save: seeds anything missing, re-reads it, and remembers it
## as the slot to boot into next time.
func load_slot(slot: int) -> void:
	current_slot = clampi(slot, 1, SAVE_SLOT_COUNT)
	_save_setting_field("last_slot", current_slot)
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

	# Session state that outlived the slot it described.
	clear_menu_return_state()
	player_position = Vector2.ZERO
	last_interior_scene = ""
	last_player_direction = "down"


## Wipes `slot` back to the shipped seed and makes it the live save. EVERYTHING in
## the slot goes, decks included — a new game starts with the starter deck only.
## Stamps today's date as the slot's "Trainer since".
func start_new_game(slot: int) -> void:
	_delete_folder_recursive(slot_folder(clampi(slot, 1, SAVE_SLOT_COUNT)))
	load_slot(slot)
	progress["trainer_since"] = today_string()
	save_progress()


## Deletes a slot outright. If it was the live slot, the live slot is re-seeded
## empty so nothing in memory still describes the deleted game.
func delete_slot(slot: int) -> void:
	_delete_folder_recursive(slot_folder(slot))
	if slot == current_slot:
		load_slot(slot)


## True when `slot` holds a game that has been through first-launch setup.
func slot_has_save(slot: int) -> bool:
	var prog := _read_json_dict(slot_folder(slot) + "Player_Game_Progress.json")
	return bool(prog.get("first_launch_complete", false))


## What the save select draws for one slot, read straight off its files without
## loading it. Empty Dictionary for an empty slot.
func get_slot_summary(slot: int) -> Dictionary:
	if not slot_has_save(slot):
		return {}
	var folder := slot_folder(slot)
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
	}


## Today's date as dd/mm/yyyy, from the system clock.
func today_string() -> String:
	var d := Time.get_date_dict_from_system()
	return "%02d/%02d/%04d" % [d["day"], d["month"], d["year"]]


## Removes a user:// folder and everything under it.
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
	# AUDIT 2026-11-24: an unreadable progress file used to be replaced by a near-empty one (and saved straight over
	# it at the end of this function) - a crash mid-write cost the whole game. Now the last good copy is recovered.
	var parsed = read_json_with_recovery(PROGRESS_PATH)
	if parsed is Dictionary:
		progress = parsed
	else:
		progress = {"opponents_beaten": [], "cash": 0, "coins": [], "costumes": []}
		save_progress()

	# Ensure all expected fields exist for saves created before this update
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
	# once raised. An opponent-derived flag is seeded from its own source of truth, so a save
	# that already beat that opponent starts with the flag up rather than never getting it.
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

	# ISSUE #131: the three starter card backs the player owns from the very first launch.
	# Kept in step with the "sleeves" array in Player_Data/Player_Game_Progress.json, which is
	# what a brand-new save actually copies -- this branch only catches a save made before the
	# key existed. "default" used to stand in here and matched no file on disk, so the sleeve
	# grid had nothing to show and _resolve_sleeve_path() fell through to its hardcoded default.
	if not progress.has("sleeves"):
		progress["sleeves"] = STARTER_SLEEVES.duplicate()

	# Migrate old coin filenames from "coin_pikachu_gold.png" to "Pikachu Gold.png"
	var coins_arr : Array = progress.get("coins", [])
	var migrated_any := false
	for i in coins_arr.size():
		if (coins_arr[i] as String).begins_with("coin_"):
			coins_arr[i] = _migrate_old_coin_name(coins_arr[i])
			migrated_any = true
	if migrated_any:
		progress["coins"] = coins_arr

	save_progress()

## MEDALS: set whenever something that could earn a medal was written (progress saved, cards given or
## opened). Base_Map_Scene's medal watch clears it and re-checks - so a medal is announced soon after
## the thing that earned it, not only on the next map load.
var medals_dirty: bool = true

func save_progress():
	medals_dirty = true
	if _save_hold > 0:
		_save_pending = true   # written once, by the release_saves() that ends the batch
		return
	write_text_atomic(PROGRESS_PATH, JSON.stringify(progress, "\t"))


## SAVE BATCHING (audit 2026-11-30): every set_pokemon_flag* call saves the WHOLE progress file
## (~40KB, atomic: write + two renames). A loop over the roster used to do that 2-3 times per
## Pokemon in one frame. hold_saves() ... release_saves() around such a loop makes it ONE write.
## Pairs must match, with no await in between (the hold is global).
var _save_hold: int = 0
var _save_pending: bool = false

func hold_saves() -> void:
	_save_hold += 1

func release_saves() -> void:
	_save_hold = maxi(_save_hold - 1, 0)
	if _save_hold == 0 and _save_pending:
		_save_pending = false
		save_progress()


## AUDIT 2026-11-24: SAFE SAVE. Writes `text` to `path` so a crash, power cut or full disk part-way through can
## never leave a half-written file: the new text goes to "<path>.tmp" first and is only swapped in once it is
## complete; the copy it replaces is kept as "<path>.bak" (one save old). read_json_with_recovery() reads them back.
## Returns false (and leaves the old file untouched) when the write fails.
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


## AUDIT 2026-11-24: every save file in `folder` (and its sub-folders) that has a ".tmp" / ".bak" beside it and is
## itself missing or unreadable is restored from that copy (read_json_with_recovery). Only files with a backup
## beside them are parsed.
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

## AUDIT 2026-11-24: the parsed JSON at `path`, or - when that file is missing or unreadable - the newest good copy
## write_text_atomic() left behind (".tmp" = a complete write that crashed before the swap, then ".bak" = the save
## before). An unreadable file is set aside as "<path>.corrupt" rather than lost, and the recovered copy is put back
## in its place. null when nothing usable exists.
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


## Records the new-game answers and sets the clock to the arrival night. Called
## by the setup screen just before mark_first_launch_complete(), which saves.
func apply_new_game_answers(familiarity: String, hard_mode: bool) -> void:
	progress["familiarity"] = familiarity
	# Hard Mode is only ever offered to the "experienced" answer.
	progress["hard_mode"] = hard_mode and familiarity == FAMILIARITY_EXPERT
	var profile := get_intro_profile()
	progress["date"] = profile["start_date"]
	progress["time"] = profile["start_time"]
	# Board labels default from the answer: on for the two learning profiles, off for
	# the two that already know the game. Options can change it either way after.
	set_board_labels("on" if bool(profile.get("board_labels", true)) else "off")
	# Only a bedtime arrival is shut in until bed; an evening one is out with Olly at once.
	if profile["start_time"] == "Bedtime":
		progress[ARRIVAL_NIGHT_KEY] = true


# ============================================================
# THE ARRIVAL NIGHT — from the taxi to the first sleep
# ============================================================
# True from the new game until the player first goes to bed. While it is set the
# front door will not let them back out, and the bed asks the profile's question.
const ARRIVAL_NIGHT_KEY := "arrival_night"
const ARRIVAL_DOOR_TEXT := "I'm too tired and it's way too late to go back out now! I really need to go to bed..."

const BED_SLEEP_PROMPT_DEFAULT := "Should I go to sleep now?"
# Added to the usual prompt on the night of that date.
const BED_SLEEP_PROMPT_NIGHT_EXTRAS: Dictionary = {
	1: "Hopefully the beach is open tomorrow.",
	2: "The SS Anne docks tomorrow. I've never seen it with my own eyes!",
	3: "Hopefully the forest will be open again in the morning.",
	7: "The Gym Hero Challenge registration opens in the morning.",
	8: "The Gym Hero Challenge starts tomorrow!"
}


func is_arrival_night() -> bool:
	return bool(progress.get(ARRIVAL_NIGHT_KEY, false))


## What the bed asks tonight.
func sleep_prompt_text() -> String:
	if is_arrival_night():
		var custom: String = get_intro_profile().get("sleep_prompt", "")
		if custom != "":
			return custom
	var extra: String = BED_SLEEP_PROMPT_NIGHT_EXTRAS.get(get_date(), "")
	if extra != "":
		return BED_SLEEP_PROMPT_DEFAULT + " " + extra
	return BED_SLEEP_PROMPT_DEFAULT


## Sleeps through to the next day. The arrival night wakes up to the profile's
## wake_time ("rules" sleeps in to the afternoon); every other night to the morning.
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
# Olly gives one). Granting a deck gives its cards, copies the deck file into the
# save and makes it the active deck.

const STARTER_DECKS_FOLDER := "res://Player_Data/Starter_Decks/"
const STARTER_DECK_BASIC   := "Basic Starter Deck"
# The three pair decks, by name stem. " Starter Deck" or " Deck" is appended.
const STARTER_DECK_PAIRS: Array = ["Water Fight", "Grass Psy", "Fire Shock"]
# Olly's pick against the player's: "weak" is the one the player's deck beats.
const OLLY_DECK_WEAK := {"Fire Shock": "Grass Psy", "Water Fight": "Fire Shock", "Grass Psy": "Water Fight"}
const OLLY_DECK_STRONG := {"Fire Shock": "Water Fight", "Water Fight": "Grass Psy", "Grass Psy": "Fire Shock"}
# Hard Mode's draft: art ids, one per pack (4 Base Set, 4 Jungle, 4 Fossil - one more of each
# added 2026-11-03).
const HARD_MODE_DRAFT_PACKS := [
	"base1_a", "base1_b", "base1_c", "base1_a",
	"base2_a", "base2_b", "base2_c", "base2_a",
	"base3_a", "base3_b", "base3_c", "base3_a",
]

# The one-off bonus packs Olly hands over after the match. Fixed contents, opened
# like a normal pack: the art id IS the key (Image_Assets/Packs/<id>.png).
const FIXED_PACKS := {
	# Newby: Farfetch'd x2, Starmie x2, Dugtrio x2, Raticate x2, Bulbasaur x2, Ivysaur, Abra x2,
	# Kadabra, Maintenance, Pokedex, Energy Retrieval, Double Colorless Energy.
	"starter1_a": ["base1-27", "base1-27", "base1-64", "base1-64", "base1-19", "base1-19",
		"base1-40", "base1-40", "base1-44", "base1-44", "base1-30", "base1-43", "base1-43",
		"base1-32", "base1-83", "base1-87", "base1-81", "base1-96"],
	# "rules", by the pair picked: the evolutions the Starter Deck is missing next to the full Deck.
	# Fire Shock: Charmander, Charmeleon x2, Growlithe, Arcanine x2, Pikachu, Raichu x2, Magnemite, Magneton x2.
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
## once the drafted deck is saved. Non-empty puts the deck builder in draft mode.
var draft_deck_return_scene: String = ""

## Overlaid on the opponent's character-file entry by the match intro, the match and
## the outro, so a story battle can change its deck, prizes and rewards for one fight
## (Olly's intro). Set by MapManager.start_forced_battle(); cleared by every other battle.
var forced_opponent_overrides: Dictionary = {}

## Set when the newby player wins Olly's scripted match: their NEXT match plays the key
## tips (Tutorial_Director "tips" mode), which clears it when that match ends.
const TUTORIAL_TIPS_KEY := "tutorial_tips_next_match"

## "Fire Shock" etc. -- the player's pair, once Olly's deck choice is made.
const INTRO_PAIR_KEY := "intro_deck_pair"
## Raised when Olly's match is over. Unlocks the menu's deck, coin and sleeve screens.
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


## The deck's cards as a give_cards() string, basic Energy left out: no owned-cards
## file tracks basic Energy (it is unlimited, from the deck builder's energy section).
func starter_deck_card_csv(deck_name: String) -> String:
	var deck = JSON.parse_string(FileAccess.get_file_as_string(STARTER_DECKS_FOLDER + deck_name + ".json"))
	if not deck is Array:
		push_error("GameState: no starter deck " + deck_name)
		return ""
	var basic_energy: Array = []
	for ids in ENERGY_STYLES.values():
		basic_energy.append_array(ids)
	var ids: PackedStringArray = []
	for entry in deck:
		var id := String(entry.get("id", ""))
		if id == "" or id in basic_energy:
			continue
		for i in int(entry.get("count", 0)):
			ids.append(id)
	return ", ".join(ids)


## Gives the deck's cards, saves the deck into this slot and makes it the active one.
func grant_starter_deck(deck_name: String) -> void:
	var csv := starter_deck_card_csv(deck_name)
	if csv == "":
		return
	give_cards(csv)

	DirAccess.make_dir_recursive_absolute(PLAYER_DECKS_FOLDER)
	var text := FileAccess.get_file_as_string(STARTER_DECKS_FOLDER + deck_name + ".json")
	var out := FileAccess.open(PLAYER_DECKS_FOLDER + deck_name + ".json", FileAccess.WRITE)
	if out != null:
		out.store_string(text)
		out.close()

	var current := _read_current_data()
	current["deck"] = deck_name
	write_text_atomic(PLAYER_CURRENT_DATA_PATH, JSON.stringify(current, "\t"))   # AUDIT 2026-11-24: safe save


# ============================================================
# INTRO CHECKPOINT — quitting Olly's intro part-way puts it back
# ============================================================
# The intro has two checkpoints and nothing in between counts: stepping outside to meet
# Olly (OllyIntroCutscene start), and the match being decided (won, or lost for good).
# Hard Mode has one more: the drafted deck being saved.
#
# A checkpoint is a COPY of the slot's save files -- progress (which holds the map and
# position), current data, owned cards and decks -- in INTRO_CHECKPOINT_DIR. If the slot
# is loaded while one exists, the copy is put back: the deck Olly gave, the pack cards,
# a half-built deck and a match that was quit all vanish, and the scene plays again
# (Hard Mode rolls nine new packs). Deciding the match deletes the checkpoint (outro).

const INTRO_CHECKPOINT_DIR := "_intro_checkpoint/"
## Set in a checkpoint's copy of progress: Olly runs up again on load, wherever the
## player stands (see OllyIntroCutscene.should_run).
const INTRO_RESTART_KEY := "olly_intro_restart"


func _intro_checkpoint_folder() -> String:
	return slot_folder(current_slot) + INTRO_CHECKPOINT_DIR


## Snapshots the slot as it stands now. `restart_scene` marks the copy so the intro
## replays from Olly's arrival when it is restored.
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
	print("INTRO CHECKPOINT: saved", " (replays Olly's arrival)" if restart_scene else "")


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
	print("INTRO CHECKPOINT: restored -- Olly's intro picks up from its last checkpoint")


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
# Every slot has a points target (time_points_to_advance). Matches, fish and opened packs add points.
# settle_time_points() moves the slot on once the target is reached and CARRIES any spare points
# into the next slot. It runs at the end of a match (outro), when a caught fish is let go
# (MapManager.finish_fishing) and on every map load (BaseMapScene._ready). Bedtime never moves to
# another slot; points still run the clock on through the small hours until the bed.
#
# The clock face: a slot is 4 hours, so a 40-point slot is 10 points an hour. Days 1 and 2 have
# shorter slots, which makes each point worth more of the hand (clock_hours).
#
# Days 1 and 2: only a FIRST win scores. Everything else scores nothing.
# Day 3 on: see the TIME_POINTS values below.
#
# Best of 3: each game won scores +10 against an opponent not yet beaten or +6 against one
# already beaten, each game lost scores +4, then the series result scores the same as a single
# match (first win +10, rematch win +6, loss +4). So a first win at 2-0 is 10+10+10 = 30, at 2-1
# is 10+4+10+10 = 34, and a loss to a new opponent at 1-2 is 10+4+4+4 = 22. A forfeit scores the
# games already finished plus TIME_POINTS_FORFEIT, with no series result, so forfeiting at the
# start of a series is never a faster way to skip time than forfeiting a single match.

## TWEAKABLE -- the points target for each slot.
const TIME_POINTS_DAY_1 := 20               # 2 first wins
const TIME_POINTS_DAY_2 := 30               # 3 first wins
const TIME_POINTS_PER_SLOT := 40            # day 3 on: 4 first wins, 7 rematches or 10 losses

## TWEAKABLE -- what each result is worth.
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
	if CafeBreakfastCutscene.is_active():
		return
	var total: int = get_time_points() + amount
	# Registration morning (day 3) before the TCG Tracker App: the clock stops at
	# TownHallTrioCutscene.MORNING_POINTS_CAP (10am) - the Town Hall is the only way on.
	if TownHallTrioCutscene.morning_locked():
		total = maxi(get_time_points(), mini(total, TownHallTrioCutscene.MORNING_POINTS_CAP))
	progress["time_points"] = total
	save_progress()


# ---- The café morning (day 2, every start but Expert) -----------------------------------------
## TWEAKABLE -- what each Olly / Ellie / Alexander match is worth on the café morning, won or lost.
## Olly + Ellie + Alexander = 30 = the whole day-2 slot. The slot itself never moves on points
## that morning: the café jumps to the afternoon once Ellie's and Alexander's matches are played
## (with or without Olly's), with the points zeroed.
const TIME_POINTS_CAFE_BATTLE := 10
const CAFE_MORNING_BATTLERS := ["Olly", "Ellie", "Alexander"]

## The outro's scoring call for a finished match on the café morning: Olly (outside the house on
## "played", or at the café), Ellie or Alexander score TIME_POINTS_CAFE_BATTLE, anyone else nothing.
## Writes the points directly - add_time_points() is shut that morning.
func score_cafe_morning_battle() -> void:
	if not CafeBreakfastCutscene.is_active():
		return
	if not (battle_display_name(current_opponent_name) in CAFE_MORNING_BATTLERS):
		return
	progress["time_points"] = mini(get_time_points() + TIME_POINTS_CAFE_BATTLE, time_points_to_advance())
	save_progress()


## From day 3, like fish. Pack screens are off the map, so a slot change lands as the map comes back.
func add_pack_opened_time() -> void:
	if extras_advance_time():
		add_time_points(TIME_POINTS_PACK)


## Fish and packs move the clock from day 3, morning included (2026-11-12, user: briefly frozen
## until the afternoon, then put back). Until the player registers on morning 3 everything is
## still capped at TownHallTrioCutscene.MORNING_POINTS_CAP by add_time_points().
func extras_advance_time() -> bool:
	return every_match_advances_time()


## True when enough points have built up to move into the next slot. Never on the café morning:
## only the café scene moves that morning on, straight to the afternoon with the points zeroed.
func time_slot_change_due() -> bool:
	if CafeBreakfastCutscene.is_active() or TownHallTrioCutscene.morning_locked():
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
## TWEAKABLE -- the latest the clock can show (7:54am), so it never runs into the 8am wake-up.
const CLOCK_LATEST_HOUR := 31.9
## TWEAKABLE -- no casting from this hour on (26 = 2am).
const FISHING_LAST_HOUR := 26.0


## The time right now in hours (9.8 = 9:48am, 25.0 = 1am). The slot and points alone decide
## it, so the clock can never disagree with the slot.
func clock_hours() -> float:
	var time := get_time()
	var start: float = CLOCK_SLOT_START.get(time, 8.0)
	var hours: float = start + CLOCK_HOURS_PER_SLOT * float(get_time_points()) / float(time_points_to_advance())
	if time == "Bedtime":
		return minf(hours, CLOCK_LATEST_HOUR)
	return minf(hours, start + CLOCK_HOURS_PER_SLOT)


## The slot an hour value falls in. The clock uses this while its hand sweeps past a boundary.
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


## "8am", "12pm", "12am", "1am". The digital time only ever shows the whole hour.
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


## Called by the outro once per finished match or series. `series_results` holds each finished
## game's "win"/"loss" and is empty for a single match. `new_opponent` is true when this opponent
## had not been beaten before this match, whatever the result.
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
	var result_points: int = TIME_POINTS_LOSS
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
	# Safety reset: zero every owned card and lock all pack sets so a game
	# reset always starts clean regardless of leftover user:// data.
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
					write_text_atomic(path, JSON.stringify(data, "\t"))   # AUDIT 2026-11-24: safe save
		fname = dir.get_next()
	dir.list_dir_end()

# Converts old "coin_pikachu_gold_1.png" format to "Pikachu Gold 1.png".
# Handles teamXXX compound words (teamplasma → Team Plasma, etc.).
func _migrate_old_coin_name(old: String) -> String:
	var base := old.replace("coin_", "").replace(".png", "")
	for team in ["teamplasma", "teamrocket", "teamaqua", "teammagma"]:
		base = base.replace(team, team.substr(0, 4) + "_" + team.substr(4))
	var parts := base.split("_")
	var titled : Array = []
	for p in parts:
		if p.length() > 0:
			titled.append(p.substr(0, 1).to_upper() + p.substr(1))
	return " ".join(titled) + ".png"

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

## MEDALS: a lifetime counter (coin_flips_total, prizes_taken_total ...). Does NOT save - these tick
## inside matches, and the match's result (record_match_result) saves once at the end.
func bump_counter(key: String, amount: int = 1) -> void:
	if test_match_mode or autotest != null:
		return
	progress[key] = int(progress.get(key, 0)) + amount

## MEDALS: called once per finished match (each game of a Best-of-3) with what the match proved:
## { "archetypes": ["type:Fire", "leader:Brock"], "flawless": bool, "deckout": bool, "stats": MatchStats.to_dict }.
## A win tallies each archetype the player's deck qualified for, the flawless / deck-out win counters and the
## MATCH FEATS records (record_match_feats). A loss records nothing - a Board Wipe in a lost game earns no medal.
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
const BONUS_BEST_KEY := "bonus_best"     # progress: bonus id -> highest tier reached in any WON game
const MATCH_BEST_KEY := "match_best"     # progress: stat -> best single WON game (flips_heads, flips_tails)
const MATCH_TOTALS_KEY := "match_totals" # progress: stat -> running total over WON games

## MATCH FEATS medals (Medals.json group "Match Feats", read by MedalData "bonus:" / "best:" / "total:" stats).
## Every bonus League.game_bonuses() pays for this game - whether or not the league is live yet - keeps its
## highest tier, plus the single-game coin bests and the running totals. Callers pass WON games only.
## Does not save: record_medal_match's caller path saves.
func record_match_feats(stats: Dictionary) -> void:
	if stats.is_empty():
		return
	var best: Dictionary = progress.get(BONUS_BEST_KEY, {})
	for b in League.game_bonuses(stats):
		var id := String(b["id"])
		best[id] = maxi(int(best.get(id, 0)), int(b["tier"]))
	progress[BONUS_BEST_KEY] = best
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
# been handed over. Only the "base" league exists for now.

const LEAGUE_ID := "base"

## The league is live (points paid, shown, spent) once the player has registered - the TCG Tracker item.
func league_active() -> bool:
	return has_item("Map")   # MapManager.TRACKER_ITEM

func _league_wallet(league_id: String = LEAGUE_ID) -> Dictionary:
	var all: Dictionary = progress.get("leagues", {})
	if not all.has(league_id):
		all[league_id] = {"lp": 0, "xp": 0, "rank_claimed": 1}
	progress["leagues"] = all
	return all[league_id]

func league_lp(league_id: String = LEAGUE_ID) -> int:
	return int(_league_wallet(league_id).get("lp", 0))

func league_xp(league_id: String = LEAGUE_ID) -> int:
	return int(_league_wallet(league_id).get("xp", 0))

func league_rank(league_id: String = LEAGUE_ID) -> int:
	return League.rank_for_xp(league_xp(league_id))

## Adds earned LP (spendable AND toward the rank). Returns the rank the player was before, so a caller can tell
## whether this ranked them up.
func league_add(amount: int, league_id: String = LEAGUE_ID) -> int:
	var before := league_rank(league_id)
	if amount > 0:
		var w := _league_wallet(league_id)
		w["lp"] = int(w.get("lp", 0)) + amount
		w["xp"] = int(w.get("xp", 0)) + amount
		save_progress()
	return before

## Spends LP (a shop). False if the player can't afford it.
func league_spend(amount: int, league_id: String = LEAGUE_ID) -> bool:
	var w := _league_wallet(league_id)
	if int(w.get("lp", 0)) < amount:
		return false
	w["lp"] = int(w["lp"]) - amount
	save_progress()
	return true

## Highest rank whose Town Hall reward has been claimed (rank-up rewards are claimed by returning to the Town Hall).
func league_rank_claimed(league_id: String = LEAGUE_ID) -> int:
	return int(_league_wallet(league_id).get("rank_claimed", 1))

func league_set_rank_claimed(rank: int, league_id: String = LEAGUE_ID) -> void:
	_league_wallet(league_id)["rank_claimed"] = rank
	save_progress()

## Raw MatchStats of every game WON in the current match / best-of series; the outro turns them into bonus rows
## (League.compute_final) and clears them. Lost games are never added.
var league_game_stats: Array = []

# ============================================================
# FISH COINS
# ============================================================
# The fishing currency. Earned by landing fish (FishingData.fish_coin_reward), spent
# only at the Fish Shop alongside cash, so better rods and fishing trips sit behind
# actually having fished. Never shown anywhere else.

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

## One fish beamed into the tanks. The caller checks for room first (FishShopTanks).
func record_fish_sent(species: String) -> void:
	var rec := _fish_shop_record()
	rec["sent"][species] = fish_sent_count(species) + 1
	rec["sent_total"] = fish_sent_total() + 1
	save_progress()

## DEBUG (DEL menu): overwrite the sent tally. `per_species` replaces the per-species
## counts when given; `rung` replaces the rung-calls list; reveal ids in `reveal_on` are
## added and those in `reveal_off` removed.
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
# call uses. Feeds the "Record vs <opponent>" item on the win and loss screens.
#
# This is a SERIES-LEVEL tally, not a game-level one: a best-of-three counts once,
# when it is decided, because that is what the player would call a match. The
# rounds inside it are the round tracker's business.
#
# `opponents_beaten` is a set and cannot answer this — it knows whether you have
# ever won, not how many times, and nothing at all about losses.
const OPPONENT_RECORD_KEY := "opponent_records"

## The pair for one opponent as [wins, losses]. An opponent never fought reads
## 0 – 0, which is the correct thing to show on a first meeting.
func get_opponent_record(opponent_name: String) -> Array:
	var records: Dictionary = progress.get(OPPONENT_RECORD_KEY, {})
	var entry: Dictionary = records.get(opponent_name, {})
	return [int(entry.get("w", 0)), int(entry.get("l", 0))]


## Adds one finished MATCH to an opponent's record. Called from the outro, which
## runs once per match — including the deciding game of a best-of-three, and not
## on the rounds before it. Test matches are ignored: they have no real opponent.
func record_opponent_result(opponent_name: String, won: bool) -> void:
	if test_match_mode or opponent_name == "":
		return
	if not progress.has(OPPONENT_RECORD_KEY):
		progress[OPPONENT_RECORD_KEY] = {}
	var records: Dictionary = progress[OPPONENT_RECORD_KEY]
	var entry: Dictionary = records.get(opponent_name, {"w": 0, "l": 0})
	entry["w" if won else "l"] = int(entry.get("w" if won else "l", 0)) + 1
	records[opponent_name] = entry
	save_progress()

# ============================================================
# STORY FLAGS
# ============================================================
# One-way global switches for milestones the whole game keys off. They live as plain
# top-level keys in `progress` because that is exactly what the character-schedule gate
# "requires: flag: NAME" already reads — declaring a flag here makes it usable in every
# character JSON with no extra plumbing.

## Raised the first time the player beats Gym Challenge Giovanni, i.e. the whole Gym
## Challenge is complete. Currently gates the Gym packs at the Weighed Pack Seller.
const GYM_CHALLENGE_COMPLETE_FLAG := "gym_challenge_complete"
## Bought from the Town Hall Receptionist ($50) once the Gym Challenge is complete. Opens
## the stairs to the TCG club upstairs (Town_Hall.gd) and moves the security guard aside.
const TOWN_HALL_CLUB_FLAG := "town_hall_club_member"
## Paid at the Gym Challenge Reception ($100, Gym Receptionist 1) by showing the Medal of
## Elders. Lets the player through the Gym Security guard into the Gym Challenge Hall.
const GYM_CHALLENGE_ENTRY_FLAG := "gym_challenge_entered"

# ── CARD ELDER CHALLENGE ──────────────────────────────────────────────────────
## The three Town Hall Card Elders. Beating all three grants the Medal of Elders.
const CARD_ELDERS := ["Card Elder Hamish", "Card Elder Rayne", "Card Elder Waverly"]
## The key item (bag art: Image_Assets/Assorted_Extras/Medal_of_Elders.png, text only
## until drawn). Proof at the Gym Challenge Reception that all three Elders are beaten.
const MEDAL_OF_ELDERS_ITEM := "Medal_of_Elders"
const MEDAL_OF_ELDERS_LABEL := "Medal of Elders"
## Set with the medal; Town_Hall.gd shows the "You received" notice and clears it.
const MEDAL_OF_ELDERS_UNSEEN := "medal_of_elders_unseen"

## In the order the Gym Challenge fights them.
const GYM_LEADERS := [
	"Gym Challenge Brock", "Gym Challenge Misty", "Gym Challenge Lt. Surge", "Gym Challenge Erika",
	"Gym Challenge Koga", "Gym Challenge Sabrina", "Gym Challenge Blaine", "Gym Challenge Giovanni",
]

func gym_leaders_beaten() -> int:
	var n := 0
	for leader in GYM_LEADERS:
		if has_beaten_opponent(leader):
			n += 1
	return n


func card_elders_beaten() -> int:
	var n := 0
	for elder in CARD_ELDERS:
		if has_beaten_opponent(elder):
			n += 1
	return n

## opponent name -> flag raised by their first defeat. Handled in mark_opponent_beaten().
const OPPONENT_FLAG_UNLOCKS := {
	"Gym Challenge Giovanni": GYM_CHALLENGE_COMPLETE_FLAG,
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
# which only move the first time each opponent falls. Every finished match counts here: each
# round of a best-of-3 separately, a rematch against an already-beaten opponent again, and a
# forfeit as a played loss. Losses are matches_played - matches_won, so they aren't stored.
# Called from Main_Match_Core_Gameplay_Script.game_end_logic(), the one place a result is set.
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
## Read straight off Player_Current_Data.json rather than cached: the name can be
## changed at any time from the trainer card, and the only caller (the [NAME]
## dialogue token) asks for it once per message box, never per frame.
func get_player_name() -> String:
	return String(_read_current_data().get("name", "")).strip_edges()


## Returns the current date as an integer (1, 2, 3, ...)
func get_date() -> int:
	return int(progress.get("date", 1))

## Sets the time to a specific value. Pass an empty string to auto-step.
## Auto-step: Morning -> Afternoon -> Evening -> Night -> Bedtime -> Morning (and increment date).
## Resets time_points to 0: a forced jump (the bed, a story beat) lands exactly on the slot's
## first hour. settle_time_points() is what carries spare points across a normal change.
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
	print("Time advanced to: ", new_time, " | Date: ", get_date())


# ── SETS UNLOCKED: the ONE check ─────────────────────────────────────────────────────────────
# A set is unlocked when its pack has been unlocked (progress["packs_unlocked"]: the Card Mart / gifts / the
# trainer card's "Sets unlocked") OR the player has ever held one of its cards (the owned-cards file's
# `set_unlocked`, which lets the deck builder browse it). Every screen asks THESE, not the two stores itself.
# The file flags are cached (one scan of the owned-cards folder) until something that can change them calls
# invalidate_set_unlocks() - Pack_Opening_Manager and give_cards do.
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
## the Card Mart sells it: Base Set from day 2, Jungle and Fossil from day 3. Mirrors the
## stock rule in Pack_Purchase_Script._load_player_data().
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
# IF -> THEN NPC REACTIONS + TRADES (2026-12-04)
# ============================================================
# progress["npc_reactions"]  {npc_name: [rule id, ...]}  an IF->THEN rule that has fired at least once.
#                            A "once" rule stays on for good after that; any rule uses it to pick its
#                            first-time line vs its every-time-after line.
# progress["npc_trades"]     {npc_name: [trade key, ...]}  "default" or a rule id - that trade is done.
# progress["npcs_gone"]      [npc_name, ...]  despawned by a rule; never spawned again on any map.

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

## Copies of one card in the collection ("base2-68" -> 2). Reads that set's file.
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

## A card trade: `give` ({card_id: count}) leaves the collection, `receive` arrives, then every
## saved deck that now asks for more copies of a given card than the player owns is cut down to
## what they own (the user's rule 2026-12-04: trades go through even for the last copy).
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
			print("GameState.trim_decks_to_owned: trimmed deck ", fname)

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
# ISSUE #136: "what could I possibly own" for each cosmetic collection. These used to live as
# private helpers in Info_Script (they drive the X / Y counters on the trainer card); the
# CHT.All_* cheats need exactly the same lists, so they moved here rather than being copied.
# Each universe is keyed EXACTLY the way that collection is stored in `progress`, so ownership
# is a straight lookup and no per-collection name-munging is needed at the call site.

const COIN_ASSET_FOLDER    := "res://Image_Assets/Coins"
const COIN_BACK_IMAGE      := "Back Basic.png"   # placeholder art for unowned coins, not a collectible
const COSTUME_ASSET_FOLDER := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const SLEEVE_SMALL_FOLDER  := "res://Image_Assets/Sleeves/small"  # what the sleeve grid lists

# Lists the real asset files in a res:// folder. The editor shows "Ditto.jpg" next to its
# "Ditto.jpg.import" sidecar, and an exported build can list "Ditto.jpg.remap" instead, so both
# suffixes are stripped and the result de-duplicated through a Dictionary.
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

# progress["coins"] holds filenames: "Pikachu Gold.png"
func get_coin_universe() -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(COIN_ASSET_FOLDER):
		if fname != COIN_BACK_IMAGE:
			out[fname] = true
	return out

## EXPORT 2026-11-24: full path to a costume / battle portrait, matched WITHOUT regard to case.
## Costume keys are stored lower-cased ("1ash.png") but the files are capitalised ("1Ash.png");
## NTFS hides that in the editor, the exported PCK does not. Accepts the name with or without
## ".png". Returns "" when no such file exists.
func costume_path(costume_name: String) -> String:
	var base := costume_name.strip_edges()
	if base.to_lower().ends_with(".png"):
		base = base.substr(0, base.length() - 4)
	return AssetLookup.resolve(COSTUME_ASSET_FOLDER, base, ".png")

## The costume / battle portrait texture (case-insensitive, see costume_path), or null.
func costume_texture(costume_name: String) -> Texture2D:
	var path := costume_path(costume_name)
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

# progress["costumes"] holds lowercased filenames: "1ash.png"
func get_costume_universe() -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(COSTUME_ASSET_FOLDER):
		out[String(fname).to_lower()] = true
	return out

# progress["sleeves"] holds bare basenames: "Ditto". `include_defaults` controls the four
# "1_Default*" card backs: the sleeve GRID shows them (so the CHT.All_Sleeves cheat grants them),
# but the trainer card's collected counter excludes them — freebies every save starts with are
# not "collected".
func get_sleeve_universe(include_defaults: bool = false) -> Dictionary:
	var out: Dictionary = {}
	for fname in list_asset_files(SLEEVE_SMALL_FOLDER):
		if not include_defaults and String(fname).begins_with(DEFAULT_SLEEVE_PREFIX):
			continue
		out[String(fname).get_basename()] = true
	return out


# ============================================================
# NATURE GUIDE  (the Field Guide record)
# ============================================================
# user://Nature_guide.json, seeded from res://Player_Data/. Its own file rather
# than a key in Player_Game_Progress.json because it is a per-species table that
# will grow to hundreds of rows as more ways of meeting a Pokémon are added, and
# it has nothing to do with campaign progress.
#
#   met          species basename -> how many times it has been met
#   fish_caught  every fish ever landed, new species or not
#
# "Met" is currently only ever set by fishing. Everything that meets a Pokémon in
# future calls record_pokemon_met() too; it returns true the FIRST time a species
# is seen, which is the caller's cue to play a NEW! flourish.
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
	write_text_atomic(NATURE_GUIDE_PATH, JSON.stringify(_nature_guide, "\t"))   # AUDIT 2026-11-24: safe save


## species basename -> met count, for every species the player has met.
func get_met_pokemon() -> Dictionary:
	_load_nature_guide()
	return _nature_guide["met"]


func get_met_species_total() -> int:
	return get_met_pokemon().size()


## Records one meeting and saves. Returns TRUE only when this is the first time
## the species has ever been met — the caller's cue to show the NEW! flourish.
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
	# ISSUE #441: from day 3 a fish adds a little toward the time slot. It takes effect when the
	# fish is let go (MapManager.finish_fishing); the clock is hidden until then anyway.
	if extras_advance_time():   # 2026-11-12: not on the registration morning either
		add_time_points(TIME_POINTS_FISH * amount)


# ============================================================
# ENERGY STYLE COLLECTION
# ============================================================
# Which printing of the six basic Energy a deck uses. ISSUE #156 moved this table here from
# Deck_Build_And_Card_View_Script so the CHT.All_Energy_Styles cheat and the deck builder's picker
# read the SAME list — the ISSUE #136 rule: a cheat that grants "all" of something must be driven
# by the same universe the screen displays, or the two drift.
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


## Every style that exists, whether or not the player has it. Named to match
## get_coin_universe() / get_costume_universe() / get_sleeve_universe().
func get_energy_style_universe() -> Array:
	return ENERGY_STYLES.keys()


## The styles the player has unlocked. "Base1" is the floor — a save with nothing recorded still has
## the Base Set printing, because the deck builder has to render SOME energy.
func get_energy_styles() -> Array:
	var styles : Array = progress.get("energy_styles", [])
	if styles.is_empty():
		return ["Base1"]
	return styles


# ISSUE #156: bulk grant used by the CHT.All_Energy_Styles cheat. One save at the end, the same
# reasoning as add_coins_to_collection(). Returns how many were newly added.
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
	var coin_filename = coin_name if coin_name.ends_with(".png") else coin_name + ".png"
	if coin_filename not in coins:
		coins.append(coin_filename)
		progress["coins"] = coins
		save_progress()

func has_coin(coin_name: String) -> bool:
	var coins = progress.get("coins", [])
	var coin_filename = coin_name if coin_name.ends_with(".png") else coin_name + ".png"
	return coin_filename in coins

func get_coins() -> Array:
	return progress.get("coins", [])

# ISSUE #136: bulk grant used by the CHT.All_Coins cheat. Saves ONCE at the end rather than once
# per coin — add_coin_to_collection() writes the whole progress file every call, which over 400+
# coins would be 400+ disk writes. Names are canonicalised the same way as the singular version,
# so it accepts either "Pikachu Gold" or "Pikachu Gold.png". Returns how many were newly added.
func add_coins_to_collection(coin_names: Array) -> int:
	var coins: Array = progress.get("coins", [])
	var added := 0
	for raw in coin_names:
		var coin_filename := String(raw)
		if not coin_filename.ends_with(".png"):
			coin_filename += ".png"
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
	var costume_filename = battle_sprite.to_lower() + ".png"
	return costume_filename in costumes

func add_costume_to_collection(battle_sprite: String) -> void:
	var costumes = progress.get("costumes", [])
	var costume_filename = battle_sprite.to_lower() + ".png"
	if costume_filename not in costumes:
		costumes.append(costume_filename)
		progress["costumes"] = costumes
		save_progress()

func get_costumes() -> Array:
	return progress.get("costumes", [])

# ISSUE #136: bulk grant used by the CHT.All_Costumes cheat. One save at the end, same reasoning
# as add_coins_to_collection(). Accepts either a bare sprite name or a stored "1ash.png" filename.
func add_costumes_to_collection(battle_sprites: Array) -> int:
	var costumes: Array = progress.get("costumes", [])
	var added := 0
	for raw in battle_sprites:
		var costume_filename := String(raw).to_lower()
		if not costume_filename.ends_with(".png"):
			costume_filename += ".png"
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
# from the Fish Shop are the first of them. Stored as bare names ("Proto_Rod") in
# progress["items"], the same shape sleeves use, so whatever reads them later only
# has to ask has_item().

func has_item(item_name: String) -> bool:
	return String(item_name) in progress.get("items", [])

func add_item_to_collection(item_name: String) -> void:
	var items: Array = progress.get("items", [])
	if String(item_name) not in items:
		items.append(String(item_name))
		progress["items"] = items
		save_progress()



# ============================================================
# FOLLOWING POKÉMON + FOODS (2026-11-24)
# ============================================================
# progress["follower"]   the ID of the Pokémon walking behind the player ("019_Rattata", or
#                        "019_Rattata#2" for a second one - PokemonHome.new_id), "" for none.
#                        One at a time; befriending another sends the old one home.
# progress["foods"]      {"Rat Cheese": 2, ...}: bait carried in the bag. A wild Pokémon that likes
#                        one may be befriended with it (FollowingPokemon / Pokemon_Foods.json).
# progress["befriended"] every species ever befriended, oldest first (for a later "friends" screen).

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

func get_befriended() -> Array:
	return (progress.get("befriended", []) as Array).duplicate()

func get_foods() -> Dictionary:
	var foods = progress.get("foods", {})
	return (foods as Dictionary).duplicate() if foods is Dictionary else {}

func food_count(food_name: String) -> int:
	return int(get_foods().get(food_name, 0))

func add_food(food_name: String, amount: int = 1) -> void:
	var foods := get_foods()
	foods[food_name] = maxi(0, int(foods.get(food_name, 0)) + amount)
	if int(foods[food_name]) == 0:
		foods.erase(food_name)
	progress["foods"] = foods
	save_progress()

## EVOLUTION ITEMS (2026-12-01): progress["evo_items"] = {"fire-stone": 2, ...}, ids from
## EvoItems (Evo_Items.json). Stackable and consumable like foods -- use_evo_item() is what the
## evolution rules will call once they exist. Hand one over WITH the reveal through
## MapManager.give_evo_item(); add_evo_item() alone is silent.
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

## Takes one out of the bag. False (and nothing changes) when there is none.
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
##   progress["pokemon_flags"] = {id: {"species": "forretress", "shiny": false,
##                                          "name": "Sir Spikes", "pets": 4, "meals": 2}}
## Written when it joins you (PokemonHome.make_follower) and wiped when it goes back to the wild.
##   "species"  its species key (the ID minus any "#2" - kept in the block so it stands alone)
##   "shiny"    shiny or not (no shinies in the game yet; PokemonHome.is_shiny reads it)
##   "name"     the nickname, "" = its species name (PokemonHome.name_of is the one reader)
##   "pets" / "meals"  running counts, for anything that wants to know how loved it is later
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


## Takes one `food_name` out of the bag. False (and nothing changes) when there is none.
func use_food(food_name: String) -> bool:
	if food_count(food_name) <= 0:
		return false
	add_food(food_name, -1)
	return true


# ISSUE #136: bulk grant used by the CHT.All_Sleeves cheat. One save at the end, same reasoning as
# add_coins_to_collection(). Sleeves are stored as bare basenames, so any extension is stripped.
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
# Accepts a comma-separated string of card IDs, e.g.:
#   "base1-1, base2-5, base5-20"
# Duplicates are fine — each occurrence increments owned count by 1.
# Batches writes per set file so "base1-1, base1-1, base1-5" only
# opens/writes the base1 file once.

func give_cards(card_ids_csv: String) -> void:
	invalidate_set_unlocks()
	var ids: Array = []
	for raw in card_ids_csv.split(","):
		var trimmed = raw.strip_edges()
		if trimmed != "":
			# AUDIT 2026-11-24: set prefixes are lower case ("gym1-1"), but rewards typed as "Gym1-1"
			# were saved as a separate, never-matched entry - the card never showed as owned. Only the
			# prefix is lowered: numbers can be upper case ("ex10-A", "ecard3-H29").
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
		write_text_atomic(json_path, JSON.stringify(data, "\t"))   # AUDIT 2026-11-24: safe save (the collection)

	print("GameState.give_cards: Gave ", ids.size(), " cards")


# ============================================================
# CARD REMOVING (Global)
# ============================================================
# The counterpart to give_cards(), written for the Card Buyer's bulk-sell screen.
# Takes a {card_id: count} dictionary rather than a CSV because every caller so far
# already has its counts tallied, and a 300-card sale as a comma-separated string
# would be absurd.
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

		if not write_text_atomic(json_path, JSON.stringify(data, "\t")):   # AUDIT 2026-11-24: safe save
			push_error("GameState.remove_cards: Cannot write: " + json_path)
			continue

	print("GameState.remove_cards: Removed ", removed_total, " cards across ",
		by_set.size(), " set file(s)")
	return removed_total

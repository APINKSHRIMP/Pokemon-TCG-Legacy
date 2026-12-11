extends Control

# ============================================================
# OPTIONS
# ============================================================
# Twelve rows, each a label on the left and its control group on the right.
#
# ── BUILT IN CODE, NOT IN THE SCENE ──────────────────────────
#
# It is a VBoxContainer now.
#
# ── THE THREE DICTIONARIES ───────────────────────────────────
# Every row, slider included, flows through the same pending/saved model:
#
#   section_buttons  section name -> { option value : Button }
#   section_sliders  section name -> { "slider": HSlider, "value_label": Label }
#   section_setters  section name -> the GameState call that persists it
#
# `pending` is what the player has clicked, `saved` is what is on disk.
#
# THE TWO THEME ROWS ARE THE EXCEPTION.
#
# ── THE ROWS THAT PREVIEW THEMSELVES ─────────────────────────
# These rows apply the moment you touch them, because their effect is visible on
# THIS screen and waiting for Save would mean choosing blind:
#
#   the volume sliders       you hear it
#   reduce motion            the chevrons stop
#   colour theme / mode      every colour on the page changes
#
# All five follow the same contract: applied live, written to disk only by Save,
# and put back by Cancel and Escape (_revert_live_changes).
#
# The three colour rows rebuild the whole screen when touched, because every
# colour was read at build time and the button faces are baked art.
#
# ── WHAT CHANGED IN THE UI OVERHAUL ──────────────────────────
# The three animation-speed rows (match / item reveal / pack opening) became
# ONE "Animation speed" row at slow / medium / fast.
#
# The per-ladder "skip" presets became "Reduce motion", which collapses all
# three at once AND stops the chevron scroll and the selection-ring spin.
#
# "Match intro & outro" stays its own row.
#
# Message box colour is not here and should not come back: each NPC and
# opponent carries its own `message_colour` and the box is themed per speaker.
# ============================================================

# ─── Layout ──────────────────────────────────────────────────────────────────
# All in px at 1920x1080; the block is centred in whatever height is left
# between the header and the footer.
const BLOCK_W      := 1700.0   # the rows' total width, centred horizontally
const LABEL_W      := 370.0    # the label column
const LABEL_GAP    := 40.0     # label column -> first control
# 10% tighter was 30.6 and left the last row clipped.
const ROW_GAP      := 16.0     # between rows
const OPTION_GAP   := 18.0     # between the buttons inside one row
const SLIDER_W     := 690.0
const VALUE_W      := 90.0     # the "80%" readout, wide enough for "100%"
const ROW_MIN_H    := 53.0     # so a slider row and a button row match

# The row labels keep small_label's mono caps — it reads as a form label rather
# than a heading — but at a larger size than the role's own 13.5, which left the
# screen looking sparse against eight widely spaced rows.
const ROW_LABEL_SIZE := 19

## Small enough to read as a note on the row above rather than as a row of its
## own.
const ROW_SUB_SIZE := 13
const ROW_SUB_GAP  := 2

# ─── State ───────────────────────────────────────────────────────────────────

var pending : Dictionary = {}
var saved   : Dictionary = {}

var section_buttons : Dictionary = {}
var section_rows : Dictionary = {}
var section_sliders : Dictionary = {}
var section_setters : Dictionary = {}

var save_btn   : Button
var cancel_btn : Button

# The Controls sub-screen, while it is open over this one.
var _controls_btn : Button
var _controls_screen : Control = null
const ControlsScreenScript := preload("res://Scripts/Menu_Scripts/Controls_Screen.gd")

# ─── HOSTED IN A MATCH (the ESC pause menu) ──────────────────
# Main_Match_Core_Gameplay_Script opens this screen as an overlay on top of the
# live board.
#
# in_match_mode          drops the two rows that decide how the match in progress
# is played - Confusion rules and Burn rules - so nothing on screen implies they
# can be changed mid-match.
var in_match_mode: bool = false
var close_overlay_callback: Callable = Callable()

@onready var audio_player := AudioStreamPlayer.new()

# Keep this in step with the `step` set on both HSliders below.
const VOLUME_STEP := 5

# The cry played when the Cries slider is released.
const CRY_PREVIEW_SPECIES := "025_Pikachu"

# ── THE TWO PSEUDO-SECTIONS ──────────────────────────────────
# The theme picker is two rows on screen but ONE stored value.
const THEME_LOOK := "theme_look"
const THEME_MODE := "theme_mode"


# ─── Lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	# This screen had none, so it ran on whatever the main menu was still playing behind it
	# -- and once that overlap was fixed (Main_Menu_Script.pause_music) it would have been
	# left silent instead.
	if not in_match_mode:
		add_child(audio_player)
		var audio_stream = load(SoundManagerScript.menu_bgm())
		audio_player.stream = audio_stream
		audio_player.bus = SoundManagerScript.MUSIC_BUS
		if audio_stream != null:
			audio_stream.loop = true
			if not SoundManagerScript.play_menu_family_bgm():
				audio_player.play()

	theme = UIKit.base_theme()

	_build_chrome()
	_build_rows()

	section_setters = {
		"confusion":    GameState.set_confusion_rule,
		"burn":         GameState.set_burn_rule,
		"walking":      GameState.set_walking_speed,
		"animation":    GameState.set_animation_speed,
		"text_speed":   GameState.set_text_speed,
		"reduce_motion": GameState.set_reduce_motion,
		"intro_outro":  GameState.set_intro_outro,
		# The two volume entries wrap their setter because this screen counts in whole percents
		# while GameState (and the audio bus behind it) works in 0.0 - 1.0.
		"music_volume": func(percent: int) -> void: GameState.set_music_volume(percent / 100.0),
		"sfx_volume":   func(percent: int) -> void: GameState.set_sfx_volume(percent / 100.0),
		"cries_volume": func(percent: int) -> void: GameState.set_cries_volume(percent / 100.0),
		"ui_theme":     GameState.set_ui_theme,
		"board_labels": GameState.set_board_labels,
		"action_feed":  GameState.set_action_feed,
		"msgbox_style": GameState.set_msgbox_style,
		# "overworld_clock": GameState.set_overworld_clock,   # HIDDEN, see _build_rows()
		"tutorial_next_match": GameState.set_tutorial_next_match,
		"window_mode":  GameState.set_window_mode,
		"window_size":  GameState.set_window_size,
		"fullscreen_size": GameState.set_fullscreen_size,
	}

	saved = _current_values()
	pending = saved.duplicate()

	for section in section_buttons:
		for option in section_buttons[section]:
			section_buttons[section][option].pressed.connect(_on_option_pressed.bind(section, option))
		_refresh_section(section)

	for section in section_sliders:
		var slider: HSlider = section_sliders[section]["slider"]
		slider.value = pending[section]
		slider.value_changed.connect(_on_slider_changed.bind(section))
		slider.drag_ended.connect(_on_slider_drag_ended.bind(section))
		_refresh_slider(section)

	_refresh_save_button()


# ─── Chrome ──────────────────────────────────────────────────────────────────

func _build_chrome() -> void:
	MenuBackdrop.add_field(self)   # blurred overworld behind the menu (plain field with no capture)

	var header := UIKit.add_header(self)
	var title := Label.new()
	UIKit.set_label(title, "title", "Options", "chrome_fg")
	header.centre.add_child(title)

	# Top right: the Controls sub-screen (Controls_Screen.gd), a list of every key
	# and pad button.
	var right_row := HBoxContainer.new()
	right_row.alignment = BoxContainer.ALIGNMENT_END
	right_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.right.add_child(right_row)
	_controls_btn = Button.new()
	_controls_btn.text = "Controls"
	UIKit.adopt_button(_controls_btn, right_row, "neutral")
	_controls_btn.pressed.connect(_open_controls)
	UIKit.set_shortcut(_controls_btn, UIInput.MENU_PAD_ALT, [KEY_C])   # C / pad Back opens Controls

	var footer := UIKit.add_footer(self)
	cancel_btn = UIKit.make_footer_button("Cancel", "negative")
	cancel_btn.pressed.connect(_on_cancel_pressed)
	footer.centre.add_child(cancel_btn)

	save_btn = UIKit.make_footer_button("Save", "primary")
	save_btn.pressed.connect(_on_save_pressed)
	footer.centre.add_child(save_btn)


# ─── Rows ────────────────────────────────────────────────────────────────────

## Every row on the screen, in order.
func _build_rows() -> void:
	var header_h: float = UITheme.m("header_h")
	var footer_h: float = UITheme.m("footer_slim_h")

	# ── WHY THIS SCROLLS NOW ─────────────────────────────────
	#
	# ROW_GAP and ROW_MIN_H kept the first thirteen rows on one screen.
	#
	# A ScrollContainer takes the overflow.
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_CENTER)
	scroll.anchor_left = 0.5
	scroll.anchor_right = 0.5
	scroll.anchor_top = 0.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left = -BLOCK_W * 0.5
	scroll.offset_right = BLOCK_W * 0.5
	scroll.offset_top = header_h
	scroll.offset_bottom = -footer_h
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", int(ROW_GAP))
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(body)

	# THE TWO MATCH-RULE ROWS ARE HIDDEN IN A MATCH.
	var rules_unlocked: bool = GameState.match_rule_options_unlocked()
	if not in_match_mode and rules_unlocked:
		_add_button_row(body, "confusion", "Confusion rules", [
			["base_set_confusion_rules",   "Base set"],
			["modern_era_confusion_rules", "EX era"],
		])
		_add_button_row(body, "burn", "Burn rules", [
			["base_set_burn_rules",   "Base set"],
			["modern_era_burn_rules", "EX era"],
		])
	_add_button_row(body, "walking", "Walking speed", [
		["slow",      "Slow"],
		["normal",    "Normal"],
		["fast",      "Fast"],
	])
	_add_button_row(body, "animation", "Animation speed", [
		["slow",   "Slow"],
		["medium", "Normal"],
		["fast",   "Fast"],
	])
	# How fast a message box types its letters out.
	_add_button_row(body, "text_speed", "Text speed", [
		["slow",   "Slow"],
		["medium", "Normal"],
		["fast",   "Fast"],
	], "(how fast messages type out)")
	# The stored value stays "where_possible" — it is the key GameState persists and
	# the one UITheme.motion_reduced() compares against.
	_add_button_row(body, "reduce_motion", "Reduce motion", [
		["off",            "Off"],
		["where_possible", "On"],
	], "(skips all animations)")
	_add_button_row(body, "intro_outro", "Match intro & outro", [
		["play", "Play"],
		["skip", "Skip"],
	])
	# The window.
	_add_button_row(body, "window_mode", "Display mode", [
		["fullscreen", "Fullscreen"],
		["borderless", "Borderless"],
		["windowed",   "Windowed"],
	])
	var fitting: Array = GameState.window_size_options_fitting()
	if not GameState.window_size_setting in fitting:
		fitting.append(GameState.window_size_setting)
	var sizes: Array = []
	for opt in GameState.WINDOW_SIZE_OPTIONS:
		if opt in fitting:
			sizes.append([opt, String(opt).replace("x", " x ")])
	_add_button_row(body, "window_size", "Window size", sizes, "(windowed mode only)", true)
	# Fullscreen / Borderless only: the shape of the picture on the monitor.
	var areas: Array = [[GameState.FULLSCREEN_SIZE_NATIVE, "Monitor"]]
	for opt in GameState.WINDOW_SIZE_OPTIONS:
		areas.append([opt, String(opt).replace("x", " x ")])
	_add_button_row(body, "fullscreen_size", "Screen area", areas, "(black bars if smaller)", true)
	_add_slider_row(body, "music_volume", "Music")
	_add_slider_row(body, "sfx_volume", "Sound effects")
	_add_slider_row(body, "cries_volume", "Cries")
	_add_theme_row(body)
	# Only the dialogue box's own fill - the rest of the game keeps its dark field.
	_add_button_row(body, "msgbox_style", "Message box", [
		["dark",  "Dark"],
		["light", "Light"],
	], "(the dialogue box only)")
	# The little captions that name the board in a match.
	_add_button_row(body, "board_labels", "Board labels", [
		["off", "Off"],
		["on",  "On"],
	], "(names the hands, benches, prizes...)")
	_add_button_row(body, "action_feed", "Recent actions", [
		["off", "Off"],
		["on",  "On"],
	], "(the last few moves, beside the board)")
	# Overworld clock row is hidden (GameState.OVERWORLD_CLOCK_OPTION_HIDDEN).
	# One match only: it switches itself back off when that match ends.
	_add_button_row(body, "tutorial_next_match", "Tutorial messages for next match", [
		["off", "Off"],
		["on",  "On"],
	], "(hint messages, one match)")


## The colour picker, as TWO rows: the look, then Dark/Light.
##
## ── WHY IT IS SPLIT ──────────────────────────────────────────
## One row of sixteen buttons reading "Sunset Dark", "Sunset Light" and so on is
## a wall of long labels that wrapped to four lines.
##
## Both rows write the same underlying value, `pending["ui_theme"]` — the full
## id, which is what GameState persists.
##
## Built from UITheme.theme_looks() / theme_modes(), so a look added to THEMES
## appears here with no edit to this file.
func _add_theme_row(parent: VBoxContainer) -> void:
	if UITheme.THEME_PICKER_HIDDEN:
		return
	_add_picker_row(parent, THEME_LOOK, "Colour theme", UITheme.theme_looks(),
		"(changes every screen)")
	# The THEME_MODE plumbing below stays harmless (no row builds it) in case a second mode ever returns.
	if UITheme.theme_modes().size() > 1:
		_add_picker_row(parent, THEME_MODE, "Mode", UITheme.theme_modes())


## One half of the theme picker.
func _add_picker_row(parent: VBoxContainer, section: String, label_text: String,
		values: Array, sub_text: String = "") -> void:
	var row := _new_row(parent, label_text, sub_text)

	# A flow container, not an HBox: the look row holds eight buttons and will
	# hold more as themes are added, so it has to wrap rather than overflow.
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", int(OPTION_GAP))
	flow.add_theme_constant_override("v_separation", int(OPTION_GAP * 0.5))
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(flow)

	var buttons: Dictionary = {}
	for value in values:
		var key := String(value)
		var btn := Button.new()
		btn.text = UITheme.theme_part_name(key)
		UIKit.style_button(btn, "secondary")   # _refresh_section repaints the chosen one
		flow.add_child(btn)
		buttons[key] = btn
	section_buttons[section] = buttons


## One label + a row of mutually exclusive option buttons.
func _add_button_row(parent: VBoxContainer, section: String, label_text: String,
		options: Array, sub_text: String = "", wrap: bool = false) -> void:
	var row := _new_row(parent, label_text, sub_text)
	var holder: Container = row
	if wrap:
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", int(OPTION_GAP))
		flow.add_theme_constant_override("v_separation", int(OPTION_GAP * 0.5))
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(flow)
		holder = flow

	var buttons: Dictionary = {}
	for entry in options:
		var value: String = entry[0]
		var btn := Button.new()
		btn.text = entry[1]
		UIKit.style_button(btn, "secondary")   # _refresh_section repaints the chosen one
		holder.add_child(btn)
		buttons[value] = btn
	section_buttons[section] = buttons
	section_rows[section] = row


## One label + a slider and its percentage readout.
func _add_slider_row(parent: VBoxContainer, section: String, label_text: String) -> void:
	var row := _new_row(parent, label_text)

	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(SLIDER_W, 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.min_value = 0
	slider.max_value = 100
	slider.step = VOLUME_STEP
	row.add_child(slider)

	var value_label := Label.new()
	# Mono, so the readout does not jitter as the digits change width while dragging.
	UIKit.style_label(value_label, "hp", "field_mute")
	value_label.custom_minimum_size = Vector2(VALUE_W, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)

	section_sliders[section] = { "slider": slider, "value_label": value_label }


## The label column plus an HBox for whatever controls the row holds.
##
## The label column becomes a VBox in that case.
func _new_row(parent: VBoxContainer, label_text: String, sub_text: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(OPTION_GAP))
	row.custom_minimum_size.y = ROW_MIN_H
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	parent.add_child(row)

	var label := Label.new()
	UIKit.set_label(label, "small_label", label_text, "field_mute", ROW_LABEL_SIZE)
	label.custom_minimum_size = Vector2(LABEL_W, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if sub_text == "":
		row.add_child(label)
	else:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", ROW_SUB_GAP)
		col.custom_minimum_size = Vector2(LABEL_W, 0)
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)

		label.custom_minimum_size = Vector2(LABEL_W, 0)
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		col.add_child(label)

		var sub := Label.new()
		UIKit.set_label(sub, "small_label", sub_text, "field_mute", ROW_SUB_SIZE)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Centred under the WORDS, so the note is measured against the label's own
		# rendered width rather than the width of the column it sits in.
		var name_font: Font = label.get_theme_font("font")
		var name_w: float = LABEL_W
		if name_font != null:
			name_w = name_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT,
				-1, ROW_LABEL_SIZE).x
		sub.custom_minimum_size = Vector2(name_w, 0)
		sub.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(sub)

	# A spacer rather than padding on the label, so the label can be left-aligned
	# and the controls still start on the same x in every row.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(LABEL_GAP, 0)
	row.add_child(gap)

	return row


# ─── Values ──────────────────────────────────────────────────────────────────

## The persisted value of every section, read straight off GameState.
func _current_values() -> Dictionary:
	return {
		"confusion":     GameState.confusion_rule_setting,
		"burn":          GameState.burn_rule_setting,
		"walking":       GameState.walking_speed_setting,
		"animation":     GameState.animation_speed_setting,
		"text_speed":    GameState.text_speed_setting,
		"reduce_motion": GameState.reduce_motion_setting,
		"intro_outro":   GameState.intro_outro_setting,
		"music_volume":  _to_percent(GameState.music_volume_setting),
		"sfx_volume":    _to_percent(GameState.sfx_volume_setting),
		"cries_volume":  _to_percent(GameState.cries_volume_setting),
		"ui_theme":      GameState.ui_theme_setting,
		"board_labels":  GameState.board_labels_setting,
		"action_feed":   GameState.action_feed_setting,
		"msgbox_style":  GameState.msgbox_style_setting,
		# "overworld_clock": GameState.overworld_clock_setting,   # HIDDEN, see _build_rows()
		"window_mode":   GameState.window_mode_setting,
		"window_size":   GameState.window_size_setting,
		"fullscreen_size": GameState.fullscreen_size_setting,
		"tutorial_next_match": "on" if GameState.tutorial_option_locked() else GameState.tutorial_next_match_setting,
	}


func _to_percent(linear: float) -> int:
	return int(round(linear * 100.0 / VOLUME_STEP)) * VOLUME_STEP


func _input(event: InputEvent) -> void:
	# The Controls sub-screen is a child, so its own _input has already seen the event
	# and closed itself on a cancel; this only guards against reacting a second time.
	if _controls_screen != null and is_instance_valid(_controls_screen):
		return
	if UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()
		_leave()


# ─── Controls sub-screen ─────────────────────────────────────────────────────

## Opens Controls over this screen.
func _open_controls() -> void:
	if _controls_screen != null and is_instance_valid(_controls_screen):
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	for child in get_children():
		if child is CanvasItem and child != audio_player:
			(child as CanvasItem).visible = false
	_controls_screen = ControlsScreenScript.new()
	_controls_screen.closed.connect(_on_controls_closed)
	add_child(_controls_screen)


func _on_controls_closed() -> void:
	_controls_screen = null
	for child in get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = true
	if InputDevice.using_nav() and _controls_btn != null and is_instance_valid(_controls_btn):
		_controls_btn.grab_focus.call_deferred()


# ─── Option selection ────────────────────────────────────────────────────────

func _on_option_pressed(section: String, option: String) -> void:
	# The two theme rows are halves of one value, so they take their own path.
	if section == THEME_LOOK or section == THEME_MODE:
		_on_theme_part_pressed(section, option)
		return

	if option == pending[section]:
		return
	pending[section] = option
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	_refresh_section(section)
	_refresh_save_button()

	# ── THE ROWS THAT PREVIEW THEMSELVES ─────────────────────
	# Three rows change how THIS screen looks, so waiting for Save would mean
	# choosing blind.
	match section:
		"reduce_motion":
			GameState.set_reduce_motion(option, false)
			_refresh_chevrons()


## Highlights whichever button in a section matches the pending selection.
func _on_theme_part_pressed(section: String, option: String) -> void:
	var current: String = pending["ui_theme"]
	var look := UITheme.theme_look_of(current)
	var mode := UITheme.theme_mode_of(current)
	if section == THEME_LOOK:
		look = option
	else:
		mode = option

	var composed := UITheme.compose_theme(look, mode)
	if composed == current:
		return
	pending["ui_theme"] = composed
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	# Live preview, same contract as the sliders: applied now, written on Save,
	# undone by Cancel.
	GameState.set_ui_theme(composed, false)
	_rebuild()
	# Put the cursor back on the button that was just pressed.
	if InputDevice.using_nav() and section_buttons.has(section) and section_buttons[section].has(option):
		(section_buttons[section][option] as Control).grab_focus.call_deferred()


func _refresh_section(section: String) -> void:
	# The two theme rows highlight against the halves of the composed id rather
	# than against a pending entry of their own.
	var chosen: String = ""
	match section:
		THEME_LOOK: chosen = UITheme.theme_look_of(pending["ui_theme"])
		THEME_MODE: chosen = UITheme.theme_mode_of(pending["ui_theme"])
		_:          chosen = String(pending[section])

	for option in section_buttons[section]:
		var btn: Button = section_buttons[section][option]
		UIKit.style_button(btn, "selected" if chosen == option else "secondary")
		# The chosen colour theme also wears the spinning selection ring, which is
		# painted in the theme's own chrome gradient - with the header/footer gone it is
		# the one place on the screen that gradient is still shown.
		if section == THEME_LOOK:
			_set_theme_ring(btn, chosen == option)
		if section == "tutorial_next_match" and GameState.tutorial_option_locked():
			btn.disabled = true
			btn.modulate = Color(1, 1, 1, 0.45)

	if section == "window_mode" and section_rows.has("window_size"):
		var row: Control = section_rows["window_size"]
		var windowed: bool = String(pending["window_mode"]) == "windowed"
		if row.visible != windowed:
			pass
		row.visible = windowed
		# The Screen area row is the other half: shown for Fullscreen / Borderless only.
		if section_rows.has("fullscreen_size"):
			(section_rows["fullscreen_size"] as Control).visible = not windowed


## Adds or removes the selection ring on one colour-theme button.
##
## The ring is a CHILD of the button, unlike add_selection_ring's usual flat-layer
## sibling: these buttons never pulse (the reason rings are kept off their targets),
## and they live in a ScrollContainer, so a ring on a separate layer would stay put
## while the list scrolled.
func _set_theme_ring(btn: Button, on: bool) -> void:
	var old := btn.get_node_or_null("SelectionRing")
	if old != null:
		btn.remove_child(old)
		old.queue_free()
	if not on:
		return
	var ring := UIKit.add_selection_ring(btn, btn)
	ring.name = "SelectionRing"
	var inset: float = UITheme.SEL_RING_PX + 2.0
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.offset_left = -inset
	ring.offset_top = -inset
	ring.offset_right = inset
	ring.offset_bottom = inset


## Pushes the current reduce-motion state into every scrolling/spinning node on
## screen.
func _refresh_chevrons() -> void:
	UITheme.theme_changed.emit()


# ─── Volume sliders ──────────────────────────────────────────────────────────

# Dragging applies straight away so the change is audible — but only to the live audio bus, never to
# the save file.
func _on_slider_changed(value: float, section: String) -> void:
	var percent := int(round(value))
	if percent == pending[section]:
		return
	pending[section] = percent
	_apply_live_volume(section, percent)
	_refresh_slider(section)
	_refresh_save_button()


# A confirmation blip once the grabber is released, so the SFX row can be judged at its new level.
func _on_slider_drag_ended(value_changed: bool, section: String) -> void:
	if value_changed and section == "sfx_volume":
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_select_button)
	# A sample cry, so the Cries row can be judged at its new level too.
	if value_changed and section == "cries_volume":
		SoundManagerScript.play_cry(CRY_PREVIEW_SPECIES)


func _apply_live_volume(section: String, percent: int) -> void:
	match section:
		"music_volume": GameState.set_music_volume(percent / 100.0, false)
		"sfx_volume":   GameState.set_sfx_volume(percent / 100.0, false)
		"cries_volume": GameState.set_cries_volume(percent / 100.0, false)


func _refresh_slider(section: String) -> void:
	var percent: int = pending[section]
	section_sliders[section]["slider"].value = percent
	section_sliders[section]["value_label"].text = "%d%%" % percent


# Puts the audio buses AND reduce motion back to the last saved state.
func _revert_live_changes() -> void:
	for section in section_sliders:
		_apply_live_volume(section, saved[section])
	if GameState.reduce_motion_setting != saved["reduce_motion"]:
		GameState.set_reduce_motion(saved["reduce_motion"], false)
		_refresh_chevrons()
	# The two live-previewing rows.
	if GameState.ui_theme_setting != saved["ui_theme"]:
		GameState.set_ui_theme(saved["ui_theme"], false)


# The save button only lights up while there is an unsaved change in any section.
func _refresh_save_button() -> void:
	var has_change := false
	for section in pending:
		if pending[section] != saved[section]:
			has_change = true
			break
	save_btn.disabled = not has_change
	UIKit.style_button(save_btn, "good" if has_change else "primary")


# ─── Save / Cancel ───────────────────────────────────────────────────────────

func _on_save_pressed() -> void:
	var saved_anything := false

	for section in section_setters:
		if pending[section] != saved[section]:
			section_setters[section].call(pending[section])
			saved_anything = true

	if not saved_anything:
		return
	saved = pending.duplicate()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	_refresh_save_button()

## Tears the screen down and builds it again under the current theme.
##
## Everything on this screen is built in code, which is what makes this safe —
## there is no scene layout to preserve.
func _rebuild() -> void:
	for child in get_children():
		if child == audio_player:
			continue
		remove_child(child)
		child.queue_free()

	theme = UIKit.base_theme()
	section_buttons.clear()
	section_sliders.clear()

	_build_chrome()
	_build_rows()

	# Re-bind exactly as _ready does.
	for section in section_buttons:
		for option in section_buttons[section]:
			section_buttons[section][option].pressed.connect(_on_option_pressed.bind(section, option))
		_refresh_section(section)

	for section in section_sliders:
		var slider: HSlider = section_sliders[section]["slider"]
		slider.value = pending[section]
		slider.value_changed.connect(_on_slider_changed.bind(section))
		slider.drag_ended.connect(_on_slider_drag_ended.bind(section))
		_refresh_slider(section)

	_refresh_save_button()


func _on_cancel_pressed() -> void:
	_leave()


func _leave() -> void:
	_revert_live_changes()
	# Opened over a live match: the host owns this overlay and puts its own pause
	# menu back.
	if close_overlay_callback.is_valid():
		close_overlay_callback.call()
		return
	if GameState.close_sub_menu(): return
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")

class_name CardSearchOverlay
extends Control

# Full-screen card search / filter screen for the deck builder.
#
# Built entirely in code (like the energy style picker) and parented under the deck build Control,
# so it renders above the right-hand banner but inside the same scene.
#
# Usage:
#   var overlay := CardSearchOverlay.new()
#   add_child(overlay)
#   overlay.setup(unlocked_set_ids, set_list)
#   overlay.search_confirmed.connect(_on_search_confirmed)
#   overlay.search_cancelled.connect(_on_search_cancelled)
#
# Filter semantics (decided with the player):
#   - OR *within* a category, AND *between* categories.
#   - The name box is always an AND, matched as a case-insensitive substring.
#   - Pokemon-only rows (type / stage / Pokemon sub type) and the Trainer-only row (trainer sub
#     type) auto-select their implied Card Type and lock out the opposite supertype. It also works
#     the other way now: picking a Card Type greys out the rows that supertype can never have.
#     See _apply_lock.

signal search_confirmed(criteria: Dictionary)
signal search_cancelled()
## RESET was pressed.
signal search_reset()


# Read this before tuning anything below it.
#
# #141 hides the deck screen's ~300px right-hand card banner while this screen is up, so the rows
# own the FULL 1920 rather than stopping short of it (#142).
#
# Two icon rows are sized by HEIGHT now, not by a square cell: icon_power/icon_body are ~4.15:1
# strips, so drawing them KEEP_ASPECT_CENTERED in a 124x124 box rendered them 124x30 with ~47px of
# dead air above AND below — "almost an entire row of space". _make_icon_h() fixes the rendered
# HEIGHT and derives the width from the art's aspect, so the row box is exactly as tall as what is
# drawn in it.
#
# #146 then shrank almost everything to buy back the vertical space #147's five set rows need:
#   name / illustrator boxes   -25% (height and font)
#   card type / stage / trainer sub / sort buttons  -25% (height and font; the width was later
#                              unified at BTN_W = 250 for all four rows, see #146's retest)
#   pokemon type icons         -10%
#   set icons                  -10%
#   pokemon sub type icons     -10%
#   rarity icons               -40%
# ...against #145, which DOUBLED the Has Power / Has Body icons. With every set unlocked the rows
# finish at y = 984 against a FOOTER_TOP of 996, so there is about 12px of slack and no more.
#
# Populating that row now needs vertical space found elsewhere.

# Header / footer bands and the vertical strip the filter rows flow down
const HEADER_H      := 96.0
const CONTENT_TOP   := 108.0
const FOOTER_TOP_BASE := 996.0
var FOOTER_TOP        := FOOTER_TOP_BASE   # live, see _compute_layout()

const RIGHT_MARGIN := 40.0

# Backdrop dim behind the header / footer bands. 1.0 = solid black; the deck background shows
# faintly through at 0.88.
const BACKDROP_ALPHA := 0.88

# The filter rows can sit on a light panel spanning HEADER_H..FOOTER_TOP, which is what the original
# mock-up had: black row labels and greyed-out "icon_" art both read properly against it.
#
# SHOW_FILTER_PANEL turns that panel on and off, and it is OFF at the moment. Note the row labels
# stay BLACK either way (LABEL_COLOR) — that was a deliberate call after seeing both on screen, so
# don't "fix" it to a light colour when the panel is hidden.
const SHOW_FILTER_PANEL := false
const PANEL_COLOR := Color(0.93, 0.93, 0.94, 1.0)

# Left-hand label column, and the x the controls start at.
const LABEL_X     := 20.0
const LABEL_W     := 300.0
const LABEL_FONT  := 24
# The light filter panel these were authored against (SHOW_FILTER_PANEL) has been
# off since the overhaul, so a near-black label was sitting on the dark field.
const LABEL_COLOR := Color(0.957, 0.929, 0.980, 1.0)
const CTRL_X      := 330.0

var CTRL_W := 1920.0 - RIGHT_MARGIN - CTRL_X   # live: runs to the right edge

# Vertical gap left between one filter row and the next.
## Cut from 16 when the icon rows became wrapping chips: the SET block alone grew
## from 5 fixed lines to 7, and at 16 the SORT BY row ran under the footer.
const ROW_GAP_BASE := 9.0
## Live: a taller screen shares its extra height out between the rows.
var ROW_GAP := ROW_GAP_BASE


# -- Filter chips (UI overhaul) ----------------------------------------------
# Chips are sized to their own text and the rows WRAP, so a long row grows
# downward instead of squeezing its pitch.
const CHIP_H      := 38.0
const CHIP_FONT   := 15
const CHIP_PAD_X  := 13.0
const CHIP_MIN_W  := 58.0
const CHIP_GAP_X  := 10.0
const CHIP_GAP_Y  := 10.0

# Every chip and text button on this screen is a themed Button, and the shared
# button face carries btn_pad_v (13px) top AND bottom as CONTENT MARGINS.
const CHIP_PAD_Y  := 4.0
const BTN_PAD_Y   := 5.0

# Pokemon type icon row (single line, 9 icons).
const TYPE_ICON  := 49.0

# Set icon rows.
const SET_ICON      := 49.0


# Height matches the NAME box so the screen's two text fields read as a pair.
const ILLUS_H    := 54.0
var ILLUS_W      := CTRL_W
const ILLUS_FONT := 22

# Name free-text row.
const NAME_H    := 54.0
var NAME_W      := CTRL_W
const NAME_FONT := 22

# Rarity symbol icons.
const RARITY_ICON  := 32.0

# One button that opens the full-screen effect picker (Card_Effect_Picker.gd), followed by a one-line
# summary of what is picked: an icon chip per effect until the line is full, then "+N MORE".
const EFFECT_BTN_W     := 236.0   # same as BTN_W, so it lines up with the button rows above
const EFFECT_GLYPH     := 24      # icon size on a summary chip
const EFFECT_SUMMARY_GAP := 24.0  # gap between the button and the first summary chip

# Kenney text buttons.
const BTN_H     := 40.0
const BTN_W     := 236.0
const BTN_GAP   := 60.0
const BTN_FONT  := 15

# Header controls
const TITLE_FONT  := 46
var RESET_X       := 1560.0   # live: 360 from the right edge
const RESET_Y     := 21.0
const RESET_W     := 300.0
const RESET_H     := 54.0

# Footer controls
var FOOT_BTN_Y   := 1004.0   # live: 76 above the bottom
const FOOT_BTN_W := 320.0
const FOOT_BTN_H := 56.0
var SEARCH_X     := 600.0    # live: shifted by half the extra width
var CANCEL_X     := 1100.0

# The deck scene's `filter_border` — the patterned strip this screen now shows across the top — is
# an OPAQUE TextureRect at z_index 200, and z accumulates down the tree, so the header's RESET
# button and the "CARD SEARCH" title (overlay z 10 + their old z 55 = 60) were being painted over
# by it. 250 puts them at an effective 260, safely in front.
const CONTENT_Z := 250

# Selected-icon pulse (matches the card / energy icon animation used elsewhere)
const PULSE_SCALE   := 1.12

# How far a blocked-out icon is dimmed
const BLOCKED_ICON_ALPHA := 0.30


# ══════════════════════════════════════════════════════════════════════════════
# Filter option tables
# ══════════════════════════════════════════════════════════════════════════════


# Pokemon types, in the order they appear on screen.
const POKEMON_TYPES : Array = [
	{"key": "Grass",     "icon": "grass"},
	{"key": "Fire",      "icon": "fire"},
	{"key": "Water",     "icon": "water"},
	{"key": "Lightning", "icon": "lightning"},
	{"key": "Psychic",   "icon": "psychic"},
	{"key": "Fighting",  "icon": "fighting"},
	{"key": "Colorless", "icon": "colorless"},
	{"key": "Darkness",  "icon": "darkness"},
	{"key": "Metal",     "icon": "metal"},
]

# Card supertypes.
const CARD_TYPES : Array = [
	{"key": "Pokémon", "label": "POKEMON"},
	{"key": "Trainer", "label": "TRAINER"},
	{"key": "Energy",  "label": "ENERGY"},
]

# Pokemon stages.
const STAGES : Array = [
	{"key": "Baby",    "label": "BABY",    "gate": "neo1"},
	{"key": "Basic",   "label": "BASIC",   "gate": ""},
	{"key": "Stage 1", "label": "STAGE 1", "gate": ""},
	{"key": "Stage 2", "label": "STAGE 2", "gate": ""},
]

# Trainer sub types.
const TRAINER_SUBS : Array = [
	{"key": "Pokémon Tool",      "label": "TOOL",              "gate": "neo1"},
	{"key": "Supporter",         "label": "SUPPORTER",         "gate": "ecard1"},
	{"key": "Stadium",           "label": "STADIUM",           "gate": "gym1"},
	{"key": "Technical Machine", "label": "TECHNICAL MACHINE", "gate": "ecard1"},
]

# Pokemon sub types. These are NOT plain subtype lookups — see Deck_Build_And_Card_View_Script's
# _card_matches_search for how each one is actually tested.
#   ex       -> "ex" in subtypes
#   shining  -> name starts with "Shining ", or "Star" in subtypes (the gold star cards)
#   delta    -> name ends with the delta symbol, matching card_object.is_delta()
#   dualtype -> more than one entry in the card's "types" array (e.g. Psychic/Metal Metagross).
#               First appears in ex4 (Team Aqua's Cacturne, Grass/Darkness).
const POKEMON_SUBS : Array = [
	{"key": "ex",       "icon": "ex",       "tip": "Pokemon ex",      "gate": "ex1"},
	{"key": "shining",  "icon": "shining",  "tip": "Shining / Star",  "gate": "neo1"},
	{"key": "delta",    "icon": "delta",    "tip": "Delta Species",   "gate": "ex11"},
	{"key": "dualtype", "icon": "dualtype", "tip": "Dual Type",       "gate": "ex4"},
]

# Base Set through Neo printed every ability as "Pokémon Power"; e-Card split it into the
# activated Poké-Power and the passive Poké-Body, so the old name belongs with Power, not Body.
# 463 cards. body  -> a "Poké-Body". 385 cards.
#
# NOT part of the Pokemon/Trainer supertype lock, unlike the rows above it.
const POWER_FILTERS : Array = [
	{"key": "power", "icon": "power", "tip": "Poke-Power", "gate": ""},
	{"key": "body",  "icon": "body",  "tip": "Poke-Body",  "gate": ""},
]

# Card rarity, in the order the player asked for: common -> uncommon -> rare -> holo rare.
const RARITIES : Array = [
	{"key": "common",   "icon": "common",   "tip": "Common"},
	{"key": "uncommon", "icon": "uncommon", "tip": "Uncommon"},
	{"key": "rare",     "icon": "rare",     "tip": "Rare"},
	{"key": "holorare", "icon": "holorare", "tip": "Holo Rare"},
]

# The categories are NOT listed here: they come from the generated
# Card_Set_Data/Effect_Tags/Card_Effect_Tags.json (built by
# Scripts/Utilities/card_effect_tags_build.py), read through Card_Effect_Tags.gd.
#
# Effects are a whole-card property like RARITY, so they take no part in the supertype lock.
const EffectTags = preload("res://Scripts/Global_Scripts/Card_Effect_Tags.gd")
const EffectPicker = preload("res://Scripts/Menu_Scripts/Card_Effect_Picker.gd")

# Only sets the player has UNLOCKED are drawn, and a line whose sets are all still locked is
# skipped entirely — so a new save shows one short line and the rows below it close the gap,
# exactly like a fully gated-off filter row.
#
# Order WITHIN a line comes from _set_list (release order), not from this table, so listing a set
# in the wrong place here changes its line but never its position among its neighbours.
const SET_ROW_GROUPS : Array = [
	["base1", "base2", "base3", "base5", "basep", "gym1", "gym2"],
	["neo1", "neo2", "neo3", "neo4", "si1"],
	["ecard1", "ecard2", "ecard3"],
	["ex1", "ex2", "ex3", "ex4", "ex5", "ex6", "ex7", "ex8", "ex9", "ex10",
	 "ex11", "ex12", "ex13", "ex14", "ex15", "ex16", "np"],
	["pop1", "pop2", "pop3", "pop4", "pop5"],
]

## The ordering itself lives in the deck builder's _sort_cards — this table only names the
## modes.
const SORT_MODES : Array = [
	{"key": "set",   "label": "SET"},
	{"key": "name",  "label": "NAME"},
	{"key": "type",  "label": "TYPE"},
	{"key": "owned", "label": "# OWNED"},
]


# ══════════════════════════════════════════════════════════════════════════════
# State
# ══════════════════════════════════════════════════════════════════════════════

var _set_list : Array = []      # [{set_id, set_name}, ...] in release order
var _unlocked : Array = []      # set_ids the player has unlocked

# Current selections.
var _sel_types        : Dictionary = {}
var _sel_sets         : Dictionary = {}
var _sel_card_types   : Dictionary = {}
var _sel_stages       : Dictionary = {}
var _sel_trainer_subs : Dictionary = {}
var _sel_pokemon_subs : Dictionary = {}
var _sel_rarities     : Dictionary = {}
var _sel_powers       : Dictionary = {}
var _sel_effects      : Dictionary = {}
## MATCH any/all and the FOUND ON source mask, edited in place by the effect picker.
var _effect_state     : Dictionary = {"mode": "any", "scope": EffectTags.SRC_ALL}
var _sort_mode        : String     = "set"
var _sort_chain       : Array      = ["set"]   # sort picks, newest first (see SORT_MODES)

# Card types the player picked by hand.
var _manual_card_types : Dictionary = {}

# Node lookups, keyed by the same keys as the selection dictionaries
var _type_icons    : Dictionary = {}
var _set_icons     : Dictionary = {}
var _sub_icons     : Dictionary = {}
var _rarity_icons  : Dictionary = {}
var _power_icons   : Dictionary = {}
var _card_type_btn : Dictionary = {}
var _stage_btn     : Dictionary = {}
var _trainer_btn   : Dictionary = {}
var _sort_btn      : Dictionary = {}

var _name_edit    : LineEdit = null
var _illus_edit   : LineEdit = null
var _effect_btn     : Button  = null   # EFFECTS row: opens the picker
var _effect_summary : Control = null   # EFFECTS row: the picked-effects chips
var _effect_row_y   : float   = 0.0
var _effect_picker  : Control = null   # the open Card_Effect_Picker, or null
var _backdrop_rect  : ColorRect = null # the dim over the deck's animated background (kept while the picker is open)
var _hidden_for_picker : Array = []    # overlay children hidden while the picker is up
var _confirm_btn  : Button   = null

var _theme_white : Theme = null
var _theme_green : Theme = null
var _theme_blue  : Theme = null
var _theme_red   : Theme = null


# ══════════════════════════════════════════════════════════════════════════════
# Build
# ══════════════════════════════════════════════════════════════════════════════

## Builds the whole screen.
func setup(unlocked_set_ids: Array, set_list: Array) -> void:
	_unlocked = unlocked_set_ids
	_set_list = set_list

	_theme_white = UIKit.button_theme("secondary")
	# Nothing on this screen paints a selected state any other colour; green is
	# save/confirm only.
	_theme_green = UIKit.button_theme("selected")
	_theme_blue  = UIKit.button_theme("selected")
	# Reset and Cancel back out; they do not destroy anything.
	_theme_red   = UIKit.button_theme("negative")

	# A plain Control (not a CanvasLayer) so it sits in the normal z order: above the deck screen's
	# right-hand border (z 50) but still inside this scene, exactly like the energy style picker.
	z_index = 10
	set_anchors_preset(Control.PRESET_FULL_RECT)

	_compute_layout()
	_build_backdrop()
	_build_header()
	_build_rows()
	_build_footer()

	_refresh_confirm_button()


## Screen-dependent geometry, from the live canvas (UIKit.screen_size()).
func _compute_layout() -> void:
	var extra := UIKit.screen_extra()
	CTRL_W = UIKit.screen_w() - RIGHT_MARGIN - CTRL_X
	ILLUS_W = CTRL_W
	NAME_W = CTRL_W
	RESET_X = UIKit.screen_w() - 360.0
	FOOTER_TOP = FOOTER_TOP_BASE + extra.y
	FOOT_BTN_Y = UIKit.screen_h() - 76.0
	SEARCH_X = 600.0 + extra.x * 0.5
	CANCEL_X = 1100.0 + extra.x * 0.5
	ROW_GAP = ROW_GAP_BASE + extra.y / 12.0   # twelve filter rows share the extra height


func _build_backdrop() -> void:
	var backdrop := ColorRect.new()
	_backdrop_rect = backdrop
	backdrop.color = Color(0.0, 0.0, 0.0, BACKDROP_ALPHA)
	backdrop.anchor_right  = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.z_index = 50
	# STOP so nothing behind the search screen can be clicked through it
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	# Light panel behind the filter rows only — the header and footer bands keep the dark backdrop,
	# so the white title and the coloured action buttons still read against them.
	var panel := ColorRect.new()
	panel.color = PANEL_COLOR if SHOW_FILTER_PANEL else Color(0.0, 0.0, 0.0, 0.0)
	panel.position = Vector2(0.0, HEADER_H)
	panel.size     = Vector2(UIKit.screen_w(), FOOTER_TOP - HEADER_H)
	panel.z_index  = 51
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)


func _build_header() -> void:
	var title := Label.new()
	title.theme = _theme_white
	title.text = "Card search"
	title.add_theme_font_size_override("font_size", TITLE_FONT)
	title.add_theme_color_override("font_color", UITheme.col("field_fg"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	title.position = Vector2((UIKit.screen_w() - 1200.0) * 0.5, 0.0)
	title.size     = Vector2(1200.0, HEADER_H)
	title.z_index  = CONTENT_Z
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title)

	var reset := Button.new()
	reset.theme = _theme_red
	reset.text  = "RESET"
	reset.add_theme_font_size_override("font_size", BTN_FONT)
	reset.position = Vector2(RESET_X, RESET_Y)
	reset.size     = Vector2(RESET_W, RESET_H)
	reset.custom_minimum_size = Vector2(RESET_W, RESET_H)
	reset.z_index  = CONTENT_Z
	reset.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	reset.pressed.connect(_on_reset_pressed)
	add_child(reset)


func _build_footer() -> void:
	_confirm_btn = Button.new()
	UIKit.style_button(_confirm_btn, "primary")
	_confirm_btn.text  = "SEARCH"
	_confirm_btn.add_theme_font_size_override("font_size", BTN_FONT)
	_confirm_btn.position = Vector2(SEARCH_X, FOOT_BTN_Y)
	_confirm_btn.size     = Vector2(FOOT_BTN_W, FOOT_BTN_H)
	_confirm_btn.custom_minimum_size = Vector2(FOOT_BTN_W, FOOT_BTN_H)
	_confirm_btn.z_index  = CONTENT_Z
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	add_child(_confirm_btn)

	var cancel := Button.new()
	cancel.theme = _theme_red
	cancel.text  = "CANCEL"
	cancel.add_theme_font_size_override("font_size", BTN_FONT)
	cancel.position = Vector2(CANCEL_X, FOOT_BTN_Y)
	cancel.size     = Vector2(FOOT_BTN_W, FOOT_BTN_H)
	cancel.custom_minimum_size = Vector2(FOOT_BTN_W, FOOT_BTN_H)
	cancel.z_index  = CONTENT_Z
	cancel.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	cancel.pressed.connect(_on_cancel_pressed)
	add_child(cancel)


## Lays the filter rows out top to bottom with a running y cursor, so a row that is entirely gated off (no
## unlocked options) simply isn't drawn and the rows below close the gap.
func focus_first_field() -> void:
	if _name_edit == null or not is_instance_valid(_name_edit):
		return
	var proxy: Control = _name_edit.get_node_or_null("OSKProxy") as Control
	if proxy != null and proxy.is_visible_in_tree():
		proxy.grab_focus()


func _build_rows() -> void:
	var y := CONTENT_TOP

	y = _build_name_row(y)
	y = _build_type_row(y)
	y = _build_set_row(y)
	y = _build_card_type_row(y)
	y = _build_stage_row(y)
	y = _build_trainer_sub_row(y)
	y = _build_pokemon_sub_row(y)
	y = _build_power_row(y)
	y = _build_rarity_row(y)
	y = _build_effect_row(y)
	y = _build_illustrator_row(y)
	y = _build_sort_row(y)

	# With every set unlocked (the tallest the screen ever gets) the rows finish at y=984 against a
	# FOOTER_TOP of 996 — about 12px of slack, so this screen is close to full.
	if y > FOOTER_TOP:
		push_warning("CardSearch: filter rows overflow the footer by %d px" % int(y - FOOTER_TOP))


func _build_name_row(y: float) -> float:
	var h := NAME_H
	_add_row_label("Name", y, h)

	_name_edit = LineEdit.new()
	_name_edit.theme = _theme_white
	_name_edit.position = Vector2(CTRL_X, y)
	_name_edit.size     = Vector2(NAME_W, h)
	_name_edit.custom_minimum_size = Vector2(NAME_W, h)
	_name_edit.add_theme_font_size_override("font_size", NAME_FONT)
	# Black was left over from the light filter panel.
	_name_edit.add_theme_color_override("font_color", UITheme.col("field_fg"))
	_name_edit.placeholder_text = "Card name..... (comma-separate for several)"
	_name_edit.z_index = CONTENT_Z
	_name_edit.text_changed.connect(_on_name_changed)
	# Enter in the name box runs the search, as long as something is actually filled in
	_name_edit.text_submitted.connect(func(_t: String): _on_confirm_pressed())
	add_child(_name_edit)
	# On-screen keyboard (any device).
	OnScreenKeyboard.attach(_name_edit, {"title": "Card name (comma-separate for several)",
		"submit": false})

	return y + h + ROW_GAP


func _build_type_row(y: float) -> float:
	_add_row_label("Pokémon type", y, CHIP_H)

	# The type chips are the one row that carries COLOUR, because here hue is data
	# rather than decoration - see UITheme.ENERGY_COLOUR.
	var rows : Array = []
	for entry in POKEMON_TYPES:
		rows.append({ "key": entry["key"], "tip": entry["key"] })
	var end_y := _flow_chips(rows, y, "type", _type_icons)
	for key in _type_icons:
		_tint_type_chip(_type_icons[key], String(key), _sel_types.has(key))

	return end_y + ROW_GAP


## Only unlocked sets are drawn and a line with nothing unlocked on it is not drawn at all, so the
## block grows with the player's collection: one short line on a new save, five once everything is
## open.
func _build_set_row(y: float) -> float:
	# Bucket the unlocked sets into their generation lines.
	var rows   : Array      = []
	var placed : Dictionary = {}
	for group in SET_ROW_GROUPS:
		var line : Array = []
		for entry in _set_list:
			var sid : String = entry["set_id"]
			if sid in _unlocked and sid in group:
				line.append(entry)
				placed[sid] = true
		if not line.is_empty():
			rows.append(line)

	# A set that SET_ROW_GROUPS doesn't name (a new set added later) gets a trailing line of its
	# own rather than quietly vanishing from the filter.
	var orphans : Array = []
	for entry2 in _set_list:
		var sid2 : String = entry2["set_id"]
		if sid2 in _unlocked and not placed.has(sid2):
			orphans.append(entry2)
	if not orphans.is_empty():
		var names : Array = []
		for o in orphans:
			names.append(o["set_id"])
		push_warning("CardSearch: sets missing from SET_ROW_GROUPS: " + str(names))
		rows.append(orphans)

	if rows.is_empty():
		return y

	# One generation per BLOCK, but each block flows and wraps on its own, so the
	# ex era spilling onto extra lines pushes the rows below it down instead of
	# squeezing every set into one pitch.
	var line_y := y
	for r in range(rows.size()):
		var line3 : Array = rows[r]
		var chip_rows : Array = []
		for entry3 in line3:
			chip_rows.append({ "key": entry3["set_id"], "tip": entry3["set_name"] })
		line_y = _flow_chips(chip_rows, line_y, "set", _set_icons) + CHIP_GAP_Y

	# The label is added AFTER the flow, because only now is the block's real
	# height known — with everything unlocked the ex era alone wraps three times.
	_add_row_label("Set", y, line_y - CHIP_GAP_Y - y)

	return line_y - CHIP_GAP_Y + ROW_GAP


func _build_card_type_row(y: float) -> float:
	_add_row_label("Card type", y, BTN_H)

	var x := CTRL_X
	for entry in CARD_TYPES:
		var key : String = entry["key"]
		var btn := _make_button(entry["label"], x, y, BTN_W, BTN_FONT)
		btn.pressed.connect(_on_card_type_pressed.bind(key))
		_card_type_btn[key] = btn
		x += BTN_W + BTN_GAP

	return y + BTN_H + ROW_GAP


func _build_stage_row(y: float) -> float:
	var shown := _visible_options(STAGES)
	if shown.is_empty():
		return y

	_add_row_label("Pokémon stage", y, BTN_H)

	var x := CTRL_X
	for entry in shown:
		var key : String = entry["key"]
		var btn := _make_button(entry["label"], x, y, BTN_W, BTN_FONT)
		btn.pressed.connect(_on_simple_toggle.bind("stage", key))
		_stage_btn[key] = btn
		x += BTN_W + BTN_GAP

	return y + BTN_H + ROW_GAP


func _build_trainer_sub_row(y: float) -> float:
	var shown := _visible_options(TRAINER_SUBS)
	if shown.is_empty():
		return y

	_add_row_label("Trainer sub type", y, BTN_H)

	var x := CTRL_X
	for entry in shown:
		var key : String = entry["key"]
		var btn := _make_button(entry["label"], x, y, BTN_W, BTN_FONT)
		btn.pressed.connect(_on_simple_toggle.bind("trainer_sub", key))
		_trainer_btn[key] = btn
		x += BTN_W + BTN_GAP

	return y + BTN_H + ROW_GAP


func _build_pokemon_sub_row(y: float) -> float:
	var shown := _visible_options(POKEMON_SUBS)
	if shown.is_empty():
		return y

	_add_row_label("Pokémon sub type", y, CHIP_H)
	return _flow_chips(shown, y, "pokemon_sub", _sub_icons) + ROW_GAP


## Built exactly like the sub type row above it — same _make_icon call, so the greyed icon_ art, the
## color_icon_ swap and the grow-and-glow pulse all come for free.
func _build_power_row(y: float) -> float:
	var shown := _visible_options(POWER_FILTERS)
	if shown.is_empty():
		return y

	_add_row_label("Has power or body", y, CHIP_H)
	return _flow_chips(shown, y, "power", _power_icons) + ROW_GAP


## Always an AND against every other filter, matched as a case-insensitive substring, so "sugimori"
## finds every Ken Sugimori card and "ken" finds his plus Ken Ikuji-Hirayama.
func _build_illustrator_row(y: float) -> float:
	_add_row_label("Illustrator", y, ILLUS_H)

	_illus_edit = LineEdit.new()
	_illus_edit.theme = _theme_white
	_illus_edit.position = Vector2(CTRL_X, y)
	_illus_edit.size     = Vector2(ILLUS_W, ILLUS_H)
	_illus_edit.custom_minimum_size = Vector2(ILLUS_W, ILLUS_H)
	_illus_edit.add_theme_font_size_override("font_size", ILLUS_FONT)
	_illus_edit.add_theme_color_override("font_color", UITheme.col("field_fg"))
	_illus_edit.placeholder_text = "Illustrator name..... (comma-separate for several)"
	_illus_edit.z_index = CONTENT_Z
	_illus_edit.text_changed.connect(_on_name_changed)
	_illus_edit.text_submitted.connect(func(_t: String): _on_confirm_pressed())
	add_child(_illus_edit)
	OnScreenKeyboard.attach(_illus_edit, {"title": "Illustrator (comma-separate for several)",
		"submit": false})

	return y + ILLUS_H + ROW_GAP


## Rarity is a whole-card property (Pokemon, Trainer and Energy all carry one), so unlike the stage
## and sub type rows it takes no part in the Pokemon/Trainer supertype lock.
func _build_rarity_row(y: float) -> float:
	_add_row_label("Rarity", y, CHIP_H)
	return _flow_chips(RARITIES, y, "rarity", _rarity_icons) + ROW_GAP


## EFFECTS row: one button that opens the effect picker, then a single line summarising the picks.
func _build_effect_row(y: float) -> float:
	if EffectTags.keys_present_in_sets(_unlocked).is_empty():
		return y
	_add_row_label("Effects", y, BTN_H)
	_effect_row_y = y

	_effect_btn = _make_button("CHOOSE EFFECTS", CTRL_X, y, EFFECT_BTN_W, BTN_FONT)
	_effect_btn.pressed.connect(open_effects_picker)

	_effect_summary = Control.new()
	_effect_summary.position = Vector2(CTRL_X + EFFECT_BTN_W + EFFECT_SUMMARY_GAP, y)
	_effect_summary.size = Vector2(CTRL_W - EFFECT_BTN_W - EFFECT_SUMMARY_GAP, BTN_H)
	_effect_summary.z_index = CONTENT_Z
	_effect_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_effect_summary)

	_refresh_effect_row()
	return y + BTN_H + ROW_GAP


## Repaints the EFFECTS row from _sel_effects / _effect_state: the button's label and colour, and the
## summary chips.
func _refresh_effect_row() -> void:
	if _effect_btn == null:
		return
	var n := _sel_effects.size()
	_effect_btn.text = "Choose effects" if n == 0 else "Effects (%d)" % n
	_set_button_selected(_effect_btn, n > 0, _theme_green)

	for c in _effect_summary.get_children():
		c.queue_free()
	if n == 0:
		_summary_text_chip("ANY EFFECT", 0.0, false)
		return

	var keys : Array = []
	for cat in EffectTags.categories():
		if _sel_effects.has(String(cat["key"])):
			keys.append(String(cat["key"]))

	var x := 0.0
	var room := _effect_summary.size.x
	# MATCH ALL with more than one pick changes what the row MEANS, so it leads the line.
	if String(_effect_state.get("mode", "any")) == "all" and n > 1:
		x = _summary_text_chip("ALL OF", x, true) + CHIP_GAP_X
	var scope_txt := _scope_text(int(_effect_state.get("scope", EffectTags.SRC_ALL)))
	var tail_w := 0.0
	if scope_txt != "":
		tail_w = _chip_width(scope_txt) + CHIP_GAP_X
	for i in range(keys.size()):
		var cat2 := EffectTags.category(keys[i])
		var label := String(cat2.get("label", keys[i]))
		var w := _chip_width(label) + EFFECT_GLYPH + 6.0
		var left := keys.size() - i - 1
		var more_w := (_chip_width("+%d MORE" % left) + CHIP_GAP_X) if left > 0 else 0.0
		if x + w + more_w + tail_w > room:
			x = _summary_text_chip("+%d MORE" % (keys.size() - i), x, true) + CHIP_GAP_X
			break
		var chip := Button.new()
		chip.text = label
		chip.icon = EffectTags.icon(keys[i], EFFECT_GLYPH)
		chip.position = Vector2(x, (BTN_H - CHIP_H) * 0.5)
		chip.custom_minimum_size = Vector2(0, CHIP_H)
		chip.size = Vector2(w, CHIP_H)
		chip.focus_mode = Control.FOCUS_NONE     # the CHOOSE button is the row's one cursor stop
		chip.tooltip_text = String(cat2.get("desc", label))
		_apply_chip_style(chip, "selected")
		chip.add_theme_constant_override("h_separation", 6)
		chip.pressed.connect(open_effects_picker)
		_effect_summary.add_child(chip)
		x += w + CHIP_GAP_X
	if scope_txt != "":
		_summary_text_chip(scope_txt, x, true)


## A plain read-only chip in the summary line.
func _summary_text_chip(text: String, x: float, on: bool) -> float:
	var chip := Button.new()
	chip.text = text
	chip.position = Vector2(x, (BTN_H - CHIP_H) * 0.5)
	chip.custom_minimum_size = Vector2(0, CHIP_H)
	chip.size = Vector2(_chip_width(text), CHIP_H)
	chip.focus_mode = Control.FOCUS_NONE
	_apply_chip_style(chip, "secondary")
	if not on:
		chip.modulate = Color(1, 1, 1, 0.55)
	chip.pressed.connect(open_effects_picker)
	_effect_summary.add_child(chip)
	return x + chip.size.x


## "" when every source is allowed, otherwise which parts of the card count.
func _scope_text(scope: int) -> String:
	if scope == EffectTags.SRC_ALL:
		return ""
	var parts : Array = []
	if scope & EffectTags.SRC_ATTACK:
		parts.append("ATTACKS")
	if scope & EffectTags.SRC_POWER:
		parts.append("POWERS")
	if scope & EffectTags.SRC_CARD:
		parts.append("TRAINERS")
	return "ON " + " + ".join(parts)


func effects_picker_open() -> bool:
	return _effect_picker != null and is_instance_valid(_effect_picker)


func open_effects_picker() -> void:
	if effects_picker_open():
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	# The picker has no background of its own: it shows THIS screen's backdrop (the deck's animated
	# stripes + gradient, dimmed) so going in and out is seamless and nothing is re-generated.
	_hidden_for_picker.clear()
	for c in get_children():
		if c is CanvasItem and c != _backdrop_rect and (c as CanvasItem).visible:
			(c as CanvasItem).visible = false
			_hidden_for_picker.append(c)
	_effect_picker = EffectPicker.new()
	add_child(_effect_picker)
	_effect_picker.setup(self, _sel_effects, _effect_state, _unlocked)
	_effect_picker.changed.connect(_on_effects_changed)
	_effect_picker.closed.connect(close_effects_picker)
	InputDevice.push_scope(_effect_picker)
	if UIKit.nav_active():
		_effect_picker.focus_first.call_deferred()


func close_effects_picker() -> void:
	if not effects_picker_open():
		return
	InputDevice.pop_scope(_effect_picker)
	_effect_picker.queue_free()
	_effect_picker = null
	for c in _hidden_for_picker:
		if is_instance_valid(c):
			(c as CanvasItem).visible = true
	_hidden_for_picker.clear()
	_refresh_effect_row()
	_refresh_confirm_button()
	if UIKit.nav_active() and _effect_btn != null:
		_effect_btn.grab_focus.call_deferred()


func _on_effects_changed() -> void:
	_refresh_effect_row()
	_refresh_confirm_button()


func _build_sort_row(y: float) -> float:
	_add_row_label("Sort by", y, BTN_H)

	var x := CTRL_X
	for entry in SORT_MODES:
		var key : String = entry["key"]
		var btn := _make_button(entry["label"], x, y, BTN_W, BTN_FONT)
		btn.pressed.connect(_on_sort_pressed.bind(key))
		_sort_btn[key] = btn
		x += BTN_W + BTN_GAP

	_refresh_sort_buttons()
	return y + BTN_H + ROW_GAP


# ══════════════════════════════════════════════════════════════════════════════
# Build helpers
# ══════════════════════════════════════════════════════════════════════════════

# The notes above that name them are the layout's history.


## Filters an option table down to the entries whose unlock gate has been met.
func _visible_options(table: Array) -> Array:
	var out : Array = []
	for entry in table:
		var gate : String = entry.get("gate", "")
		if gate == "" or gate in _unlocked:
			out.append(entry)
	return out


func _add_row_label(text: String, y: float, h: float) -> void:
	var lbl := Label.new()
	lbl.theme = _theme_white
	lbl.text  = text
	lbl.add_theme_font_size_override("font_size", LABEL_FONT)
	lbl.add_theme_color_override("font_color", LABEL_COLOR)
	lbl.position = Vector2(LABEL_X, y)
	lbl.size     = Vector2(LABEL_W, h)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.z_index  = CONTENT_Z
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lbl)


## Creates one unselected filter icon.
func _make_icon(folder: String, stem: String, cell: float, pos: Vector2, tip: String) -> Control:
	# `folder`, `stem` and `cell` stay in the signature and in the metas so every
	# call site reads the way it did, but no art is loaded any more.
	var chip := Button.new()
	chip.text = tip
	chip.position = pos
	chip.custom_minimum_size = Vector2(0, CHIP_H)
	chip.size = Vector2(_chip_width(tip), CHIP_H)
	chip.z_index = CONTENT_Z
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.tooltip_text = tip
	# Toggled through gui_input (not `pressed`), so it is a nav tile: the D-pad lands on it
	# and A / Space replays the click into _on_icon_input.
	UIKit.make_nav_tile(chip, false)
	# Centre pivot so the selected pulse grows from the middle.
	chip.pivot_offset = chip.size / 2.0
	chip.set_meta("folder", folder)
	chip.set_meta("stem", stem)
	chip.set_meta("selected", false)
	chip.set_meta("blocked", false)
	_apply_chip_style(chip, "secondary")
	add_child(chip)
	return chip


## UIKit.style_button() points the button at a variant theme whose face carries
## btn_pad_v as a content margin — 13px top and bottom, which forces a ~48px
## minimum on a 38px chip.
##
## ALWAYS use this instead of style_button() on this screen, including on re-style
## (selection swaps the theme back and the overrides would then draw the wrong
## variant's texture).
func _apply_chip_style(btn: Button, variant: String) -> void:
	UIKit.style_button(btn, variant)
	btn.add_theme_font_size_override("font_size", CHIP_FONT)
	_tighten(btn, CHIP_PAD_X, CHIP_PAD_Y)


## Re-margins a themed button's normal/hover/pressed/disabled faces in place.
##
## It clears its own overrides before reading, and it MUST.
##
## get_theme_stylebox() checks local stylebox OVERRIDES before it looks at the
## button's theme.
##
## The buttons that DID go pink were the ones that never came through here with a
## stale override on them - _set_button_locked_on writes a fresh StyleBoxFlat of
## its own, which is exactly why the user saw the forced-on buttons work and
## nothing else.
func _tighten(btn: Button, pad_x: float, pad_y: float) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		# Drop the previous override FIRST, so the lookup below falls through to
		# whatever theme the button is pointing at right now.
		btn.remove_theme_stylebox_override(state)
		var box: StyleBox = btn.get_theme_stylebox(state, "Button")
		if box == null:
			continue
		var dup: StyleBox = box.duplicate()
		dup.content_margin_left = pad_x
		dup.content_margin_right = pad_x
		dup.content_margin_top = pad_y
		dup.content_margin_bottom = pad_y
		btn.add_theme_stylebox_override(state, dup)


## Width a chip needs for its label, floored so the short ones do not look starved.
func _chip_width(text: String) -> float:
	var f: Font = UITheme.font("button")
	var w: float = f.get_string_size(UITheme.cased("button", text), HORIZONTAL_ALIGNMENT_LEFT, -1,
		CHIP_FONT).x + CHIP_PAD_X * 2.0
	return maxf(w, CHIP_MIN_W)


## Lays a run of chips left to right from CTRL_X, wrapping to a new line when the
## next one would pass the right margin.
##
## This replaces the fixed-pitch maths every icon row used.
func _flow_chips(entries: Array, y: float, category: String, store: Dictionary) -> float:
	var x := CTRL_X
	var line_y := y
	for entry in entries:
		var key: String = String(entry["key"])
		var w := _chip_width(String(entry["tip"]))
		if x > CTRL_X and x + w > CTRL_X + CTRL_W:
			x = CTRL_X
			line_y += CHIP_H + CHIP_GAP_Y
		var chip := _make_icon("", key, CHIP_H, Vector2(x, line_y), String(entry["tip"]))
		chip.gui_input.connect(_on_icon_input.bind(chip, category, key))
		store[key] = chip
		x += w + CHIP_GAP_X
	return line_y + CHIP_H


func _make_button(text: String, x: float, y: float, w: float, font_size: int) -> Button:
	var btn := Button.new()
	btn.theme = _theme_white
	btn.text  = text
	btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	btn.add_theme_font_size_override("font_size", font_size)
	btn.position = Vector2(x, y)
	btn.size     = Vector2(w, BTN_H)
	btn.custom_minimum_size = Vector2(w, BTN_H)
	btn.z_index  = CONTENT_Z
	_tighten(btn, 10.0, BTN_PAD_Y)
	add_child(btn)
	return btn


# ══════════════════════════════════════════════════════════════════════════════
# Selection visuals
# ══════════════════════════════════════════════════════════════════════════════

## Swaps an icon between its greyed "icon_" art and its "color_icon_" art, and starts / stops the
## same grow-and-glow pulse used for cards that are in the deck.
##
## _apply_lock re-asserts every icon's look after each click, so this early-outs when the icon is
## already in the requested state — otherwise every selected icon's pulse would restart (and visibly
## snap back to full size) each time the player touched any other icon on the screen.
const CHIP_IDLE_SAT   := 0.8
const CHIP_IDLE_ALPHA := 0.45

func _tint_type_chip(chip: Control, type_key: String, selected: bool) -> void:
	if not (chip is Button):
		return
	var b := chip as Button
	# Retest 2 painted them pink along with everything else, which was wrong: this
	# row is a colour KEY, and a key that turns every entry the same colour when
	# picked has stopped being one.
	#
	#   idle      CHIP_IDLE_SAT of the type colour, at CHIP_IDLE_ALPHA
	#   selected  the type colour exactly - full saturation, fully opaque
	var fill := UITheme.energy_colour(type_key.capitalize())
	var idle := fill
	idle.s = fill.s * CHIP_IDLE_SAT      # HSV saturation, so the hue is untouched
	idle.a = CHIP_IDLE_ALPHA
	var on := fill
	on.s = 1.0
	on.a = 1.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = on if selected else idle
	sb.set_corner_radius_all(UITheme.mi("corner_radius"))
	sb.anti_aliasing = true
	sb.content_margin_left = CHIP_PAD_X
	sb.content_margin_right = CHIP_PAD_X
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	if selected:
		sb.set_border_width_all(2)
		sb.border_color = Color.WHITE
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", UITheme.energy_fg(type_key.capitalize()))
	b.add_theme_font_size_override("font_size", CHIP_FONT)


func _set_icon_selected(icon: Control, selected: bool, force: bool = false) -> void:
	if not force and bool(icon.get_meta("selected", false)) == selected:
		return
	icon.set_meta("selected", selected)

	if icon is Button:
		var type_key := String(icon.get_meta("stem", ""))
		if _type_icons.has(type_key):
			_tint_type_chip(icon, type_key, selected)
		else:
			_apply_chip_style(icon as Button, "selected" if selected else "secondary")
		(icon as Button).add_theme_font_size_override("font_size", CHIP_FONT)

	var old = icon.get_meta("pulse", null)
	if old != null:
		old.kill()
	icon.set_meta("pulse", null)

	icon.scale = Vector2.ONE
	icon.modulate = Color.WHITE

	# A chip that grows and shrinks forever is the only control in the game that
	# does, and it fights the thing it is trying to say - a filter is either on or
	# off, which is a STATE, and the rest of the game spells a state out with the
	# "selected" button skin.
	if selected:
		var skin := "<not a button>"
		if icon is Button and (icon as Button).theme != null:
			skin = (icon as Button).theme.resource_path


func _set_icon_blocked(icon: Control, blocked: bool, selected: bool) -> void:
	var was_blocked := bool(icon.get_meta("blocked", false))
	if blocked:
		icon.set_meta("blocked", true)
		if was_blocked:
			return
		var old = icon.get_meta("pulse", null)
		if old != null:
			old.kill()
		icon.set_meta("pulse", null)
		icon.scale = Vector2.ONE
		icon.modulate = Color(1.0, 1.0, 1.0, BLOCKED_ICON_ALPHA)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		icon.set_meta("blocked", false)
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		_set_icon_selected(icon, selected, was_blocked)


func _set_button_selected(btn: Button, selected: bool, selected_theme: Theme) -> void:
	btn.disabled = false
	btn.theme = selected_theme if selected else _theme_white
	_tighten(btn, 10.0, BTN_PAD_Y)


## A card type button that is forced on by another row's selection: it stays in the
## SELECTED colour (so it still reads as selected) but can't be clicked, because it
## isn't the player's choice to make while the row that implied it still has
## something in it.
##
## It is UIKit.selection_colour() now — the same pink the Options buttons use,
## from the same token, so a colour-scheme change carries it.
func _set_button_locked_on(btn: Button) -> void:
	btn.theme = _theme_green
	btn.disabled = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIKit.selection_colour()
	sb.set_corner_radius_all(UITheme.mi("btn_radius"))
	sb.anti_aliasing = true
	sb.content_margin_left   = 10.0
	sb.content_margin_right  = 10.0
	sb.content_margin_top    = BTN_PAD_Y
	sb.content_margin_bottom = BTN_PAD_Y
	btn.add_theme_stylebox_override("disabled", sb)
	btn.add_theme_color_override("font_disabled_color", Color.WHITE)


## A button blocked out by the opposite supertype's lock — greyed exactly like the deck screen's
## disabled set-navigation arrows.
func _set_button_blocked(btn: Button) -> void:
	btn.theme = _theme_white
	btn.disabled = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.67, 0.67, 0.67, 1.0)
	sb.set_corner_radius_all(UITheme.mi("btn_radius"))
	sb.anti_aliasing = true
	sb.content_margin_left   = 10.0
	sb.content_margin_right  = 10.0
	sb.content_margin_top    = BTN_PAD_Y
	sb.content_margin_bottom = BTN_PAD_Y
	btn.add_theme_stylebox_override("disabled", sb)
	btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.35, 0.35, 1.0))


func _clear_button_overrides(btn: Button) -> void:
	btn.remove_theme_stylebox_override("disabled")
	btn.remove_theme_color_override("font_disabled_color")


# ══════════════════════════════════════════════════════════════════════════════
# Input handling
# ══════════════════════════════════════════════════════════════════════════════

## Shared click handler for every filter icon (type / set / pokemon sub / effect). style guard: a
## mouse WHEEL event is also an InputEventMouseButton, so the button index is checked explicitly
## rather than trusting `pressed` alone — scrolling over an icon must not toggle it.
func _on_icon_input(event: InputEvent, icon: Control, category: String, key: String) -> void:
	if not event is InputEventMouseButton:
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return

	var store := _selection_store(category)
	var now_on := not store.has(key)
	if now_on:
		store[key] = true
	else:
		store.erase(key)

	SoundManagerScript.play_sfx(
		SoundManagerScript.SFX_plus_select if now_on else SoundManagerScript.SFX_minus_select
	)

	_set_icon_selected(icon, now_on)
	_apply_lock()
	_refresh_confirm_button()


## Shared handler for the plain Kenney toggle rows (Pokemon stage / trainer sub type).
func _on_simple_toggle(category: String, key: String) -> void:
	var store := _selection_store(category)
	var now_on := not store.has(key)
	if now_on:
		store[key] = true
	else:
		store.erase(key)

	SoundManagerScript.play_sfx(
		SoundManagerScript.SFX_plus_select if now_on else SoundManagerScript.SFX_minus_select
	)

	# _apply_lock restyles every button in both rows from the selection dictionaries, so there's
	# nothing to repaint here — it is the single source of truth for how these buttons look.
	_apply_lock()
	_refresh_confirm_button()


func _on_card_type_pressed(key: String) -> void:
	var now_on := not _sel_card_types.has(key)
	if now_on:
		_sel_card_types[key] = true
		_manual_card_types[key] = true
	else:
		_sel_card_types.erase(key)
		_manual_card_types.erase(key)

	SoundManagerScript.play_sfx(
		SoundManagerScript.SFX_plus_select if now_on else SoundManagerScript.SFX_minus_select
	)

	_apply_lock()
	_refresh_confirm_button()


func _on_sort_pressed(key: String) -> void:
	if _sort_mode == key:
		return          # sort is a radio, not a toggle — there is always exactly one mode
	_sort_mode = key
	_sort_chain.erase(key)
	_sort_chain.push_front(key)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_refresh_sort_buttons()


func _on_name_changed(_new_text: String) -> void:
	_refresh_confirm_button()


func _on_reset_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)

	_name_edit.text = ""
	if _illus_edit != null:
		_illus_edit.text = ""

	for key in _type_icons:
		_sel_types.erase(key)
		_set_icon_selected(_type_icons[key], false)
	for key in _set_icons:
		_sel_sets.erase(key)
		_set_icon_selected(_set_icons[key], false)
	for key in _sub_icons:
		_sel_pokemon_subs.erase(key)
		_set_icon_selected(_sub_icons[key], false)
	for key in _rarity_icons:
		_sel_rarities.erase(key)
		_set_icon_selected(_rarity_icons[key], false)
	for key in _power_icons:
		_sel_powers.erase(key)
		_set_icon_selected(_power_icons[key], false)
	# Cleared IN PLACE: the effect picker edits this same Dictionary.
	_sel_effects.clear()
	_effect_state["mode"] = "any"
	_effect_state["scope"] = EffectTags.SRC_ALL
	_refresh_effect_row()

	_sel_card_types.clear()
	_manual_card_types.clear()
	_sel_stages.clear()
	_sel_trainer_subs.clear()

	for key in _card_type_btn:
		_clear_button_overrides(_card_type_btn[key])
		_set_button_selected(_card_type_btn[key], false, _theme_green)
	for key in _stage_btn:
		_clear_button_overrides(_stage_btn[key])
		_set_button_selected(_stage_btn[key], false, _theme_green)
	for key in _trainer_btn:
		_clear_button_overrides(_trainer_btn[key])
		_set_button_selected(_trainer_btn[key], false, _theme_green)

	# Sort mode is a view preference rather than a filter, so RESET leaves it on the default.
	_sort_mode = "set"
	_sort_chain = ["set"]
	_refresh_sort_buttons()

	_apply_lock()
	_refresh_confirm_button()

	# The search behind it is cleared when the player confirms the empty screen (the
	# SEARCH button reads CLEAR then), and CANCEL brings the old filters straight back
	# - see _on_cancel_pressed.


func _on_confirm_pressed() -> void:
	if not _has_any_filter():
		if _applied.is_empty():
			return
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		_applied = {}
		search_reset.emit()
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_pending = _snapshot()
	search_confirmed.emit(build_criteria())


func _on_cancel_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	if not _applied.is_empty():
		_restore(_applied)
	search_cancelled.emit()


##
## _pending is snapshotted the moment SEARCH is pressed; the deck builder calls
## commit_applied() only once that search actually found cards (a search that
## finds nothing leaves the old results up, so the old snapshot must stand).
var _applied : Dictionary = {}
var _pending : Dictionary = {}

func commit_applied() -> void:
	_applied = _pending
	_pending = {}
	_refresh_confirm_button()


func _snapshot() -> Dictionary:
	return {
		"name":     _name_edit.text if _name_edit != null else "",
		"illus":    _illus_edit.text if _illus_edit != null else "",
		"types":    _sel_types.duplicate(),
		"sets":     _sel_sets.duplicate(),
		"card":     _sel_card_types.duplicate(),
		"manual":   _manual_card_types.duplicate(),
		"stages":   _sel_stages.duplicate(),
		"trainer":  _sel_trainer_subs.duplicate(),
		"poke_sub": _sel_pokemon_subs.duplicate(),
		"rarity":   _sel_rarities.duplicate(),
		"powers":   _sel_powers.duplicate(),
		"effects":  _sel_effects.duplicate(),
		"effect_state": _effect_state.duplicate(),
		"sort":     _sort_mode,
		"sort_chain": _sort_chain.duplicate(),
	}


## Puts a _snapshot() back - the selection stores, both text boxes, every icon's
## lit state, and then the lock/sort/confirm repaint that every click ends with.
func _restore(snap: Dictionary) -> void:
	if _name_edit != null:
		_name_edit.text = snap["name"]
	if _illus_edit != null:
		_illus_edit.text = snap["illus"]
	_sel_types = snap["types"].duplicate()
	_sel_sets = snap["sets"].duplicate()
	_sel_card_types = snap["card"].duplicate()
	_manual_card_types = snap["manual"].duplicate()
	_sel_stages = snap["stages"].duplicate()
	_sel_trainer_subs = snap["trainer"].duplicate()
	_sel_pokemon_subs = snap["poke_sub"].duplicate()
	_sel_rarities = snap["rarity"].duplicate()
	_sel_powers = snap["powers"].duplicate()
	_sel_effects = snap["effects"].duplicate()
	_effect_state = (snap.get("effect_state", {"mode": "any", "scope": EffectTags.SRC_ALL}) as Dictionary).duplicate()
	_sort_mode = snap["sort"]
	_sort_chain = (snap.get("sort_chain", [_sort_mode]) as Array).duplicate()
	for pair in [[_type_icons, _sel_types], [_set_icons, _sel_sets], [_sub_icons, _sel_pokemon_subs],
			[_rarity_icons, _sel_rarities], [_power_icons, _sel_powers]]:
		var icons: Dictionary = pair[0]
		var store: Dictionary = pair[1]
		for key in icons:
			_set_icon_selected(icons[key], store.has(key))
	_refresh_effect_row()
	_refresh_sort_buttons()
	_apply_lock()
	_refresh_confirm_button()


## Returns the selection Dictionary a category writes into, so the toggle handlers stay generic.
func _selection_store(category: String) -> Dictionary:
	match category:
		"type":        return _sel_types
		"set":         return _sel_sets
		"stage":       return _sel_stages
		"trainer_sub": return _sel_trainer_subs
		"pokemon_sub": return _sel_pokemon_subs
		"rarity":      return _sel_rarities
		"power":       return _sel_powers
	return {}


# ══════════════════════════════════════════════════════════════════════════════
# Card type lock
# ══════════════════════════════════════════════════════════════════════════════

# Rows that can only ever describe a Pokemon, and rows that can only ever describe a Trainer.
#
# It used to be deliberately one-way (a sub type implied a card type, but never the reverse), which
# left "Trainer" selectable alongside a live POKEMON SUB TYPE row: a combination that can match
# nothing, offered as though it were valid.
#
# The two directions stay distinct in the UI, and the difference is deliberate:
#   * a FORCED card type (implied by a sub-row) goes green-and-DISABLED — the player cannot undo it
#     without first clearing the row that implied it;
#   * a HAND-PICKED card type stays green and clickable, so it can always be toggled back off. Only
#     the rows it excludes go grey.
# Selecting BOTH Pokemon and Trainer blocks nothing: OR-within-a-category means a card may be either.
#
# Still NOT part of the lock, on purpose: RARITY (a whole-card property) and HAS POWER OR BODY
# (eight Trainers carry a real Poke-Body, so forcing Pokemon there would hide real matches).

func _pokemon_rows_selected() -> bool:
	return not _sel_types.is_empty() or not _sel_stages.is_empty() or not _sel_pokemon_subs.is_empty()


func _trainer_rows_selected() -> bool:
	return not _sel_trainer_subs.is_empty()


# Last [lock, block_pokemon, block_trainer] reported by _apply_lock(), so the console line below
# only fires when the lock state actually moves rather than on every click.
var _last_lock_state : Array = []


## Can a card of this supertype still be in the results?
func _supertype_possible(key: String) -> bool:
	return _sel_card_types.is_empty() or _sel_card_types.has(key)


## "" when nothing is locked, otherwise the supertype that is being forced.
func _current_lock() -> String:
	if _trainer_rows_selected():
		return "Trainer"
	if _pokemon_rows_selected():
		return "Pokémon"
	return ""


## Re-applies the whole lock state from scratch.
func _apply_lock() -> void:
	var lock := _current_lock()

	# ── Card Type row ──
	for entry in CARD_TYPES:
		var key : String = entry["key"]
		var btn : Button = _card_type_btn[key]
		_clear_button_overrides(btn)

		if lock == "":
			# Nothing is forcing a card type.
			if _sel_card_types.has(key) and not _manual_card_types.has(key):
				_sel_card_types.erase(key)
			_set_button_selected(btn, _sel_card_types.has(key), _theme_green)
		elif key == lock:
			_sel_card_types[key] = true
			_set_button_locked_on(btn)
		else:
			_sel_card_types.erase(key)
			_manual_card_types.erase(key)
			_set_button_blocked(btn)

	# Read AFTER the Card Type loop above, which is what settles _sel_card_types for this pass —
	# it force-selects a locked type and erases the ones a lock blocks out.
	#
	# The `lock` terms are strictly redundant (a Trainer lock has already forced _sel_card_types to
	# {"Trainer"}, so _supertype_possible("Pokémon") is false anyway) and are kept only so the
	# original one-way rule still reads plainly in the code.
	var block_pokemon := lock == "Trainer" or not _supertype_possible("Pokémon")
	var block_trainer := lock == "Pokémon" or not _supertype_possible("Trainer")

	# ── Pokemon-only rows: blocked by a Trainer sub type, or by picking Trainer/Energy by hand ──
	for key in _type_icons:
		_set_icon_blocked(_type_icons[key], block_pokemon, _sel_types.has(key))
	for key in _sub_icons:
		_set_icon_blocked(_sub_icons[key], block_pokemon, _sel_pokemon_subs.has(key))
	for key in _stage_btn:
		var sbtn : Button = _stage_btn[key]
		_clear_button_overrides(sbtn)
		if block_pokemon:
			_set_button_blocked(sbtn)
		else:
			_set_button_selected(sbtn, _sel_stages.has(key), _theme_green)

	# ── Trainer-only row: blocked by any Pokemon-only row, or by picking Pokemon/Energy by hand ──
	for key in _trainer_btn:
		var tbtn : Button = _trainer_btn[key]
		_clear_button_overrides(tbtn)
		if block_trainer:
			_set_button_blocked(tbtn)
		else:
			_set_button_selected(tbtn, _sel_trainer_subs.has(key), _theme_green)

	# Only on a CHANGE. _apply_lock() runs on every single click anywhere on this screen, so an
	# unconditional print would bury the console in identical lines.
	var state := [lock, block_pokemon, block_trainer]
	if state != _last_lock_state:
		_last_lock_state = state


func _refresh_sort_buttons() -> void:
	for entry in SORT_MODES:
		var key : String = entry["key"]
		if _sort_btn.has(key):
			# Blue rather than green — sort is a view setting, not a filter, so it reads differently
			_set_button_selected(_sort_btn[key], _sort_mode == key, _theme_blue)


## True when at least one actual filter is set.
func _has_any_filter() -> bool:
	if _name_edit != null and _name_edit.text.strip_edges() != "":
		return true
	if _illus_edit != null and _illus_edit.text.strip_edges() != "":
		return true
	return not (_sel_types.is_empty() and _sel_sets.is_empty() and _sel_card_types.is_empty()
		and _sel_stages.is_empty() and _sel_trainer_subs.is_empty()
		and _sel_pokemon_subs.is_empty() and _sel_rarities.is_empty()
		and _sel_powers.is_empty() and _sel_effects.is_empty())


func _refresh_confirm_button() -> void:
	if _confirm_btn == null:
		return
	var can_search := _has_any_filter()
	_clear_button_overrides(_confirm_btn)
	var can_clear := not can_search and not _applied.is_empty()
	_confirm_btn.text = "Clear" if can_clear else "Search"
	if can_search or can_clear:
		_confirm_btn.disabled = false
		UIKit.style_button(_confirm_btn, "primary")
	else:
		_set_button_blocked(_confirm_btn)


# ══════════════════════════════════════════════════════════════════════════════
# Output
# ══════════════════════════════════════════════════════════════════════════════

## Snapshots the current selections into the criteria Dictionary the deck builder filters with.
func build_criteria() -> Dictionary:
	var name_terms  := parse_search_terms(_name_edit.text if _name_edit != null else "")
	var illus_terms := parse_search_terms(_illus_edit.text if _illus_edit != null else "")
	return {
		"name_terms":   name_terms,
		"illus_terms":  illus_terms,
		"types":        _sel_types.keys(),
		"sets":         _sel_sets.keys(),
		"card_types":   _sel_card_types.keys(),
		"stages":       _sel_stages.keys(),
		"trainer_subs": _sel_trainer_subs.keys(),
		"pokemon_subs": _sel_pokemon_subs.keys(),
		"rarities":     _sel_rarities.keys(),
		"powers":       _sel_powers.keys(),
		"effects":      _sel_effects.keys(),
		"effect_mode":  String(_effect_state.get("mode", "any")),
		"effect_scope": int(_effect_state.get("scope", EffectTags.SRC_ALL)),
		"sort":         _sort_mode,
		"sort_chain":   _sort_chain.duplicate(),
	}


##
## A comma has none of that ambiguity — **not one of the ~2,000 cards in any of the 37 sets has a
## comma in its name** — so a comma is only ever a separator and every one of those failsafes is
## gone with it.
##
## Returns a plain Array of lower-cased, non-empty terms.
##
## Spacing around the comma is free — terms are stripped — so "Dratini,Dragonite" and
## "Dratini, Dragonite" are the same search, and a trailing "Dratini," just drops the empty tail.
##
## ONE KNOWN WRINKLE, in the illustrator box only: 24 cards in neo1-neo4 carry a collaborator
## credit of the form "K.
static func parse_search_terms(raw: String) -> Array:
	var terms : Array = []
	for part in raw.to_lower().split(","):
		var t := String(part).strip_edges()
		if t != "":
			terms.append(t)
	return terms

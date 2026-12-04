extends Control

# ─── Constants ───────────────────────────────────────────────────────────────

var PLAYER_DATA_PATH: String:
	get: return GameState.PLAYER_CURRENT_DATA_PATH
const SET_DICT_PATH        := "res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json"
var OWNED_CARDS_FOLDER: String:
	get: return GameState.OWNED_CARDS_FOLDER
var PLAYER_DECKS_FOLDER: String:
	get: return GameState.PLAYER_DECKS_FOLDER
## Debug mode only: where "Save as opponent deck" / "Load opponent deck" read and write.
## Written into res://, so this only sticks when running from the editor.
const OPPONENT_DECKS_FOLDER := "res://NPC_and_Opponent_Data/Opponent_Deck_Data/"
## Debug mode only: "Load theme deck" reads the official theme deck recipes from here.
## One sub-folder per set (named after the set's set_name in Set_ID_Names_Dictionary.json,
## e.g. "Rocket"), each holding "<Deck Name>.json" plus its box art "<Deck Name>.png".
## READ ONLY: nothing on this screen ever writes here - Save goes to the player's decks and
## "Save as opponent deck" to OPPONENT_DECKS_FOLDER, so the recipes can't be overwritten.
const THEME_DECKS_FOLDER := "res://NPC_and_Opponent_Data/Theme_Decks/"

# ── Chrome geometry (UI overhaul) ────────────────────────────────────────────
# TWEAKABLE. The sidebar keeps its authored x band (1690..1916); only the grid and
# the header furniture are placed from here.
const GRID_X          := 3.0
const GRID_W_BASE     := 1678.0
var GRID_W            := GRID_W_BASE      # live, see _compute_layout()
## Zero: the card grid runs edge to edge between the two bars, so the first and
## last rows line up with the header and footer instead of floating inside a
## dark band.
const GRID_INSET_Y    := 0.0
const DECK_NAME_W     := 330.0
const DECK_NAME_H     := 52.0
## 40% down from 54: the arrows were competing with the set name.
const STEPPER_ARROW_W := 32.0
## ISSUE #184: the glyph is doubled (10 -> 20) and set in the bold face — at 10px
## the '<' and '>' were barely visible against the header gradient.
const STEPPER_ARROW_FONT := 20
## ISSUE #184: the button is 10px taller than it is wide.
const STEPPER_ARROW_H := STEPPER_ARROW_W + 10.0
## Deck name, up from the 19px `name` role.
const DECK_NAME_FONT     := 26

# ── Deck viewer contents list ────────────────────────────────────────────────
# TWEAKABLE. Sits in the same right-hand band the sidebar uses.
var VIEWER_LIST_X     := 1690.0           # live: the sidebar band, see _compute_layout()
const VIEWER_LIST_W   := 226.0
const VIEWER_LIST_PAD := 10.0
const VIEWER_ROW_H    := 34.0
const VIEWER_ROW_GAP  := 6
## ISSUE #191: horizontal inset inside each contents row, so the card name and its
## count both clear the panel border.
const VIEWER_ROW_PAD  := 8
const STEPPER_NAME_W  := 520.0
const SEARCH_BTN_W    := 300.0

# ── Right sidebar ────────────────────────────────────────────────────────────
# TWEAKABLE. The sidebar keeps the x band the scene authored (1690..1916).
# Top to bottom: energies, composition, then the three deck tools at the bottom.
const SIDE_X_BASE     := 1690.0
## Live: pinned to the right edge (screen width - 230), see _compute_layout().
var SIDE_X            := SIDE_X_BASE
const SIDE_W          := 226.0
const SIDE_PAD        := 10.0

const ENERGY_PANEL_Y  := 100.0
const ENERGY_PANEL_H  := 252.0
const ENERGY_ICON     := Vector2(66.0, 90.0)
const ENERGY_COL_DX   := [9.0, 82.0, 155.0]   # from SIDE_X
var ENERGY_COL_X      := [1699.0, 1772.0, 1845.0]
const ENERGY_ROW_Y    := [146.0, 246.0]
## Outline behind the per-energy count, so it reads on light card art.
const ENERGY_COUNT_OUTLINE := 7

const COMP_PANEL_Y    := 368.0
const COMP_PANEL_H    := 246.0

## ISSUE #188: the "XX / 60" pill sits UNDER the composition box now, matching its
## width, rather than beside the deck name in the header.
const COUNT_PILL_Y    := COMP_PANEL_Y + COMP_PANEL_H + 14.0
const COUNT_PILL_H    := 44.0
const COMP_ROW_H      := 40.0
const COMP_METER_H    := 10.0
## ISSUE #189: +20% on the sidebar headings and the composition category names
## (the 13.5px small_label role rounds to 14, so these are 17 and 16).
const SIDE_HEADING_FONT := 17
const COMP_ROW_FONT     := 16

## The three deck tools, bottom-aligned so they sit under the composition box.
const TOOL_BTN_H      := 66.0
const TOOL_BTN_GAP    := 10.0
const TOOL_STACK_GAP  := 16.0   # tool stack bottom -> footer
var TOOL_STACK_BOT    := 972.0

## EIGHT columns, with the cards shrunk to take up exactly the same room.
## Sized so eight columns plus CARD_H_SEP still fit GRID_W:
## 8 * 201 + 7 * 10 = 1678, exactly GRID_W. Raising the gap means shrinking this,
## and the height must keep the 177:246 card aspect (201 * 1.3898 = 279).
const CARD_SIZE_BASE := Vector2(201, 279)
## Live: grown with UIKit.item_scale() and fitted to GRID_W, see _compute_layout().
var CARD_SIZE         := CARD_SIZE_BASE
## Raised from 2: at 2px the cards read as one solid sheet rather than as a grid
## of separate items.
## Composition rows, in display order, with their headings.
const COMP_ORDER := ["basic", "stage1", "stage2", "trainer", "energy"]
const COMP_LABEL := {
	"basic":   "Basic",
	"stage1":  "Stage 1",
	"stage2":  "Stage 2",
	"trainer": "Trainer",
	"energy":  "Energy",
}

const CARD_H_SEP_BASE := 10
var CARD_H_SEP        := CARD_H_SEP_BASE
const CARD_V_SEP_BASE := 10
var CARD_V_SEP        := CARD_V_SEP_BASE

## The "n / N" strip across the bottom of every card cell.
const COUNT_STRIP_H    := 30
const COUNT_STRIP_FONT := 17
const COLUMNS_BASE  := 8
var COLUMNS           := COLUMNS_BASE
const MAX_COPIES    := 4
const DECK_SIZE     := 60

# ─── DEBUG-ONLY DECK RULES ──────────────────────────────────────────────────
# While debug mode is on (DebugMode.is_enabled(), see Debug_Mode.gd) the deck
# builder drops the "exactly 60 cards" and "max 4 per name group" (and per-card
# ownership) save restrictions, so any deck can hold any number of any card —
# invaluable for building a one-card test deck to exercise a single attack.
# In a release build the normal rules always apply.
#
# This used to be a hardcoded `const TESTING_UNLIMITED_DECKS := true`, which
# meant a shipped build had no deck rules at all. The two places that read it
# now call DebugMode.is_enabled() directly: _get_max_for_card() and
# _deck_save_blocker().
#
# ISSUE #475: switched OFF - debugging has moved on, so even in debug mode a deck holds no more copies
# than the player owns (4 per name group) and only a legal 60-card deck saves. Set true to bring the
# unlimited test-deck builder back.
const DEBUG_UNLIMITED_DECKS := false
var _issue475_logged := false

# ─── Energy style data ──────────────────────────────────────────────────────
# Each style maps to 6 card IDs in a fixed order: grass, fire, water,
# lightning, psychic, fighting.  The order matters because each set has
# different numbering — we can't just loop through sequentially.

const ENERGY_TYPES := ["grass", "fire", "water", "lightning", "psychic", "fighting"]

# ISSUE #156: the style table lives in Game_State_Script now (GameState.ENERGY_STYLES) so the
# CHT.All_Energy_Styles cheat grants exactly the styles this screen offers. Referenced through the
# autoload rather than copied — two copies would drift the moment a style is added.


# ─── State ───────────────────────────────────────────────────────────────────

# Ordered array of dictionaries: [{set_id, set_name}, ...]
var set_list         : Array = []
# Indices into set_list that are unlocked — used for next/prev wrapping
var unlocked_indices : Array = []
# Current position in unlocked_indices (NOT set_list)
var current_unlock_pos : int = 0

# The player's current deck: card_id → count in deck
var deck_cards       : Dictionary = {}
var total_deck_count : int = 0

# The deck name currently loaded
var current_deck_name : String = ""
# Hard Mode's draft: Olly's intro sends the player here to build their first deck from
# the packs they just opened (GameState.draft_deck_return_scene). There is no way out
# but saving -- Cancel is gone -- and saving asks "happy to battle with this deck?"
# over the deck view before it returns to the map.
var _draft_mode : bool = false
const DRAFT_CONFIRM_TEXT := "Are you sure you're happy to battle with this deck?"

# ─── Card metadata cache ────────────────────────────────────────────────────
# Loaded from the set JSON files (e.g. res://Card_Set_Data/base1.json).
# Maps card_id → {name, supertype, subtypes} so we only parse each set once.
var _card_metadata_cache : Dictionary = {}

# Tracks how many copies of each "deck name group" are in the current deck.
# The grouping rules are:
#   - Pokémon: base name (stripping " δ" suffix) → shared 4-copy pool
#   - Pokémon ex: exact name → separate 4-copy pool
#   - Pokémon Star (★/*): ALL stars share a single 1-copy-total pool (key = "__star__")
#   - Trainers / Special Energy: exact name → 4-copy pool each
# Key = group name string, Value = count in deck
var deck_name_counts : Dictionary = {}

# Reference to the load-deck popup so we can free it later
var load_popup       : CanvasLayer = null
# ISSUE #155: ONE styled Yes/No confirm, shared by every destructive action on this screen —
# "Empty the entire deck?" and now "Delete <deck>?". It was a single-purpose popup for the empty
# button; a second hand-rolled copy for delete would have been the third in the codebase (the main
# menu's quit dialog is the same panel again), so it is a helper now. Layer 110 so it stacks ABOVE
# the load popup at 100 — the delete confirm is opened from inside that popup.
var confirm_popup   : CanvasLayer = null
var _confirm_action : Callable    = Callable()
var _confirm_cancel : Callable    = Callable()

# ISSUE #155 follow-up: the rename box. NOT the confirm popup above — that one is a Yes/No panel
# with no text field, and renaming needs typing. Also layer 110, opened from inside the load popup.
var rename_popup    : CanvasLayer = null
var _rename_edit    : LineEdit    = null

# Snapshot of deck_cards taken after a save or load — used to detect
# whether the player has made any changes.  If the current deck_cards
# matches this snapshot exactly, the save button stays disabled.
var _saved_deck_snapshot : Dictionary = {}
var _saved_deck_name     : String = ""

# The player's current energy style key (e.g. "ex13")
var current_energy_style : String = "Base1"

# Whether the energy style picker overlay is currently visible
var energy_picker_active : bool = false

# Reference to the energy picker Control so we can free it
var energy_picker_overlay : Control = null

# Whether the deck viewer overlay is currently open
var deck_viewer_active  : bool    = false
# The deck viewer overlay Control (always rebuilt on open; freed on close)
var deck_viewer_overlay : Control = null

# Editing inside the deck viewer: left click adds a copy, right click removes one,
# on the card images AND on the Contents rows. The card list is fixed when the viewer
# opens, so a card taken down to 0 keeps its row ("x0") and can be clicked back in.
var _viewer_grid         : GridContainer = null
var _viewer_ids          : Array = []          # unique card ids, viewer sort order
var _viewer_count_labels : Dictionary = {}     # card_id -> the row's "xN" Label
var _viewer_count_chip   : Control = null      # header "N cards" chip
var _viewer_building     : bool = false        # grid still filling in; clicks ignored
var _viewer_changed      : bool = false        # deck edited here; main grid redraws on close
var _viewer_owned_cache  : Dictionary = {}     # set_id -> {card_id: owned}

# Holds references to the 6 energy icon TextureRects from the scene tree,
# keyed by type name: "grass", "fire", "water", "lightning", "psychic", "fighting"
var energy_icons   : Dictionary = {}
# Matching count labels for each energy type
var energy_labels  : Dictionary = {}
# Tweens for the energy icon glow animation, keyed by type name
var energy_tweens  : Dictionary = {}

# Tracks which set is currently being loaded — used to abort a progressive
# load if the player switches sets before the previous one finishes
var _loading_set_id  : String = ""

# ISSUE #33: input-blocking loading overlay shown while a set's card grid builds (every set load,
# including switching sets). show() auto-replaces any existing overlay, so rapid set switches never
# stack two overlays.
var _loading_overlay : MenuLoadingOverlay = MenuLoadingOverlay.new()

# ─── Zoom state ──────────────────────────────────────────────────────────────

# Reference to the zoom overlay (CanvasLayer) so we can remove it on release
var zoom_overlay : CanvasLayer = null
# Whether we're currently in zoom mode
var is_zoomed : bool = false
# ISSUE #13: the preview tracks the mouse live for as long as the zoom key is held. While zoom_held
# is true, _process re-reads the hovered card every frame and re-renders the overlay whenever it
# changes, so the player can hold the key and slide the mouse across the grid to flick through cards
# — and hovering empty space correctly shows nothing. The old design snapshotted the card on
# key-down and cached it in last_zoomed_card, which meant a later press over nothing re-showed a
# stale card (possibly from a different set or menu entirely).
# The key is Shift (UIInput.is_zoom_start / is_zoom_end), not Space — Space is the accept key, and
# the same hold now works in a match, where it has to coexist with Space advancing the message box.
var zoom_held : bool = false
# The card the overlay is currently showing, so _process only rebuilds it when the hover changes
var zoomed_card : TextureRect = null
# ISSUE #102: the CardDetailPanel inside the overlay. Kept so a hover change can re-point the live
# panel at the new card rather than freeing and rebuilding the whole CanvasLayer (which flashed the
# bright UI underneath). The panel draws the card art AND every box of its data — see
# Scripts/Global_Scripts/Card_Detail_Panel.gd.
var detail_panel : CardDetailPanel = null

# RichTextLabel showing the per-set deck breakdown (created in _ready).

# Sidebar panels built in _build_chrome. _comp_rows maps a COMP_ORDER key to its
# { count, meter, name } nodes.
var _comp_rows              : Dictionary = {}
var _comp_panel             : Control = null
var _comp_heading           : Label = null
var _energy_panel_nodes     : Array = []
var _deck_count_chip_holder : Control = null
var _deck_count_chip        : Control = null

# The two chrome bars, kept so the deck viewer can put its own header and footer
# content into them rather than drawing a title UNDER them.
var _header : UIKit.ChromeBar = null
var _footer : UIKit.ChromeBar = null
# Everything the viewer added to those bars, torn down when it closes.
var _viewer_chrome : Array = []

# ─── Card search state ───────────────────────────────────────────────────────

# The search / filter screen. Alive but HIDDEN while its results are on display, so reopening it
# restores the filters that produced them; freed when the search is cleared. Use
# _search_screen_open() rather than a null check to ask whether it is actually on screen.
var search_overlay : CardSearchOverlay = null

# RESET on the filter screen drops the active search immediately, but defers the grid redraw until
# the screen closes — rebuilding underneath it would flash the shared loading overlay over the top.
# This marks that debt. See _on_search_reset().
var _search_grid_stale : bool = false

# True once a search has been run and the grid is showing results instead of a single set.
# While true the set name and the < > set-switch buttons stay hidden.
var search_active : bool = false
## ISSUE #306: "Clear filter", left of "Search & filter" - only shown while results are.
var _clear_filter_btn : Button = null
const CLEAR_FILTER_BTN_W := 220.0   # TWEAKABLE

# The matched cards, as the same {card_id, owned} dictionaries the per-set grid is built from
var search_results : Array = []

# Which set's cards are currently being progressively added to the grid in search mode — the
# same abort guard _display_current_set uses, so clearing a search mid-load stops the old build
var _search_load_token : int = 0

# Every grid on this screen (set grid, search results, deck viewer, energy picker) is paced
# by SceneCache's frame budget (SceneCache.GRID_BUILD_BUDGET_MS) rather than one card per
# frame, which made a 160-card set take ~2.7 s to appear even with every image in memory.

# Search results whose images start loading the instant a search runs (about a screenful);
# the rest are queued in SceneCache and started a few per frame. TWEAKABLE.
const SEARCH_PREWARM_NOW := 60

# ─── Node references ─────────────────────────────────────────────────────────

@onready var grid             : GridContainer = $deck_grid_container
@onready var save_btn         : Button        = $deck_save_button
@onready var cancel_btn       : Button        = $deck_cancel_button
@onready var empty_btn        : Button        = $empty_deck_button
@onready var load_btn         : Button        = $load_deck_button
@onready var next_btn         : Button        = $next_set
@onready var prev_btn         : Button        = $previous_set
@onready var set_label        : Label         = $set_name_label
@onready var deck_name_edit   : LineEdit      = $deck_name
@onready var deck_count_label : Label         = $deck_count_label

# Debug mode only (built in code, null otherwise): save/load straight to Opponent_Deck_Data.
var _save_opp_btn : Button = null
var _load_opp_btn : Button = null
var _load_theme_btn : Button = null

# Energy icon TextureRects in the scene — these show the current style's images
@onready var grass_energy_icon     : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/grass_energy_icon
@onready var fire_energy_icon      : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/fire_energy_icon
@onready var water_energy_icon     : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/water_energy_icon
@onready var lightning_energy_icon : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/lightning_energy_icon
@onready var psychic_energy_icon   : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/psychic_energy_icon
@onready var fighting_energy_icon  : TextureRect = $"ENERGY SECTION"/"ENERGY ICONS"/fighting_energy_icon

# Count labels overlaid on top of each energy icon
@onready var grass_energy_count     : Label = $"ENERGY SECTION"/"ENERGY LABELS"/grass_energy_count_label
@onready var fire_energy_count      : Label = $"ENERGY SECTION"/"ENERGY LABELS"/fire_energy_count_label
@onready var water_energy_count     : Label = $"ENERGY SECTION"/"ENERGY LABELS"/water_energy_count_label
@onready var lightning_energy_count : Label = $"ENERGY SECTION"/"ENERGY LABELS"/lightning_energy_count_label
@onready var psychic_energy_count   : Label = $"ENERGY SECTION"/"ENERGY LABELS"/psychic_energy_count_label
@onready var fighting_energy_count  : Label = $"ENERGY SECTION"/"ENERGY LABELS"/fighting_energy_count_label

# The button that opens the energy style picker overlay
@onready var change_energy_btn : Button = $"ENERGY SECTION"/change_energy_style_button
## True once the player owns more than the Base Set energy style (e.g. the CHT.All_Energy_Styles cheat).
var _energy_style_btn_shown := false
# The button that opens the deck viewer overlay
@onready var view_deck_btn     : Button = $view_deck_button
# Opens the card search screen — always reads "SEARCH", and reopens with the previous filters
# still set when pressed while results are on display
@onready var search_btn        : Button = $search_button

# ISSUE #150: what the set-name label reads while a search is on screen. The label used to be
# hidden outright alongside the < > set-switch buttons; it now stays up carrying this banner, so
# the player can see at a glance why the grid is not showing a single set. The BUTTONS stay hidden
# — there is no set to step through in results mode.
const SEARCH_MODE_LABEL := "SEARCH MODE ACTIVE"

# ISSUE #143: the deck screen and the search screen use DIFFERENT backdrops.
#   browsing  -> background_scroller + top_and_right_border   (the ~300px right-hand card banner)
#   filtering -> filter_background   + filter_border          (full width, no right banner)
# The filter pair is authored hidden in the scene; _set_filter_chrome() is the ONLY thing that
# swaps between them, so the two can never both be up. Losing the right banner is what frees the
# ~460px the filter rows now spread into — see CardSearchOverlay's geometry block (ISSUE #144).
@onready var background_scroller  : TextureRect = $BACKGROUND/background_scroller
@onready var top_and_right_border : TextureRect = $BACKGROUND/top_and_right_border
@onready var filter_background    : TextureRect = $BACKGROUND/filter_background
@onready var filter_border        : TextureRect = $BACKGROUND/filter_border

# ─── Lifecycle ───────────────────────────────────────────────────────────────

## 2026-11-12 (user): the controls help panel (MenuHelp), Caps Lock / pad left stick in.
## DOCUMENTATION, NOT BINDINGS - change a binding and its line here (and in Controls_Screen) by hand.
const HELP_TITLE := "Deck Builder Controls"
const HELP_FLAG := "help_deck_builder_seen"
const HELP_ROWS_KM := [
	["Left click", "Add a copy of a card to your deck"],
	["Right click", "Remove a copy of a card from your deck"],
	["Shift", "Card detail view (hold over a card)"],
	["Wheel", "Scroll the cards"],
	["PgUp|PgDn", "Previous / next card set"],
	["F", "Search & filter"],
	["V", "View your deck"],
	["L", "Load a deck"],
	["Arrows", "Move the cursor"],
	["Space|Enter", "Add a copy (cursor)"],
	["X|Delete", "Remove a copy (cursor)"],
	["Q", "Jump to Save"],
	["Esc|Backspace", "Back, close"],
	["Caps Lock", "Show / hide this help"],
]
const HELP_ROWS_PAD := [
	["lstick|dpad", "Move the cursor"],
	["a", "Add a copy of a card to your deck"],
	["x", "Remove a copy of a card from your deck"],
	["lb", "Card detail view (hold)"],
	["lt|rt", "Previous / next card set"],
	["view", "Search & filter"],
	["rb", "View your deck"],
	["r3", "Load a deck"],
	["y", "Jump to Save"],
	["menu", "Jump to Save, again: save"],
	["b", "Back, close"],
	["l3", "Show / hide this help"],
]


func _ready() -> void:
	# The first time the player opens this screen themselves (never during Olly's walkthrough,
	# which first_time() checks for), the help panel opens on its own.
	MenuHelp.first_time(self, HELP_FLAG, func():
		MenuHelp.open_controls(self, HELP_TITLE, HELP_ROWS_KM, HELP_ROWS_PAD, true))
	# Shortcuts (UIKit.set_shortcut): F / pad Back = Search & Filter, V / pad RB = View Deck,
	# L / pad R3 = Load Deck. Save stays on Start / Y / Q, sets on LT / RT / PgUp / PgDn.
	UIKit.set_shortcut(search_btn, UIInput.MENU_PAD_ALT, [KEY_F])
	UIKit.set_shortcut(view_deck_btn, UIInput.MENU_PAD_VIEW, [KEY_V])
	UIKit.set_shortcut(load_btn, UIInput.MENU_PAD_LOAD, [KEY_L])
	# Start background music — loops until scene changes. Hard Mode's draft build uses the
	# normal track too; the draft music is only for its pack opening.
	SoundManagerScript.play_bgm(SoundManagerScript.menu_bgm(), true)
	SoundManagerScript.fade_bgm(1.0, 0.0)
	
	# Load data sources
	_load_set_dictionary()
	var last_set_id := _load_player_data()    # returns last_set_loaded string
	if GameState.draft_deck_return_scene != "":
		# A blank deck with no name: the player has never had one.
		_draft_mode = true
		current_deck_name = ""
		deck_name_edit.text = ""
	_build_unlocked_indices()
	_find_starting_set(last_set_id)

	# Wire up button signals
	save_btn.pressed.connect(_on_save_pressed)
	cancel_btn.pressed.connect(_on_cancel_pressed)
	empty_btn.pressed.connect(_on_empty_deck_pressed)
	load_btn.pressed.connect(_on_load_deck_pressed)
	next_btn.pressed.connect(_on_next_set)
	prev_btn.pressed.connect(_on_prev_set)
	change_energy_btn.pressed.connect(_on_change_energy_style_pressed)
	view_deck_btn.pressed.connect(_on_view_deck_pressed)
	search_btn.pressed.connect(_on_search_pressed)

	# Limit deck name to 20 characters — LineEdit.max_length natively
	# blocks further typing once the limit is reached
	deck_name_edit.max_length = 25
	
	# Re-evaluate save button whenever the name is typed or cleared
	deck_name_edit.text_changed.connect(_on_deck_name_changed)
	# Typed through the on-screen keyboard: click it, or put the menu cursor on it and
	# press Space / Enter / pad A. Done just closes it - Save is still its own button.
	OnScreenKeyboard.attach(deck_name_edit, {"title": "Deck name", "submit": false})

	# Wrap the grid in a scroll container so large sets can scroll
	# -- Energy icon setup --
	# Build the convenience dictionaries that map type name -> node.
	# This lets the rest of the code work with energy types by string
	# name ("grass", "fire", etc.) instead of individual variable names.
	energy_icons = {
		"grass": grass_energy_icon, "fire": fire_energy_icon,
		"water": water_energy_icon, "lightning": lightning_energy_icon,
		"psychic": psychic_energy_icon, "fighting": fighting_energy_icon,
	}
	energy_labels = {
		"grass": grass_energy_count, "fire": fire_energy_count,
		"water": water_energy_count, "lightning": lightning_energy_count,
		"psychic": psychic_energy_count, "fighting": fighting_energy_count,
	}

	_compute_layout()
	_build_chrome()
	_wrap_grid_in_scroll_container()
	_pin_sidebar()
	UIKit.on_screen_resized(_on_screen_resized)
	if _draft_mode:
		# Save, alone and centred on the footer, is the only way off this screen.
		cancel_btn.visible = false

	# Load the player's current deck
	_load_deck(current_deck_name)


	# Load the saved energy style from player_data.json and update the icons
	_load_energy_style()
	_update_energy_icons()

	# Wire up click handling on each energy icon.  gui_input is the signal
	# Godot fires on any Control when the mouse interacts with it.
	# We set mouse_filter to STOP so the icon consumes the click rather
	# than letting it pass through to nodes behind it.
	for energy_type in ENERGY_TYPES:
		var icon : TextureRect = energy_icons[energy_type]
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.gui_input.connect(_on_energy_icon_gui_input.bind(energy_type))
		UIKit.make_nav_tile(icon, true, true)   # A / Space adds one, pad X / X / Delete removes one

	# Refresh energy icon labels and animations from deck state
	_refresh_energy_icons_from_deck()

	# Initial UI state — snapshot the deck so dirty-tracking starts clean
	_snapshot_deck_state()
	_update_deck_count_label()
	_refresh_save_button()
	_update_composition_panel()

	# Display the starting set
	await get_tree().process_frame
	_display_current_set()


## Swaps the old bordered chrome for the Spectrum Night bars and rearranges this
## screen's furniture into them.
##
## The deck builder already had the layout the design asks for — card grid left,
## a tall sidebar right — so this is a chrome swap plus one move: Save and Cancel
## come OUT of the sidebar and onto the slim footer, which is what frees the
## sidebar's bottom for the deck tools.
# ── ANY SCREEN SHAPE ─────────────────────────────────────────
# The sidebar (energies, composition, count pill, the deck tools, the deck viewer's
# contents list) keeps its size and stays pinned to the RIGHT edge, the tools to the
# bottom-right corner. The card grid takes everything to the left of it: the cards
# grow with UIKit.item_scale() and as many columns fit as the width holds.

## Sets the screen-dependent geometry from the live canvas. Runs before the build.
func _compute_layout() -> void:
	SIDE_X = UIKit.screen_w() - (UIKit.SCREEN_W - SIDE_X_BASE)
	VIEWER_LIST_X = SIDE_X
	ENERGY_COL_X = []
	for dx in ENERGY_COL_DX:
		ENERGY_COL_X.append(SIDE_X + float(dx))
	TOOL_STACK_BOT = UIKit.content_bottom() - TOOL_STACK_GAP
	GRID_W = SIDE_X - (SIDE_X_BASE - GRID_W_BASE)
	var fit := UIKit.fit_grid(Vector2(GRID_W, UIKit.content_h()), CARD_SIZE_BASE,
		Vector2(CARD_H_SEP_BASE, CARD_V_SEP_BASE))
	CARD_SIZE = (fit["cell"] as Vector2).floor()
	COLUMNS = int(fit["columns"])
	CARD_H_SEP = int(floor((fit["gap"] as Vector2).x))
	CARD_V_SEP = int(round((fit["gap"] as Vector2).y))
	print("SCREEN LAYOUT: deck builder ", COLUMNS, " columns of ", CARD_SIZE,
		" (item scale ", snappedf(UIKit.item_scale(), 0.01), "), sidebar at x ", SIDE_X)


## Everything built in the sidebar band follows the right edge on a live resize
## (UIKit.follow_screen); the deck tools follow the bottom-right corner.
func _pin_sidebar() -> void:
	var tools: Array = [view_deck_btn, load_btn, empty_btn, _load_opp_btn, _load_theme_btn, change_energy_btn]
	for child in get_children():
		if child is Control and (child as Control).position.x >= SIDE_X - 2.0:
			UIKit.follow_screen(child as Control,
				Vector2(1.0, 1.0) if child in tools else Vector2(1.0, 0.0))


## A live resize: the sidebar moves itself (follow_screen); the grid takes the new
## width and its cards are rebuilt at the new size.
func _on_screen_resized() -> void:
	_compute_layout()
	var scroll := grid.get_parent() as ScrollContainer
	if scroll != null:
		scroll.position = Vector2(GRID_X, UIKit.CONTENT_TOP + GRID_INSET_Y)
		scroll.size = Vector2(GRID_W, UIKit.content_h() - GRID_INSET_Y * 2.0)
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", CARD_H_SEP)
	grid.add_theme_constant_override("v_separation", CARD_V_SEP)
	_refresh_card_grid()


func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, "")
	_header = bars["header"]
	_footer = bars["footer"]

	# -- Header left: deck name field, rename hint, then the count chip --
	var name_holder: Control = bars["header"].left

	# ISSUE #188: a "Name:" label to the LEFT of the field. The slot is an
	# HBoxContainer, so adding the label first is what shifts the field right.
	var name_tag := Label.new()
	UIKit.set_label(name_tag, "small_label", "Name:", "chrome_fg")
	name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_holder.add_child(name_tag)

	deck_name_edit.get_parent().remove_child(deck_name_edit)
	deck_name_edit.set_anchors_preset(Control.PRESET_TOP_LEFT)
	deck_name_edit.offset_left = 0.0
	deck_name_edit.offset_top = 0.0
	deck_name_edit.offset_right = 0.0
	deck_name_edit.offset_bottom = 0.0
	deck_name_edit.custom_minimum_size = Vector2(DECK_NAME_W, DECK_NAME_H)
	deck_name_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_name_edit.theme = null
	# White, not the inherited muted field colour - the deck name is the loudest
	# thing in the header after the set.
	deck_name_edit.add_theme_color_override("font_color", UITheme.col("field_fg"))
	deck_name_edit.add_theme_font_override("font", UITheme.font("name"))
	deck_name_edit.add_theme_font_size_override("font_size", DECK_NAME_FONT)
	name_holder.add_child(deck_name_edit)

	# ISSUE #188: the count pill is a SIDEBAR element now — see _build_count_pill,
	# called from _build_composition_panel so it lands under that box.
	deck_count_label.visible = false

	# -- Header centre: the set stepper --
	UIKit.adopt_button(prev_btn, bars["header"].centre, "neutral", false)   # ISSUE #292
	UIKit.adopt_label(set_label, bars["header"].centre)
	UIKit.adopt_button(next_btn, bars["header"].centre, "neutral", false)   # ISSUE #292
	prev_btn.text = "<"
	next_btn.text = ">"
	for arrow in [prev_btn, next_btn]:
		# ISSUE #184: bigger, bolder glyph in a slightly taller button.
		arrow.custom_minimum_size = Vector2(STEPPER_ARROW_W, STEPPER_ARROW_H)
		arrow.add_theme_font_size_override("font_size", STEPPER_ARROW_FONT)
		arrow.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_UI_BOLD))
	set_label.custom_minimum_size.x = STEPPER_NAME_W

	# -- Header right: search & filter --
	# ISSUE #306: a one-press way out of a search, sitting just left of the
	# button that opened it. Hidden whenever no search is showing.
	_clear_filter_btn = Button.new()
	_clear_filter_btn.text = "Clear filter"
	UIKit.adopt_button(_clear_filter_btn, bars["header"].right, "neutral", false)   # ISSUE #292
	_clear_filter_btn.custom_minimum_size.x = CLEAR_FILTER_BTN_W
	_clear_filter_btn.pressed.connect(_on_clear_filter_pressed)
	_clear_filter_btn.visible = false
	UIKit.adopt_button(search_btn, bars["header"].right, "neutral", false)   # ISSUE #292
	search_btn.custom_minimum_size.x = SEARCH_BTN_W
	# The scene bakes a literal newline into this label ("SEARCH &\nFILTER"), which
	# is what made the button two lines tall and burst the header. Set it fresh.
	search_btn.text = "Search & filter"
	UIKit.style_button(search_btn, "neutral")   # ISSUE #292

	# -- Footer: Cancel then Save --
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")   # ISSUE #292: Cancel is the negative colour
	UIKit.adopt_button(save_btn, bars["footer"].centre, "primary")
	if DebugMode.is_enabled():
		_save_opp_btn = Button.new()
		_save_opp_btn.text = "Save as opponent deck"
		UIKit.adopt_button(_save_opp_btn, bars["footer"].centre, "neutral")
		_save_opp_btn.pressed.connect(_on_save_as_opponent_pressed)

	# -- Sidebar --
	_build_energy_panel()
	_build_composition_panel()

	# The three deck tools, bottom-aligned under the composition box.
	var tools: Array = [view_deck_btn, load_btn, empty_btn]
	if DebugMode.is_enabled():
		_load_opp_btn = Button.new()
		_load_opp_btn.text = "Load opponent deck"
		add_child(_load_opp_btn)
		_load_opp_btn.pressed.connect(_on_load_deck_pressed.bind(true))
		tools.insert(1, _load_opp_btn)
		_load_theme_btn = Button.new()
		_load_theme_btn.text = "Load theme deck"
		add_child(_load_theme_btn)
		_load_theme_btn.pressed.connect(_on_load_deck_pressed.bind(false, true))
		tools.insert(2, _load_theme_btn)
	# Energy styles: the button only appears once the player owns a style beyond the Base Set floor -
	# today that means the CHT.All_Energy_Styles cheat (user, 2026-11-16), later whatever grants
	# them in play. It joins the top of the tool stack, restyled like the rest.
	_energy_style_btn_shown = GameState.get_energy_styles().size() > 1
	if _energy_style_btn_shown:
		# REPARENT FIRST, like the energy icons: "ENERGY SECTION" is parked at (-2, -232), so
		# sidebar offsets set on its child would land above the screen.
		if change_energy_btn.get_parent() != self:
			change_energy_btn.get_parent().remove_child(change_energy_btn)
			add_child(change_energy_btn)
		change_energy_btn.text = "Energy style"
		tools.insert(0, change_energy_btn)
	# The stack must stay below the deck-count pill under the composition box. Four tools (debug mode,
	# or the Energy style button) used to just fit; five did not, so the buttons share the room left.
	var stack_top_min: float = COUNT_PILL_Y + COUNT_PILL_H + TOOL_BTN_GAP
	var n_tools: float = float(tools.size())
	var btn_h: float = minf(TOOL_BTN_H, floorf((TOOL_STACK_BOT - stack_top_min - TOOL_BTN_GAP * (n_tools - 1.0)) / n_tools))
	for i in tools.size():
		var b: Button = tools[i]
		b.theme = null
		# ISSUE #186: the scene left a font_size override on "View deck" only, so
		# it drew larger than Load and Empty sitting under it. Drop every override
		# here and let the button role decide.
		b.remove_theme_font_size_override("font_size")
		b.remove_theme_font_override("font")
		# Emptying the deck throws work away - the only destructive act here.
		UIKit.style_button(b, "danger" if b == empty_btn else "neutral")   # ISSUE #292
		var bottom: float = TOOL_STACK_BOT - float(tools.size() - 1 - i) * (btn_h + TOOL_BTN_GAP)
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.offset_left = SIDE_X
		b.offset_right = SIDE_X + SIDE_W
		b.offset_top = bottom - btn_h
		b.offset_bottom = bottom

	# Without an extra style the picker has nothing to offer, so the entry point stays HIDDEN (not
	# deleted - the picker behind it is finished and works). _set_ui_visibility only toggles it when
	# _energy_style_btn_shown, so closing the deck viewer can't bring back the old hidden button.
	change_energy_btn.visible = _energy_style_btn_shown

	grid.position = Vector2(GRID_X, UIKit.CONTENT_TOP + GRID_INSET_Y)
	grid.size = Vector2(GRID_W, UIKit.content_h() - GRID_INSET_Y * 2.0)


## The "energies in deck" box. Keeps the real energy card art the screen has
## always used - the mockup's flat colour tiles lose which STYLE of energy the
## deck is built from - and just puts it in a panel with a heading.
func _build_energy_panel() -> void:
	var panel := UIKit.make_panel()
	panel.position = Vector2(SIDE_X, ENERGY_PANEL_Y)
	panel.size = Vector2(SIDE_W, ENERGY_PANEL_H)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)

	var heading := Label.new()
	# ISSUE #189: +20% on the panel headings. ISSUE #190: headings are centred.
	UIKit.set_label(heading, "small_label", "Energies in deck", "field_mute",
		SIDE_HEADING_FONT)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.position = Vector2(SIDE_X + SIDE_PAD, ENERGY_PANEL_Y + SIDE_PAD)
	heading.size = Vector2(SIDE_W - SIDE_PAD * 2.0, 22.0)
	add_child(heading)
	_energy_panel_nodes = [panel, heading]

	# The icons and their counts are scene nodes; only their geometry moves, and
	# they must stay ABOVE the panel, so the panel is added first.
	for i in ENERGY_TYPES.size():
		var t: String = ENERGY_TYPES[i]
		var icon: TextureRect = energy_icons[t]
		var lbl: Label = energy_labels[t]
		var x: float = ENERGY_COL_X[i % 3]
		var y: float = ENERGY_ROW_Y[i / 3]
		# REPARENT FIRST. Both nodes hang off "ENERGY SECTION", a Control the scene
		# parks at (-2, -232); an absolute position set on a child of that lands
		# 232px above the screen. Moving them to the root makes the sidebar
		# coordinates mean what they say.
		for n in [icon, lbl]:
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			add_child(n)
		icon.position = Vector2(x, y)
		icon.size = ENERGY_ICON
		icon.custom_minimum_size = ENERGY_ICON
		lbl.theme = null
		UIKit.style_label(lbl, "title", "field_fg")
		# The count sits ON the card art, which runs from near-white to bright
		# yellow, so plain white digits disappeared into it. An outline is the one
		# place on this screen that earns one back — style_label strips the
		# Kenney-era outlines precisely because they were decoration, and this is
		# not: without it the number is unreadable on three of the six energies.
		lbl.add_theme_constant_override("outline_size", ENERGY_COUNT_OUTLINE)
		lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		lbl.position = Vector2(x, y + ENERGY_ICON.y * 0.22)
		lbl.size = Vector2(ENERGY_ICON.x, ENERGY_ICON.y * 0.4)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## The composition box: how the sixty cards break down by kind.
##
## REPLACES the old per-SET colour breakdown ("Base 7 7 16 / Fossil 2"), which
## answered a question nobody asks while building - which sets the cards came
## from - and answered it in nine hard-to-read colours. What matters while
## building is whether the deck has enough Basics to open with.
func _build_composition_panel() -> void:
	var panel := UIKit.make_panel()
	panel.position = Vector2(SIDE_X, COMP_PANEL_Y)
	panel.size = Vector2(SIDE_W, COMP_PANEL_H)
	panel.custom_minimum_size = panel.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	_comp_panel = panel

	var heading := Label.new()
	# ISSUE #189 / #189: +20% and centred, matching the energies panel above it.
	UIKit.set_label(heading, "small_label", "Composition", "field_mute",
		SIDE_HEADING_FONT)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_comp_heading = heading
	heading.position = Vector2(SIDE_X + SIDE_PAD, COMP_PANEL_Y + SIDE_PAD)
	heading.size = Vector2(SIDE_W - SIDE_PAD * 2.0, 22.0)
	add_child(heading)

	_comp_rows.clear()
	var y: float = COMP_PANEL_Y + SIDE_PAD + 28.0
	for key in COMP_ORDER:
		var name_lbl := Label.new()
		# ISSUE #189: +20% on the category names too.
		UIKit.set_label(name_lbl, "small_label", String(COMP_LABEL[key]), "field_fg",
			COMP_ROW_FONT)
		name_lbl.position = Vector2(SIDE_X + SIDE_PAD, y)
		name_lbl.size = Vector2(SIDE_W - SIDE_PAD * 2.0 - 44.0, 18.0)
		add_child(name_lbl)

		var count_lbl := Label.new()
		UIKit.set_label(count_lbl, "hp", "0", "accent")
		count_lbl.position = Vector2(SIDE_X + SIDE_W - SIDE_PAD - 44.0, y - 3.0)
		count_lbl.size = Vector2(44.0, 20.0)
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(count_lbl)

		# The meter is rebuilt on every refresh rather than resized, because
		# UIKit.make_meter bakes its fill width at construction time.
		var meter_holder := Control.new()
		meter_holder.position = Vector2(SIDE_X + SIDE_PAD, y + 21.0)
		meter_holder.size = Vector2(SIDE_W - SIDE_PAD * 2.0, COMP_METER_H)
		meter_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(meter_holder)

		_comp_rows[key] = { "count": count_lbl, "meter": meter_holder, "name": name_lbl }
		y += COMP_ROW_H

	_build_count_pill()


## ISSUE #188: the deck-total pill, directly under the composition box and the
## same width as it. It used to be a chip in the header beside the deck name,
## where it competed with the set stepper for the eye.
##
## The holder is a plain Control the chip is centred in, so _refresh_deck_count_chip
## can free and rebuild the chip without disturbing the layout.
func _build_count_pill() -> void:
	var holder := Control.new()
	holder.position = Vector2(SIDE_X, COUNT_PILL_Y)
	holder.size = Vector2(SIDE_W, COUNT_PILL_H)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_deck_count_chip_holder = holder
	_refresh_deck_count_chip()


## Recomputes the composition box from the current deck.
func _update_composition_panel() -> void:
	if _comp_rows.is_empty():
		return
	var counts := _deck_composition()
	var meter_w: float = SIDE_W - SIDE_PAD * 2.0
	for key in COMP_ORDER:
		var row: Dictionary = _comp_rows[key]
		var n: int = int(counts.get(key, 0))
		(row["count"] as Label).text = str(n)
		var holder: Control = row["meter"]
		for c in holder.get_children():
			c.queue_free()
		# Measured against the DECK SIZE, not against the largest row: the player
		# is judging "how much of my sixty is this", not comparing bars.
		holder.add_child(UIKit.make_meter(float(n), float(DECK_SIZE), meter_w))


## Splits the deck into Basic / Stage 1 / Stage 2 / Trainer / Energy.
## Baby Pokemon fold into Basic - they are Basics for deck-building purposes.
func _deck_composition() -> Dictionary:
	var out := { "basic": 0, "stage1": 0, "stage2": 0, "trainer": 0, "energy": 0 }
	for card_id in deck_cards:
		var n: int = deck_cards[card_id]
		var meta = _get_card_meta(card_id)
		if meta == null:
			continue
		var supertype := String(meta.get("supertype", ""))
		if supertype == "Trainer":
			out["trainer"] += n
			continue
		if supertype == "Energy":
			out["energy"] += n
			continue
		var subs: Array = meta.get("subtypes", [])
		if "Stage 2" in subs:
			out["stage2"] += n
		elif "Stage 1" in subs:
			out["stage1"] += n
		else:
			out["basic"] += n
	return out


## Rebuilds the deck-count chip in the header.
func _refresh_deck_count_chip() -> void:
	if _deck_count_chip_holder == null or not is_instance_valid(_deck_count_chip_holder):
		return
	if _deck_count_chip != null and is_instance_valid(_deck_count_chip):
		_deck_count_chip.queue_free()
	_deck_count_chip = UIKit.make_chip(
		"%d / %d" % [total_deck_count, DECK_SIZE], "on_field")
	# ISSUE #188: the pill spans the sidebar so it lines up with the composition
	# box above it rather than shrinking to its digits.
	_deck_count_chip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_deck_count_chip.offset_left = 0.0
	_deck_count_chip.offset_top = 0.0
	_deck_count_chip.offset_right = 0.0
	_deck_count_chip.offset_bottom = 0.0
	_deck_count_chip_holder.add_child(_deck_count_chip)



# ─── Data loading ────────────────────────────────────────────────────────────

## Reads set_dictionary.json into set_list.
## Each entry is {set_id: "base1", set_name: "Base"}.
func _load_set_dictionary() -> void:
	var file := FileAccess.open(SET_DICT_PATH, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot open " + SET_DICT_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if data is Dictionary and data.has("set_list"):
		set_list = data["set_list"]


## Reads player_data.json — returns the last_set_loaded value.
## Also stores the current deck name.
func _load_player_data() -> String:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot open " + PLAYER_DATA_PATH)
		return "base1"
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if not data is Dictionary:
		return "base1"

	current_deck_name = data.get("deck", "")
	deck_name_edit.text = current_deck_name

	return data.get("last_set_loaded", "base1")


## Builds unlocked_indices — an array of indices into set_list whose
## set is unlocked.  Sets are always unlocked in order, so we scan
## until we hit the first locked set then stop.
func _build_unlocked_indices() -> void:
	unlocked_indices.clear()
	for i in range(set_list.size()):
		var set_id : String = set_list[i]["set_id"]
		if GameState.is_set_unlocked(set_id):   # the one global check (GameState)
			unlocked_indices.append(i)
	_update_set_nav_buttons()


func _update_set_nav_buttons() -> void:
	var enabled := unlocked_indices.size() > 1
	next_btn.disabled = !enabled
	prev_btn.disabled = !enabled
	var grey_sb := StyleBoxFlat.new()
	grey_sb.bg_color = Color(0.67, 0.67, 0.67, 1.0)
	grey_sb.set_corner_radius_all(UITheme.mi("btn_radius"))   # ISSUE #185
	grey_sb.anti_aliasing = true
	grey_sb.content_margin_left   = 8.0
	grey_sb.content_margin_right  = 8.0
	grey_sb.content_margin_top    = 6.0
	grey_sb.content_margin_bottom = 6.0
	for btn: Button in [next_btn, prev_btn]:
		btn.add_theme_stylebox_override("disabled", grey_sb)
		btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.35, 0.35, 1.0))


## Finds the position in unlocked_indices that matches the given set_id.
## Falls back to position 0 if not found.
func _find_starting_set(set_id: String) -> void:
	for i in range(unlocked_indices.size()):
		var idx = unlocked_indices[i]
		if set_list[idx]["set_id"] == set_id:
			current_unlock_pos = i
			return
	current_unlock_pos = 0


## Loads a deck file from the playerdecks folder.
## Populates deck_cards dictionary and total_deck_count.
func _load_deck(deck_name: String, folder: String = PLAYER_DECKS_FOLDER) -> void:
	deck_cards.clear()
	total_deck_count = 0

	if deck_name == "":
		return

	var path := folder + deck_name + ".json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot open deck " + path)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if not data is Array:
		return

	for entry in data:
		if entry is Dictionary and entry.has("id") and entry.has("count"):
			var card_id : String = entry["id"]
			var count   : int    = int(entry["count"])
			deck_cards[card_id] = count
			total_deck_count += count

	# Build the name-group tracking from the loaded deck
	_rebuild_deck_name_counts()


## COLLECTION PROGRESS: a small chip right of the set stepper — distinct cards owned in
## the set on show / cards in the set. Hovering it gives the total across every set
## (worked out once per visit: the collection can't change on this screen).
var _collection_chip: PanelContainer = null
var _collection_overall: String = ""

func _refresh_collection_chip(owned_cards: Array) -> void:
	if set_label == null or set_label.get_parent() == null:
		return
	if _collection_chip != null and is_instance_valid(_collection_chip):
		_collection_chip.queue_free()
	var have := 0
	for card_data in owned_cards:
		if int(card_data.get("owned", 0)) > 0:
			have += 1
	if _collection_overall == "":
		var all_have := 0
		var all_total := 0
		for entry in set_list:
			if not FileAccess.file_exists(OWNED_CARDS_FOLDER + String(entry["set_id"]) + "_player_owned_cards.json"):
				continue
			for card_data in _load_owned_cards_for_set(String(entry["set_id"])):
				all_total += 1
				if int(card_data.get("owned", 0)) > 0:
					all_have += 1
		_collection_overall = "Whole collection: %d / %d" % [all_have, all_total]
	_collection_chip = UIKit.make_chip("%d / %d" % [have, owned_cards.size()], "on_chrome")
	_collection_chip.tooltip_text = "Cards collected in this set\n" + _collection_overall
	_collection_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	set_label.get_parent().add_child(_collection_chip)


## Loads the player_owned_cards JSON for a given set_id.
## Returns the "owned_cards" array, or an empty array on failure.
func _load_owned_cards_for_set(set_id: String) -> Array:
	var path := OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot open " + path)
		return []
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if data is Dictionary and data.has("owned_cards"):
		var cards: Array = data["owned_cards"]
		# ISSUE #350: the intro walkthrough draws the bonus pack's cards as not-yet-owned, then
		# flies them in. _owned_override holds how many of each to hold back.
		if not _owned_override.is_empty():
			# ISSUE #466: "__all__" holds back EVERY owned card (the walkthrough flies the whole set in).
			var hold_all: bool = _owned_override.has("__all__")
			for c in cards:
				var cid := String(c.get("card_id", ""))
				if hold_all:
					if int(c.get("owned", 0)) > 0:
						_walk_held[cid] = int(c.get("owned", 0))
					c["owned"] = 0
				elif _owned_override.has(cid):
					c["owned"] = maxi(0, int(c.get("owned", 0)) - int(_owned_override[cid]))
		return cards
	return []


# ─── Card metadata & name-based copy limits ─────────────────────────────────

const CARD_IMAGES_FOLDER := "res://Card_Set_Data/"

## Loads the set's JSON metadata file (e.g. res://Card_Set_Data/base1.json)
## and caches every card's name/supertype/subtypes.  Only loads each set once.
func _ensure_set_metadata_loaded(set_id: String) -> void:
	# If we've already loaded this set, skip
	if _card_metadata_cache.has(set_id + "-loaded"):
		return

	var path := CARD_IMAGES_FOLDER + set_id + ".json"
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot open card metadata " + path)
		_card_metadata_cache[set_id + "-loaded"] = true
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if data is Array:
		for card in data:
			var cid : String = card.get("id", "")
			if cid != "":
				# ISSUE #142: the ability list is boiled down to two booleans here rather than
				# cached whole — the search only ever asks "does it have one", and keeping 3,340
				# full ability arrays in memory for that would be wasteful. Matched on a lowercased
				# SUBSTRING because the type strings carry an accent ("Poké-Body") and the older
				# Base-through-Neo wording is "Pokémon Power", which belongs with Power not Body.
				var has_power := false
				var has_body  := false
				for ability in card.get("abilities", []):
					var atype := str(ability.get("type", "")).to_lower()
					if "body" in atype:
						has_body = true
					elif "power" in atype:
						has_power = true
				_card_metadata_cache[cid] = {
					"name": card.get("name", ""),
					"supertype": card.get("supertype", ""),
					"subtypes": card.get("subtypes", []),
					"types": card.get("types", []),
					"evolvesFrom": card.get("evolvesFrom", ""),
					"rarity": card.get("rarity", ""),
					"artist": card.get("artist", ""),   # ISSUE #145
					"has_power": has_power,             # ISSUE #142
					"has_body": has_body,               # ISSUE #142
				}

	_card_metadata_cache[set_id + "-loaded"] = true


## Returns the cached metadata dict for a card_id, or null if not found.
## Automatically loads the set's metadata if it hasn't been loaded yet.
func _get_card_meta(card_id: String) -> Variant:
	if _card_metadata_cache.has(card_id):
		return _card_metadata_cache[card_id]

	# Try loading the set
	var card_set := card_id.split("-")[0]
	_ensure_set_metadata_loaded(card_set)

	if _card_metadata_cache.has(card_id):
		return _card_metadata_cache[card_id]
	return null


## Returns the "name group key" for a card — this is the string used to
## track how many copies of a name are in the deck.
##
## Rules:
##   - Pokémon with "ex" in subtypes → exact card name (separate pool)
##   - Pokémon with star/★ in name  → "__star__" (all stars share 1 slot)
##   - Pokémon with "Delta Species" in subtypes → base name without " δ"
##     (shares pool with the non-delta version)
##   - All other Pokémon → card name as-is
##   - Trainers / Special Energy → exact card name
func _get_name_group(card_id: String) -> String:
	var meta = _get_card_meta(card_id)
	if meta == null:
		return card_id   # fallback to card_id if no metadata

	var card_name : String = meta["name"]
	var supertype : String = meta["supertype"]
	var subtypes  : Array  = meta["subtypes"]

	# Trainers and Energy use exact name
	if supertype != "Pokémon":
		return card_name

	# Star cards: name contains "★" or ends with "Star"
	# All star cards share a single pool with 1 total allowed
	if "★" in card_name or card_name.ends_with(" Star"):
		return "__star__"

	# EX Pokémon: "ex" in subtypes → separate name pool
	# (the card name itself usually includes "ex" e.g. "Pikachu ex")
	for st in subtypes:
		if st.to_lower() == "ex":
			return card_name

	# Delta Species: strip the " δ" suffix so it shares the pool
	# with the regular version of that Pokémon
	var group_name := card_name
	if group_name.ends_with(" δ"):
		group_name = group_name.substr(0, group_name.length() - 2)

	return group_name


## Returns the maximum number of copies of this specific card that can
## be added to the deck, considering the name-based group limits.
## Returns -1 for unlimited (won't happen for non-energy cards).
func _get_max_for_card(card_id: String, owned: int) -> int:
	# DEBUG ONLY: ignore group/ownership limits so any number of any card is allowed.
	if DEBUG_UNLIMITED_DECKS and DebugMode.is_enabled():
		return DECK_SIZE
	var meta = _get_card_meta(card_id)
	if meta == null:
		return mini(owned, MAX_COPIES)

	var card_name : String = meta["name"]
	var group_key := _get_name_group(card_id)

	# Star cards: 1 total across ALL star cards in the deck
	if group_key == "__star__":
		var star_total : int = deck_name_counts.get("__star__", 0)
		var this_card_in_deck : int = deck_cards.get(card_id, 0)
		# How many more star cards can be added total?
		var star_remaining := 1 - star_total
		# This specific card can add up to star_remaining more copies
		# (but also limited by ownership and can't exceed 1 of this specific card)
		return mini(owned, this_card_in_deck + maxi(star_remaining, 0))

	# Everything else: 4 copies per name group
	var group_total : int = deck_name_counts.get(group_key, 0)
	var this_card_in_deck : int = deck_cards.get(card_id, 0)
	# How many more of this name group can be added?
	var group_remaining := MAX_COPIES - group_total
	# This specific card can add up to group_remaining more
	return mini(owned, this_card_in_deck + maxi(group_remaining, 0))


## Rebuilds deck_name_counts from scratch based on the current deck_cards.
## Call this after loading a deck or making bulk changes (empty, load, etc.).
func _rebuild_deck_name_counts() -> void:
	deck_name_counts.clear()
	for card_id in deck_cards:
		var count : int = deck_cards[card_id]
		var group_key := _get_name_group(card_id)
		deck_name_counts[group_key] = deck_name_counts.get(group_key, 0) + count


## Detects which energy style the current deck uses by checking if any
## of the deck's card IDs match a known energy style's card IDs.
## Returns the style name (e.g. "Base1", "ex13") or "" if none found.
func _detect_energy_style_from_deck() -> String:
	for style_name in GameState.ENERGY_STYLES.keys():
		var card_ids : Array = GameState.ENERGY_STYLES[style_name]
		for cid in card_ids:
			if deck_cards.has(cid):
				return style_name
	return ""


## Takes a snapshot of the current deck state.  Call after saving or
## loading a deck.  _is_deck_dirty() compares the live state against
## this snapshot to decide whether the save button should be enabled.
func _snapshot_deck_state() -> void:
	_saved_deck_snapshot = deck_cards.duplicate()
	_saved_deck_name = deck_name_edit.text.strip_edges()


## Returns true if the deck has changed since the last snapshot.
## Checks both the card contents and the deck name field.
func _is_deck_dirty() -> bool:
	# Name changed?
	if deck_name_edit.text.strip_edges() != _saved_deck_name:
		return true
	# Different number of unique cards?
	if deck_cards.size() != _saved_deck_snapshot.size():
		return true
	# Any card count changed or new card added?
	for card_id in deck_cards:
		if not _saved_deck_snapshot.has(card_id):
			return true
		if deck_cards[card_id] != _saved_deck_snapshot[card_id]:
			return true
	return false


# ─── Energy style management ────────────────────────────────────────────────

## Reads the energy_style field from player_data.json and stores it.
## Falls back to "Base1" if the field is missing.
func _load_energy_style() -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if data is Dictionary:
		current_energy_style = data.get("energy_style", "Base1")


## ISSUE #309: the SMALL image path for a card - what every standard grid view
## (the card grid, the deck viewer) draws. The hold-Shift zoom loads the large one.
func _small_card_image_path(card_id: String) -> String:
	return SceneCache.small_card_path(card_id)


## ISSUE #309: Small first, Large as the failsafe - the mirror of the function below.
## Small images come out of SceneCache's card image cache, so a set seen before (or one
## preloaded in the background) draws without touching the disk.
func _load_card_texture_small_first(path: String) -> Texture2D:
	var tex := SceneCache.card_texture(path)
	if tex != null:
		return tex
	var large: String = path.replace("/Small/", "/Large/")
	if ResourceLoader.exists(large):
		return load(large)
	return null


## ISSUE #275: Large first, Small as a failsafe. Every card should have a large
## image; a missing one degrades to the shrunken copy rather than to a blank cell.
## Mirrors MapManager._load_card_image_with_fallback.
func _load_card_texture_with_fallback(path: String) -> Texture2D:
	# The six energy icons - the pause menu prewarms them into SceneCache's menu pool.
	var tex := SceneCache.cached_texture(path)
	if tex != null:
		return tex
	if "/Large/" in path:
		var fallback: String = path.replace("/Large/", "/Small/")
		if ResourceLoader.exists(fallback):
			return load(fallback)
	return null


## Updates the 6 energy icon TextureRects to show images from the
## currently selected energy style.  Each icon loads the "Small" version
## of its card image from the Image_Assets/Card_Image_Library folder.
func _update_energy_icons() -> void:
	if not GameState.ENERGY_STYLES.has(current_energy_style):
		current_energy_style = "Base1"

	var card_ids : Array = GameState.ENERGY_STYLES[current_energy_style]
	# card_ids is ordered: grass, fire, water, lightning, psychic, fighting
	# ENERGY_TYPES is in the same order, so index i lines up
	for i in range(ENERGY_TYPES.size()):
		var energy_type : String = ENERGY_TYPES[i]
		var card_id     : String = card_ids[i]
		var card_set := card_id.split("-")[0]
		# ISSUE #275: Large here too - these six icons are the same card images the
		# grid draws, and a mixed-resolution screen reads as an inconsistency.
		var image_path := "res://Image_Assets/Card_Image_Library/" + card_set + "/Large/" + AssetLookup.card_image_name(card_id) + ".png"
		var tex = _load_card_texture_with_fallback(image_path)
		if tex != null:
			energy_icons[energy_type].texture = tex


## Refreshes the count labels and glow animations on all 6 energy icons
## based on the current deck contents.  Called at startup and whenever the
## deck changes (load, empty, etc.).
func _refresh_energy_icons_from_deck() -> void:
	if not GameState.ENERGY_STYLES.has(current_energy_style):
		return

	var card_ids : Array = GameState.ENERGY_STYLES[current_energy_style]
	for i in range(ENERGY_TYPES.size()):
		var energy_type : String = ENERGY_TYPES[i]
		var card_id     : String = card_ids[i]
		var in_deck     : int    = deck_cards.get(card_id, 0)
		var label       : Label  = energy_labels[energy_type]
		label.text = str(in_deck)

		var icon : TextureRect = energy_icons[energy_type]
		if in_deck > 0:
			_apply_energy_icon_animation(energy_type, icon)
		else:
			_remove_energy_icon_animation(energy_type, icon)


## Starts the glow + grow loop on an energy icon (same visual feel as
## the main grid cards).  The icon's pivot_offset must be set to its
## centre so it scales from the middle rather than the top-left corner.
func _apply_energy_icon_animation(energy_type: String, icon: TextureRect) -> void:
	# Kill any existing tween first to avoid stacking animations
	if energy_tweens.has(energy_type) and energy_tweens[energy_type] != null:
		energy_tweens[energy_type].kill()

	icon.pivot_offset = icon.size / 2.0
	icon.modulate = Color.WHITE

	var tw := create_tween()
	tw.set_loops()
	energy_tweens[energy_type] = tw

	tw.tween_property(icon, "modulate", Color.WHITE * 1.4, 0.5)
	tw.parallel().tween_property(icon, "scale", Vector2(1.06, 1.06), 0.5)
	tw.tween_property(icon, "modulate", Color.WHITE * 1.0, 0.5)
	tw.parallel().tween_property(icon, "scale", Vector2(1.0, 1.0), 0.5)


## Stops the glow animation and resets an energy icon to normal.
func _remove_energy_icon_animation(energy_type: String, icon: TextureRect) -> void:
	if energy_tweens.has(energy_type) and energy_tweens[energy_type] != null:
		energy_tweens[energy_type].kill()
		energy_tweens[energy_type] = null
	icon.modulate = Color.WHITE
	icon.scale = Vector2(1.0, 1.0)


## Handles left/right click on an energy icon.
## Left click  = add one of that energy to the deck
## Right click = remove one of that energy from the deck
## The card_id used comes from the current energy style, so switching
## styles later will use different set-specific IDs.
func _on_energy_icon_gui_input(event: InputEvent, energy_type: String) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return

	# Look up which card_id this energy type maps to in the current style
	var type_index := ENERGY_TYPES.find(energy_type)
	if type_index == -1:
		return
	var card_id : String = GameState.ENERGY_STYLES[current_energy_style][type_index]
	var in_deck : int    = deck_cards.get(card_id, 0)
	var icon    : TextureRect = energy_icons[energy_type]
	var label   : Label  = energy_labels[energy_type]

	if event.button_index == MOUSE_BUTTON_LEFT:
		# Energies have no copy cap — add freely
		in_deck += 1
		total_deck_count += 1
		deck_cards[card_id] = in_deck
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)

		if in_deck == 1:
			_apply_energy_icon_animation(energy_type, icon)

	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if in_deck <= 0:
			return
		in_deck -= 1
		total_deck_count -= 1

		if in_deck == 0:
			deck_cards.erase(card_id)
			_remove_energy_icon_animation(energy_type, icon)
		else:
			deck_cards[card_id] = in_deck

		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	else:
		return

	_flash_deck_change(icon, event.button_index == MOUSE_BUTTON_LEFT)
	label.text = str(in_deck)
	_update_deck_count_label()
	_refresh_save_button()


# ─── Energy style picker overlay ────────────────────────────────────────────
# When the player clicks "Change Energy Style", we hide all normal UI and
# show a grid of 6 rows × 6 columns of energy cards.  Each row represents
# one set's energy style.  Clicking any card in a row selects that entire
# row (i.e. that style).  Save/Cancel buttons appear on the right.

## Called when the "Change Energy Style" button is pressed.
## Hides all normal deck-builder UI and shows the energy picker overlay.
func _on_change_energy_style_pressed() -> void:
	if energy_picker_active:
		return

	energy_picker_active = true
	_set_ui_visibility(false)

	# If the picker was previously built and just hidden, re-show it
	# instantly — no need to reload all 36 card images again.
	if energy_picker_overlay != null:
		energy_picker_overlay.visible = true
		return

	# Build the overlay as a regular Control (NOT a CanvasLayer).
	# CanvasLayer creates a separate rendering layer that ignores the
	# normal scene tree's z_index entirely — meaning the top_and_right_border
	# could never render on top of it.  By using a plain Control with a
	# z_index between the background and the border, the energy cards
	# scroll behind the border naturally.
	energy_picker_overlay = Control.new()
	energy_picker_overlay.z_index = 10   # above background (-10), below border (50)
	energy_picker_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(energy_picker_overlay)

	# ── Click blocker ──
	# Was a 55%-black ColorRect at z 55 — ABOVE the card grid at z 0 — so it dimmed the energy
	# cards themselves rather than the screen behind them, exactly the same bug the deck viewer had.
	# Fully transparent now and dropped below the grid; it keeps the default MOUSE_FILTER_STOP, so
	# it still swallows clicks on everything that isn't a card or one of the two buttons.
	# NOTE: the row dimming you SHOULD still see is dimmed_modulate further down (0.8 grey on
	# unlocked-but-unselected rows) and locked_modulate (near-black on styles you don't own yet).
	# Those are the picker telling you what is selected and what is locked — leave them alone.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.0)
	backdrop.anchor_right  = 1.0
	backdrop.anchor_bottom = 1.0
	backdrop.z_index = 0
	energy_picker_overlay.add_child(backdrop)

	# ── Title label ──
	var title := Label.new()
	var kenney_theme = UIKit.button_theme("secondary")
	if kenney_theme:
		title.theme = kenney_theme
	title.text = "Select Energy Card Style"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", UITheme.col("field_fg"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(200, 20)
	title.size = Vector2(1200, 50)
	title.z_index = 55
	energy_picker_overlay.add_child(title)

	# Track which style is currently selected in the picker.
	var picker_selection := {"style": current_energy_style}

	# ── Card size for the picker grid ──
	# 20% larger than the standard deck build card size (183×254)
	var picker_card_size := CARD_SIZE * 1.2   # → ~220 × 305

	# We'll store references to each row's card nodes so we can animate
	# the selected row.  Key = style name, value = array of TextureRects.
	var row_cards : Dictionary = {}
	var row_tweens : Dictionary = {}

	# Get the list of styles the player has unlocked from player_progress.json
	var available_styles := _get_unlocked_energy_styles()

	# ── Build a ScrollContainer + GridContainer for the card grid ──
	var picker_scroll := ScrollContainer.new()
	picker_scroll.position = Vector2(70, 140)
	# Everything left of the sidebar, down to the bottom of the screen.
	picker_scroll.size = Vector2(SIDE_X - 85.0, UIKit.screen_h() - 175.0)
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker_scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO
	picker_scroll.z_index = 5   # above the transparent click blocker
	picker_scroll.clip_contents = true
	energy_picker_overlay.add_child(picker_scroll)

	var picker_grid := GridContainer.new()
	picker_grid.columns = maxi(6, int(floor((picker_scroll.size.x - 30.0 + 28.0) / (picker_card_size.x + 28.0))))
	picker_grid.add_theme_constant_override("h_separation", 28)
	picker_grid.add_theme_constant_override("v_separation", 14)
	picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var margin_container := MarginContainer.new()
	margin_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_container.add_theme_constant_override("margin_left", 15)
	margin_container.add_theme_constant_override("margin_right", 15)
	margin_container.add_theme_constant_override("margin_top", 10)
	margin_container.add_theme_constant_override("margin_bottom", 10)
	picker_scroll.add_child(margin_container)
	margin_container.add_child(picker_grid)

	# ── Save and Cancel buttons on the right side ──
	# These appear immediately along with the backdrop and title.
	var picker_save_btn := Button.new()
	picker_save_btn.text = "save style"
	picker_save_btn.custom_minimum_size = Vector2(226, 63)
	picker_save_btn.position = Vector2(SIDE_X - 1.0, UIKit.screen_h() - 178.0)
	picker_save_btn.z_index = 55
	UIKit.style_button(picker_save_btn, "primary")
	picker_save_btn.add_theme_font_size_override("font_size", 23)
	picker_save_btn.pressed.connect(
		func():
			_on_energy_picker_save(picker_selection["style"])
	)
	energy_picker_overlay.add_child(picker_save_btn)

	var picker_cancel_btn := Button.new()
	picker_cancel_btn.text = "cancel"
	picker_cancel_btn.custom_minimum_size = Vector2(224, 63)
	picker_cancel_btn.position = Vector2(SIDE_X, UIKit.screen_h() - 94.0)
	picker_cancel_btn.z_index = 55
	UIKit.style_button(picker_cancel_btn, "negative")   # ISSUE #292
	picker_cancel_btn.add_theme_font_size_override("font_size", 23)
	picker_cancel_btn.pressed.connect(_on_energy_picker_cancel)
	energy_picker_overlay.add_child(picker_cancel_btn)

	# ── Let the UI shell render before loading card images ──
	# Everything above (backdrop, title, scroll container, buttons) appears
	# on screen instantly.  The await gives Godot a frame to paint it all
	# before we start the heavier image-loading loop below.
	await get_tree().process_frame

	# Dimmed colour for non-selected but unlocked rows — 20% darker than white
	var dimmed_modulate := Color(0.8, 0.8, 0.8, 1.0)
	# Blacked-out colour for locked styles — matches the unowned card look
	var locked_modulate := Color(0.08, 0.08, 0.08, 1.0)

	# ── Progressive card loading — within the per-frame budget ──
	# The images load on background threads first; cards are then added as
	# fast as the frame budget allows, so there is never a freeze.
	var picker_paths : Array = []
	for style_name in GameState.ENERGY_STYLES.keys():
		for card_id in GameState.ENERGY_STYLES[style_name]:
			picker_paths.append(_small_card_image_path(String(card_id)))
	SceneCache.prewarm_card_textures(picker_paths, true)
	SceneCache.start_build_budget()

	for style_name in GameState.ENERGY_STYLES.keys():
		var is_unlocked : bool = style_name in available_styles
		var card_ids : Array = GameState.ENERGY_STYLES[style_name]

		var cards_in_row : Array = []
		for col in range(6):
			# If the picker was closed mid-load (save/cancel), abort
			if not energy_picker_active:
				return

			var card_id : String = card_ids[col]
			var card_set := card_id.split("-")[0]
			# ISSUE #309: small copies here as well - a standard view, not a zoom.
			var image_path := _small_card_image_path(card_id)
			var tex = _load_card_texture_small_first(image_path)

			var card_rect := TextureRect.new()
			if tex:
				card_rect.texture = tex
			card_rect.custom_minimum_size = picker_card_size
			card_rect.size = picker_card_size
			card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			card_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			card_rect.size_flags_vertical   = Control.SIZE_SHRINK_BEGIN
			card_rect.pivot_offset = picker_card_size / 2.0

			if not is_unlocked:
				card_rect.modulate = locked_modulate
				card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			else:
				card_rect.modulate = dimmed_modulate
				card_rect.mouse_filter = Control.MOUSE_FILTER_STOP
				card_rect.gui_input.connect(
					_on_picker_card_clicked.bind(style_name, picker_selection, row_cards, row_tweens)
				)

			if is_unlocked:
				UIKit.make_nav_tile(card_rect, true, true)
			picker_grid.add_child(card_rect)
			cards_in_row.append(card_rect)

			if not is_inside_tree():   # ISSUE #33 FIX: bail if freed mid-load
				return
			await SceneCache.yield_if_over_budget()

		row_cards[style_name] = cards_in_row

		# Apply the glow animation to the selected row as soon as its
		# cards are all loaded, so the player sees it highlight immediately
		# rather than waiting for every row to finish
		if style_name == current_energy_style:
			_animate_picker_row(style_name, row_cards, row_tweens)


## The unlocked energy style names — this is what decides which rows appear in the picker.
## ISSUE #156: reads GameState rather than re-opening player_progress.json. The old version parsed
## the file every time it was called, so a style granted in-session (by the cheat, or by an NPC
## gift) was invisible until the file happened to be rewritten. GameState.progress is the live copy.
func _get_unlocked_energy_styles() -> Array:
	return GameState.get_energy_styles()


## Called when any card in the picker grid is clicked.
## Selects that row's style — removes animation from the old selection
## and applies it to the new one.
func _on_picker_card_clicked(event: InputEvent, style_name: String,
		picker_selection: Dictionary, row_cards: Dictionary,
		row_tweens: Dictionary) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return

	var old_style : String = picker_selection["style"]

	# If clicking the already-selected style, do nothing
	if old_style == style_name:
		return

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)

	# Remove animation from old selection
	if row_cards.has(old_style):
		_stop_picker_row_animation(old_style, row_cards, row_tweens)

	# Apply animation to new selection
	picker_selection["style"] = style_name
	_animate_picker_row(style_name, row_cards, row_tweens)


## Starts the glow + grow loop on all 6 cards in a picker row.
## Each card gets its own tween so they all pulse together.
func _animate_picker_row(style_name: String, row_cards: Dictionary,
		row_tweens: Dictionary) -> void:
	# Kill any existing tweens for this row first
	_stop_picker_row_animation(style_name, row_cards, row_tweens)

	var tweens_for_row : Array = []
	for card_rect in row_cards[style_name]:
		var tw := create_tween()
		tw.set_loops()
		tw.tween_property(card_rect, "modulate", Color.WHITE * 1.4, 0.5)
		tw.parallel().tween_property(card_rect, "scale", Vector2(1.05, 1.05), 0.5)
		tw.tween_property(card_rect, "modulate", Color.WHITE * 1.0, 0.5)
		tw.parallel().tween_property(card_rect, "scale", Vector2(1.0, 1.0), 0.5)
		tweens_for_row.append(tw)
	row_tweens[style_name] = tweens_for_row


## Stops all glow/grow animations on a picker row and resets the cards
## to the dimmed state (20% darker) so the selected row stands out.
func _stop_picker_row_animation(style_name: String, row_cards: Dictionary,
		row_tweens: Dictionary) -> void:
	if row_tweens.has(style_name) and row_tweens[style_name] != null:
		for tw in row_tweens[style_name]:
			if tw != null:
				tw.kill()
		row_tweens[style_name] = null

	if row_cards.has(style_name):
		for card_rect in row_cards[style_name]:
			card_rect.modulate = Color(0.8, 0.8, 0.8, 1.0)
			card_rect.scale = Vector2(1.0, 1.0)


## Called when the picker's "save style" button is pressed.
## Saves the newly selected style to player_data.json, then swaps any
## energy cards already in the deck from the old style to the new style,
## updates the icons, and closes the picker.
func _on_energy_picker_save(new_style: String) -> void:
	var old_style := current_energy_style

	# ── Swap energy cards in the deck from old style → new style ──
	# If the player had e.g. 10 × base1-99 (Base1 grass) in their deck,
	# and they switch to ex13, we need to replace those with ex13-105.
	if old_style != new_style and GameState.ENERGY_STYLES.has(old_style) and GameState.ENERGY_STYLES.has(new_style):
		var old_ids : Array = GameState.ENERGY_STYLES[old_style]
		var new_ids : Array = GameState.ENERGY_STYLES[new_style]
		for i in range(6):
			var old_id : String = old_ids[i]
			var new_id : String = new_ids[i]
			if deck_cards.has(old_id):
				var count : int = deck_cards[old_id]
				deck_cards.erase(old_id)
				deck_cards[new_id] = count

	current_energy_style = new_style

	# Rebuild name-group tracking after the card ID swap
	_rebuild_deck_name_counts()

	# Save to player_data.json
	_save_energy_style_to_player_data(new_style)

	# Write the updated deck to disk so the swapped energy card IDs persist.
	# Without this, the in-memory deck_cards has the new IDs but the .json
	# file on disk still has the old ones — closing the scene without using
	# the main "save deck" button would lose the swap.
	if current_deck_name != "":
		_save_deck_file(current_deck_name)

	# Snapshot so dirty-tracking knows the deck is clean after the swap
	_snapshot_deck_state()

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	# Close picker and return to normal view.
	# Destroy the overlay entirely (not just hide) because the style
	# changed — the cached glow animation would be on the wrong row.
	# It will rebuild with progressive loading next time.
	_close_energy_picker()
	if energy_picker_overlay != null:
		energy_picker_overlay.queue_free()
		energy_picker_overlay = null

	# Update the energy icons to show the new style's images
	_update_energy_icons()
	_refresh_energy_icons_from_deck()


## Called when the picker's "cancel" button is pressed.
## Closes the picker without saving — the original style is preserved.
func _on_energy_picker_cancel() -> void:
	_close_energy_picker()


## Hides the energy picker overlay and restores all normal UI.
## The overlay is hidden rather than freed so that reopening it is
## instant — the card images are already loaded in memory.
func _close_energy_picker() -> void:
	energy_picker_active = false

	if energy_picker_overlay != null:
		energy_picker_overlay.visible = false

	_set_ui_visibility(true)


# ─── Deck viewer sorting ─────────────────────────────────────────────────────
# The sort itself — Pokémon bucketed by type then grouped into evolution families and ordered
# Stage 2 → Stage 1 → Basic → Baby, then Trainers (Normal/Stadium/Tool), then Energy
# (Special/Basic) — lives in CardViewerList (Scripts/Utilities/Card_Viewer_List.gd) so the
# Card Buyer's bulk-sell screen lays its cards out in exactly the same order.
# Card metadata is handed over as a Callable rather than moved with it, which keeps this
# screen's cache — and the extra ability/artist fields the search screen stores in it —
# private to this script.


## Fills the chrome bars with the deck viewer's own header and footer.
##
## Left: the card count. Centre: the deck name. Right: one chip per category,
## which is where the old CATEGORIES block in the side bar has gone. Footer: Close.
func _build_viewer_chrome() -> void:
	_clear_viewer_chrome()
	if _header == null or _footer == null:
		return

	_viewer_count_chip = UIKit.make_chip("%d cards" % total_deck_count, "on_chrome")
	_header.left.add_child(_viewer_count_chip)
	_viewer_chrome.append(_viewer_count_chip)

	var name_label := Label.new()
	UIKit.set_label(name_label, "title",
		current_deck_name if current_deck_name != "" else "Deck", "chrome_fg")
	_header.centre.add_child(name_label)
	_viewer_chrome.append(name_label)

	# ISSUE #192: NO category chips. They repeated the Composition box the deck
	# screen already shows one keypress away, and with seven of them the header's
	# right slot was busier than the deck name it sat beside.

	var close_btn := UIKit.make_footer_button("Close", "negative")   # ISSUE #292
	close_btn.pressed.connect(_close_deck_viewer)
	_footer.centre.add_child(close_btn)
	_viewer_chrome.append(close_btn)


## Removes everything _build_viewer_chrome added, so the deck builder's own
## header and footer come back untouched.
func _clear_viewer_chrome() -> void:
	for n in _viewer_chrome:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_viewer_chrome.clear()


## The right-hand contents list: one boxed row per unique card, name on the left
## and the count on the right.
##
## Replaced the old CardViewerList.build_side_list text column (INDIVIDUAL lines over a
## CATEGORIES block): the categories are chips in the header now, and a boxed row per card
## reads far better. (AUDIT 2026-11-24: that helper had no callers left and was removed.)
func _build_viewer_contents(sorted_ids: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(VIEWER_LIST_X, UIKit.CONTENT_TOP + VIEWER_LIST_PAD)
	scroll.size = Vector2(VIEWER_LIST_W, UIKit.content_h() - VIEWER_LIST_PAD * 2.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.z_index = 55
	deck_viewer_overlay.add_child(scroll)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", VIEWER_ROW_GAP)
	scroll.add_child(col)

	var heading := Label.new()
	UIKit.set_label(heading, "small_label", "Contents", "field_mute")
	col.add_child(heading)

	for card_id in sorted_ids:
		var n: int = int(deck_cards.get(card_id, 0))
		var meta = _get_card_meta(card_id)
		var card_name: String = String(meta.get("name", card_id)) if meta != null else card_id

		var row := UIKit.make_panel()
		row.custom_minimum_size = Vector2(VIEWER_LIST_W - VIEWER_LIST_PAD * 2.0, VIEWER_ROW_H)
		# Left click adds a copy, right click removes one (the containers inside PASS
		# their clicks up to here). The hold-Shift preview reads "card_id" too.
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.set_meta("card_id", card_id)
		row.gui_input.connect(_on_viewer_card_gui_input.bind(String(card_id)))
		UIKit.make_nav_tile(row, true, true)   # A / Space adds a copy, pad X / X / Delete removes one
		col.add_child(row)

		# ISSUE #191: the row text sat hard against the panel border on both
		# sides. PanelContainer has no padding of its own, so the inset is a
		# MarginContainer between the panel and the row.
		var pad := MarginContainer.new()
		for side in ["margin_left", "margin_right"]:
			pad.add_theme_constant_override(side, VIEWER_ROW_PAD)
		row.add_child(pad)

		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 8)
		pad.add_child(inner)

		var name_lbl := Label.new()
		UIKit.set_label(name_lbl, "attack_name", card_name, "field_fg")
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# Long names ellipsise rather than pushing the count off the row.
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.clip_text = true
		inner.add_child(name_lbl)

		var count_lbl := Label.new()
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		inner.add_child(count_lbl)
		_viewer_count_labels[card_id] = count_lbl
		_set_viewer_row_count(card_id, n)


## Writes "xN" on a Contents row; a card taken down to 0 reads "x0" in the muted colour.
func _set_viewer_row_count(card_id: String, n: int) -> void:
	var lbl: Label = _viewer_count_labels.get(card_id, null)
	if lbl == null or not is_instance_valid(lbl):
		return
	UIKit.set_label(lbl, "hp", "x%d" % n, "accent" if n > 0 else "field_mute")


## Deck viewer clicks, on a card image or a Contents row.
func _on_viewer_card_gui_input(event: InputEvent, card_id: String) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		_viewer_change_count(card_id, 1)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_viewer_change_count(card_id, -1)


## Adds (delta = 1) or removes (delta = -1) one copy from inside the deck viewer, under
## the same rules as the main grid: _get_max_for_card() (4 per name group, star pool,
## no more than owned; unlimited in debug mode). The six basic energies of the energy
## styles are uncapped, exactly as the sidebar energy icons treat them.
func _viewer_change_count(card_id: String, delta: int) -> void:
	if _viewer_building or deck_viewer_overlay == null:
		return
	var in_deck : int = deck_cards.get(card_id, 0)
	var group_key := _get_name_group(card_id)

	if delta > 0:
		if not _is_style_energy(card_id) and in_deck >= _get_max_for_card(card_id, _viewer_owned_count(card_id)):
			return     # already at limit for this card
		in_deck += 1
		total_deck_count += 1
		deck_cards[card_id] = in_deck
		deck_name_counts[group_key] = deck_name_counts.get(group_key, 0) + 1
		_viewer_insert_card_rect(card_id)
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	else:
		if in_deck <= 0:
			return     # nothing to remove
		in_deck -= 1
		total_deck_count -= 1
		deck_name_counts[group_key] = maxi(deck_name_counts.get(group_key, 0) - 1, 0)
		if in_deck == 0:
			deck_cards.erase(card_id)
		else:
			deck_cards[card_id] = in_deck
		_viewer_remove_card_rect(card_id)
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)

	_viewer_changed = true
	_flash_viewer_card(card_id, delta > 0)
	_set_viewer_row_count(card_id, in_deck)
	_refresh_viewer_count_chip()
	_update_deck_count_label()
	_refresh_save_button()
	_refresh_energy_icons_from_deck()


## True for the basic energy cards of every energy style (no copy cap, no ownership).
func _is_style_energy(card_id: String) -> bool:
	for style_name in GameState.ENERGY_STYLES.keys():
		if card_id in GameState.ENERGY_STYLES[style_name]:
			return true
	return false


## How many of a card the player owns, read from that set's owned-cards file
## (cached per set while the viewer is open).
func _viewer_owned_count(card_id: String) -> int:
	var set_id : String = card_id.split("-")[0]
	if not _viewer_owned_cache.has(set_id):
		var counts := {}
		for card_data in _load_owned_cards_for_set(set_id):
			counts[String(card_data.get("card_id", ""))] = int(card_data.get("owned", 0))
		_viewer_owned_cache[set_id] = counts
	return int(_viewer_owned_cache[set_id].get(card_id, 0))


## Swaps the header's "N cards" chip for a fresh one. remove_child before queue_free,
## or the old chip sits in the header for a frame beside the new one.
func _refresh_viewer_count_chip() -> void:
	if _viewer_count_chip == null or not is_instance_valid(_viewer_count_chip):
		return
	var slot := _viewer_count_chip.get_parent()
	if slot == null:
		return
	var idx := _viewer_count_chip.get_index()
	var chip := UIKit.make_chip("%d cards" % total_deck_count, "on_chrome")
	_viewer_chrome.erase(_viewer_count_chip)
	slot.remove_child(_viewer_count_chip)
	_viewer_count_chip.queue_free()
	slot.add_child(chip)
	slot.move_child(chip, idx)
	_viewer_count_chip = chip
	_viewer_chrome.append(chip)


## One card image in the deck viewer grid.
func _make_viewer_card_rect(cid: String, card_texture: Texture2D) -> TextureRect:
	var card_rect := TextureRect.new()
	if card_texture != null:
		card_rect.texture = card_texture
	card_rect.custom_minimum_size       = CARD_SIZE
	card_rect.size                      = CARD_SIZE
	card_rect.expand_mode               = TextureRect.EXPAND_IGNORE_SIZE
	card_rect.stretch_mode              = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card_rect.size_flags_horizontal     = Control.SIZE_SHRINK_BEGIN
	card_rect.size_flags_vertical       = Control.SIZE_SHRINK_BEGIN
	# ISSUE #153 FIX: hold-Shift preview works in here now. _get_hovered_card() finds a card
	# by walking up from gui_get_hovered_control() looking for "card_id" metadata, so the
	# rects need both the metadata and a mouse_filter that registers hover — exactly what
	# the main deck grid's owned cards use (see _add_card_to_grid).
	card_rect.set_meta("card_id", cid)
	card_rect.mouse_filter              = Control.MOUSE_FILTER_STOP
	card_rect.gui_input.connect(_on_viewer_card_gui_input.bind(cid))
	UIKit.make_nav_tile(card_rect, true, true)
	return card_rect


## Adds one image of `card_id` to the viewer grid: after its last copy, or (back from
## 0) in front of the first card that sorts after it, so the grid keeps the list's order.
func _viewer_insert_card_rect(card_id: String) -> void:
	if _viewer_grid == null or not is_instance_valid(_viewer_grid):
		return
	var my_order := _viewer_ids.find(card_id)
	# The grid is in _viewer_ids order, so the first image that sorts later is the slot.
	var insert_at := _viewer_grid.get_child_count()
	for i in _viewer_grid.get_child_count():
		var other: String = String(_viewer_grid.get_child(i).get_meta("card_id", ""))
		if _viewer_ids.find(other) > my_order:
			insert_at = i
			break
	var tex := _load_card_texture_small_first(_small_card_image_path(card_id))
	var rect := _make_viewer_card_rect(card_id, tex)
	_viewer_grid.add_child(rect)
	_viewer_grid.move_child(rect, insert_at)


## Removes the last image of `card_id` from the viewer grid.
func _viewer_remove_card_rect(card_id: String) -> void:
	if _viewer_grid == null or not is_instance_valid(_viewer_grid):
		return
	for i in range(_viewer_grid.get_child_count() - 1, -1, -1):
		var child := _viewer_grid.get_child(i)
		if String(child.get_meta("card_id", "")) == card_id:
			# The cursor was on this image: it moves on to the next card (the previous one at the
			# end of the grid) before the image goes, so the selection is never left empty.
			if (child as Control).has_focus():
				var next_i := i + 1 if i + 1 < _viewer_grid.get_child_count() else i - 1
				if next_i >= 0:
					(_viewer_grid.get_child(next_i) as Control).grab_focus()
			_viewer_grid.remove_child(child)
			child.queue_free()
			return



## Returns the full sorted card_id list for the current deck, ready for the viewer.
## Order: Pokémon by type → Trainers (Normal/Stadium/Tool) → Energy (Special/Basic).
func _sort_deck_for_viewer() -> Array:
	return CardViewerList.sort_ids(deck_cards.keys(), _get_card_meta)


# ─── Deck viewer overlay ─────────────────────────────────────────────────────

## Opens a full-screen overlay showing every copy of every card in the current
## deck laid out in a scrollable grid — no count labels, just raw card images.
## The overlay is always rebuilt fresh so it reflects the current deck state.
func _on_view_deck_pressed() -> void:
	if deck_viewer_active or energy_picker_active or is_zoomed:
		return
	if deck_cards.is_empty():
		return

	deck_viewer_active = true
	_set_ui_visibility(false)
	_viewer_count_labels.clear()
	_viewer_owned_cache.clear()
	_viewer_changed = false
	_viewer_building = true

	deck_viewer_overlay = Control.new()
	deck_viewer_overlay.z_index = 10
	deck_viewer_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	# ISSUE #187: THE CLOSE BUTTON WAS UNCLICKABLE, and this is why. Godot picks
	# GUI input by walking the root's children in REVERSE order and ignores
	# z_index entirely, so this full-screen overlay — added after the chrome bars
	# — was picked before the footer and ate every click on it. The overlay itself
	# passes input through now; its backdrop still blocks the board behind, but
	# only across the content band (see below), never over the two bars.
	deck_viewer_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deck_viewer_overlay)

	# ISSUE #153 FIX: this used to be 55% black and sat at z 55 — ABOVE the card grid — which is
	# what darkened the cards themselves rather than the screen behind them. It is fully transparent
	# now and drops BELOW them, but it stays a real Control with the default MOUSE_FILTER_STOP so it
	# still swallows clicks on everything that isn't the Close button.
	# z_index only decides DRAW order here. Godot picks GUI input by walking the tree in reverse
	# child order and ignores z_index entirely, so the backdrop — added before the grid — is picked
	# last whatever its z. That is why the cards were always clickable through it, and why what
	# actually blocked the hold-Shift preview was the cards' own MOUSE_FILTER_IGNORE and missing
	# card_id metadata (fixed below), not this rect.
	var backdrop := ColorRect.new()
	backdrop.color          = Color(0, 0, 0, 0.0)
	# ISSUE #187: the content band ONLY — 92..988 — so the header and footer stay
	# clickable while everything behind the cards stays blocked.
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.offset_top     = UIKit.CONTENT_TOP
	backdrop.offset_bottom  = UIKit.content_bottom() - UIKit.screen_h()
	backdrop.z_index        = 0
	deck_viewer_overlay.add_child(backdrop)

	# THE VIEWER BORROWS THE CHROME BARS. It used to draw its own title at y=35 and
	# a Close button at y=1003, both of which now sit UNDER the header and footer.
	# _set_ui_visibility(false) has already hidden the deck builder's own header
	# content, so the slots are free.
	_build_viewer_chrome()

	var viewer_scroll := ScrollContainer.new()
	# ISSUE #195: the card container ran to y=1079, so the bottom rows were hidden
	# behind the footer, and started 18px late, which left a black band above the
	# first row. It matches the deck-mode grid exactly now: same x, same width,
	# and the full 92..988 band between the bars.
	viewer_scroll.position              = Vector2(GRID_X, UIKit.CONTENT_TOP)
	viewer_scroll.size                  = Vector2(GRID_W, UIKit.content_h())
	viewer_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewer_scroll.vertical_scroll_mode  = ScrollContainer.SCROLL_MODE_AUTO
	viewer_scroll.z_index               = 5   # ISSUE #153: above the transparent click blocker
	viewer_scroll.clip_contents         = true
	deck_viewer_overlay.add_child(viewer_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left",   0)
	margin.add_theme_constant_override("margin_right",  0)
	# ISSUE #195: zero, matching the deck grid's GRID_INSET_Y — the 10px top inset
	# was the thin black band above the first row of cards.
	margin.add_theme_constant_override("margin_top",    0)
	margin.add_theme_constant_override("margin_bottom", 0)
	viewer_scroll.add_child(margin)

	var viewer_grid := GridContainer.new()
	viewer_grid.columns                 = COLUMNS
	viewer_grid.size_flags_horizontal   = Control.SIZE_EXPAND_FILL
	viewer_grid.add_theme_constant_override("h_separation", CARD_H_SEP)
	viewer_grid.add_theme_constant_override("v_separation", CARD_V_SEP)
	margin.add_child(viewer_grid)
	_viewer_grid = viewer_grid

	var sorted_ids : Array = _sort_deck_for_viewer()
	_viewer_ids = sorted_ids
	_build_viewer_contents(sorted_ids)

	await get_tree().process_frame

	var viewer_paths : Array = []
	for card_id in sorted_ids:
		viewer_paths.append(_small_card_image_path(String(card_id)))
	SceneCache.prewarm_card_textures(viewer_paths, true)
	SceneCache.start_build_budget()

	var viewer_focused := false
	# Add one TextureRect per copy of each card — no count label
	for card_id in sorted_ids:
		if not deck_viewer_active:
			return
		var cid        : String = card_id
		var count      : int    = deck_cards[cid]
		var card_set   : String = cid.split("-")[0]
		# ISSUE #309: the deck viewer draws the small copies too.
		var image_path : String = _small_card_image_path(cid)
		var card_texture        = _load_card_texture_small_first(image_path)

		for _i in range(count):
			if not deck_viewer_active:
				return
			viewer_grid.add_child(_make_viewer_card_rect(cid, card_texture))
			if not is_inside_tree():   # ISSUE #33 FIX: bail if freed mid-load
				return
			if not viewer_focused and UIKit.nav_active():
				viewer_focused = true   # cursor onto the first card as soon as it exists
				(viewer_grid.get_child(0) as Control).grab_focus()
			await SceneCache.yield_if_over_budget()

	# Clicks were ignored while the grid filled in, so the build and an edit can't both add images.
	_viewer_building = false


# ─── Deck viewer card list (ISSUE #154) ──────────────────────────────────────
# The bar's geometry, its INDIVIDUAL / CATEGORIES sections and all three font fits moved to
# CardViewerList (Scripts/Utilities/Card_Viewer_List.gd) — the Card Buyer's bulk-sell screen
# shows the same list for the cards it is about to buy, and one copy is what keeps the two
# from drifting apart. Every tweakable in there (bar width, font floors and ceilings, the
# header colour, line spacing) is documented at its own constant; tune them there, not here.


## Closes and frees the deck viewer overlay, restoring normal UI.
## Always freed (not hidden) because the deck may have changed since it was built.
func _close_deck_viewer() -> void:
	_clear_viewer_chrome()
	deck_viewer_active = false
	if deck_viewer_overlay != null:
		deck_viewer_overlay.queue_free()
		deck_viewer_overlay = null
	_viewer_grid = null
	_viewer_count_chip = null
	_viewer_count_labels.clear()
	_set_ui_visibility(true)
	# Cards added/removed in the viewer: the main grid's "N / owned" labels and glow are stale.
	if _viewer_changed:
		_viewer_changed = false
		_refresh_card_grid()


## Writes the energy_style field to player_data.json without touching
## any other fields.
func _save_energy_style_to_player_data(style_name: String) -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot read " + PLAYER_DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if not data is Dictionary:
		return

	data["energy_style"] = style_name

	if not GameState.write_text_atomic(PLAYER_DATA_PATH, JSON.stringify(data, "\t")):   # AUDIT 2026-11-24: safe save
		push_error("DeckBuild: cannot write " + PLAYER_DATA_PATH)
		return


# ─── Scroll container ───────────────────────────────────────────────────────

## Wraps the GridContainer inside a ScrollContainer so the card grid
## can scroll vertically when a set has more cards than fit on screen.
## This is done in code rather than the scene file to keep the .tscn simple.
func _wrap_grid_in_scroll_container() -> void:
	var parent = grid.get_parent()

	var scroll := ScrollContainer.new()
	scroll.name = "deck_scroll_container"
	# The scroll container inherits the grid's position and size from the scene
	scroll.position = grid.position
	scroll.size     = grid.size
	# Only allow vertical scrolling — horizontal is handled by column count
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO

	# Reparent: remove grid from root, add scroll to root, put grid inside scroll
	parent.remove_child(grid)
	parent.add_child(scroll)
	scroll.add_child(grid)

	# Reset grid position inside the scroll container
	grid.position = Vector2.ZERO
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", CARD_H_SEP)
	grid.add_theme_constant_override("v_separation", CARD_V_SEP)


# ─── Grid display ────────────────────────────────────────────────────────────

## Starts background loads of the owned cards' small images for the set at unlock
## position `pos` straight away (it is about to be drawn), then queues the sets either
## side of it, so the arrows usually land on a set that is already in memory.
func _prewarm_set_images(pos: int) -> void:
	if unlocked_indices.is_empty():
		return
	for offset in [0, 1, -1]:
		var idx : int = unlocked_indices[posmod(pos + offset, unlocked_indices.size())]
		var paths : Array = []
		for card_data in _load_owned_cards_for_set(set_list[idx]["set_id"]):
			if int(card_data.get("owned", 0)) > 0:
				paths.append(_small_card_image_path(String(card_data["card_id"])))
		SceneCache.prewarm_card_textures(paths, offset == 0)


## Clears the grid and populates it with cards from the current set.
## Cards are added progressively within a per-frame time budget, so the player
## sees them appear rather than a single freeze while the entire set loads at once.
func _display_current_set() -> void:
	# Determine which set to display
	if unlocked_indices.is_empty():
		return
	var set_idx  : int        = unlocked_indices[current_unlock_pos]
	var set_id   : String     = set_list[set_idx]["set_id"]
	var set_name : String     = set_list[set_idx]["set_name"]

	# Update the set name label
	set_label.text = set_name

	# ISSUE #33: block input behind a loading overlay while this set's grid builds (shown every set
	# load / set switch). Hidden once the grid finishes below; a set switch mid-load triggers a fresh
	# _display_current_set whose show() replaces this overlay, so aborted loads don't leak it.
	# ISSUE #33 (retest): the deck screen has a ~300px right-hand banner, so nudge the loading icon
	# 150px left to keep it centred over the visible card area. Shrink the input blocker 142px from the
	# top / 134px from the bottom so the banner's Cancel button and set-switch controls stay clickable.
	_loading_overlay.show_for_deck(self)

	# Clear existing cards — kill any active tweens first
	_clear_grid()

	# Load this set's owned-cards data
	var owned_cards := _load_owned_cards_for_set(set_id)
	_refresh_collection_chip(owned_cards)

	# Pre-load the card metadata (names, subtypes) for this set so the
	# name-based copy limit checks work immediately when cards are clicked
	_ensure_set_metadata_loaded(set_id)

	# Store which set we're currently loading so we can detect if the player
	# switches set mid-load and abort the old load gracefully
	_loading_set_id = set_id

	# Every owned image of this set starts loading on background threads now (cheap if
	# already cached), and the two neighbouring sets queue up behind it.
	_prewarm_set_images(current_unlock_pos)
	SceneCache.start_build_budget()
	var build_start_usec := Time.get_ticks_usec()

	# Populate the grid progressively, as many cards per frame as the budget allows
	for card_data in owned_cards:
		# If the player switched sets while we were still loading, stop
		if _loading_set_id != set_id:
			return
		# ISSUE #33 FIX: if the player pressed Escape and the scene is being freed, stop before
		# touching get_tree() (which is null once this node has left the tree) — this was the crash.
		if not is_inside_tree():
			return

		_add_card_to_grid(card_data)
		await SceneCache.yield_if_over_budget()

	print("CARD CACHE: set ", set_id, " grid built in ", (Time.get_ticks_usec() - build_start_usec) / 1000, " ms")
	# ISSUE #33: grid finished building for the current set — allow player input again.
	_loading_overlay.hide()
	_focus_first_grid_card()
	grid_built.emit()   # ISSUE #350: the intro walkthrough waits for this


## Set switched with the pad triggers / Page keys: the old set's cards (and the focus
## with them) are gone, so put the cursor on the new set's first card.
## ISSUE #453: true from the start, so the screen OPENS with the cursor on the first card too.
var _focus_grid_after_build: bool = true

func _focus_first_grid_card() -> void:
	if not _focus_grid_after_build:
		return
	_focus_grid_after_build = false
	# ISSUE #453: the first card the player OWNS (empty slots are cursor stops now, #452).
	for child in grid.get_children():
		if child is Control and child.has_meta(UIKit.NAV_TILE_META) and not child.is_queued_for_deletion() \
				and int(child.get_meta("owned", 1)) > 0:
			(child as Control).grab_focus()
			print("ISSUE #453 FIX ACTIVE: deck builder opened on its first owned card")
			return


## Removes all card entries from the grid, killing tweens to avoid
## errors from animating freed nodes.
func _clear_grid() -> void:
	for child in grid.get_children():
		# Each child is a TextureRect (card_rect) added directly to the grid
		var tw = child.get_meta("deck_tween") if child.has_meta("deck_tween") else null
		if tw:
			tw.kill()
		child.queue_free()

	# queue_free is deferred, so wait a frame before adding new children
	# ISSUE #33 FIX: guard against the scene having been freed (Escape mid-load) before get_tree().
	if not is_inside_tree():
		return
	await get_tree().process_frame
	
## Creates a single card entry in the grid.
## card_data is a dictionary: {card_id, owned}
func _add_card_to_grid(card_data: Dictionary) -> void:
	var card_id   : String = card_data["card_id"]
	var owned     : int    = int(card_data["owned"])
	var in_deck   : int    = deck_cards.get(card_id, 0)

	# ── Card visual ──
	# Owned cards show their Small image; unowned cards load no image at all —
	# they render as a plain black rectangle the same size as a card (the
	# count label is still overlaid below). This avoids loading textures the
	# player can't use just to darken them to near-black.
	#
	# For the TextureRect, EXPAND_IGNORE_SIZE tells it to report
	# custom_minimum_size (150x207) to the GridContainer for layout rather than
	# the texture's native pixel dimensions — without this a larger texture
	# would make the grid cell match the texture and cards would overlap.
	var card_rect : Control
	if owned == 0:
		# ISSUE #194: an EMPTY SLOT, not a black rectangle. This is the same
		# UIKit.make_slot() the sleeves and coin walls use for a locked tile —
		# translucent fill with an outline, so an unowned card reads as a place a
		# card goes rather than as a hole in the grid.
		card_rect = UIKit.make_slot(CARD_SIZE)
	else:
		var tex_rect := TextureRect.new()
		var card_set := card_id.split("-")[0]
		# ISSUE #309: Small again (reverses #274). The large images made the grid
		# noticeably slower to load; the hold-Shift zoom (CardDetailPanel) loads the
		# large art itself, so only the zoom pays for it. Large is the fallback.
		var image_path := _small_card_image_path(card_id)
		var card_texture = _load_card_texture_small_first(image_path)
		if card_texture != null:
			tex_rect.texture = card_texture
		else:
			push_error("DeckBuild: missing card image " + image_path)
		tex_rect.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
		# STRETCH_KEEP_ASPECT_CENTERED: scales the texture to fit within the
		# rect while preserving aspect ratio, so it scales DOWN to fit the cell.
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card_rect = tex_rect

	card_rect.custom_minimum_size = CARD_SIZE
	card_rect.size                = CARD_SIZE
	# Prevent the card from growing if the grid offers more space
	card_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card_rect.size_flags_vertical   = Control.SIZE_SHRINK_BEGIN
	# Pivot at center so scale animations grow from the middle
	card_rect.pivot_offset        = CARD_SIZE / 2.0

	# ── Count label ──
	# Overlaid on the bottom of the card image. The label and its background
	# are children of the card_rect so they move with it during animations.
	var label_bg := ColorRect.new()
	label_bg.color = Color(0, 0, 0, 0.65)
	label_bg.position = Vector2(0, CARD_SIZE.y - COUNT_STRIP_H)
	label_bg.size = Vector2(CARD_SIZE.x, COUNT_STRIP_H)
	label_bg.z_index = 10
	label_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var count_label := Label.new()
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	# Spaces around the slash: "1 / 4" reads as a fraction, "1/4" as one token.
	count_label.text = "%d / %d" % [in_deck, owned]
	UIKit.style_label(count_label, "hp", "field_fg", COUNT_STRIP_FONT)
	count_label.position = Vector2.ZERO
	count_label.size = Vector2(CARD_SIZE.x, COUNT_STRIP_H)
	count_label.z_index = 11
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# ── Store metadata on the card_rect directly ──
	card_rect.set_meta("card_id",         card_id)
	card_rect.set_meta("owned",           owned)
	card_rect.set_meta("in_deck",         in_deck)
	card_rect.set_meta("card_rect",       card_rect)
	card_rect.set_meta("count_label",     count_label)

	# ── Visual styling based on ownership ──
	if owned == 0:
		# The placeholder ColorRect is already black — just make it inert.
		card_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# ISSUE #452: the pad / keyboard cursor still lands on it, so the arrows move one slot
		# at a time across the whole grid. Nothing is connected to it, so A / X do nothing here,
		# and _get_hovered_card() refuses it (no zoom of a card the player does not own).
		UIKit.make_nav_tile(card_rect, false, true)
	else:
		card_rect.modulate     = Color.WHITE
		card_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		card_rect.gui_input.connect(_on_card_gui_input.bind(card_rect))
		# Pad / keyboard: A / Space = left click (add a copy), X / Delete = right click (remove).
		UIKit.make_nav_tile(card_rect, true, true)

		if in_deck > 0:
			_apply_selected_animation(card_rect as TextureRect)

	# ── Assemble and add to grid ──
	label_bg.add_child(count_label)
	card_rect.add_child(label_bg)
	grid.add_child(card_rect)


# ─── Card click handling ─────────────────────────────────────────────────────

## Handles mouse input on a card image.
## Left click  = add one copy to deck
## Right click = remove one copy from deck
func _on_card_gui_input(event: InputEvent, card_node: Control) -> void:
	if not event is InputEventMouseButton:
		return
	# TOUCH: a LEFT click adds on RELEASE, not on press - so a long press (touch preview,
	# Touch_Gestures.gd) can show the card without adding a copy: that gesture swallows the
	# release. The right click (remove a copy) still acts on press.
	if (event.button_index == MOUSE_BUTTON_LEFT) == event.pressed:
		return
	# A left release only counts over the card (a gesture moves its release off-screen).
	if event.button_index == MOUSE_BUTTON_LEFT and not Rect2(Vector2.ZERO, card_node.size).has_point(event.position):
		return

	var card_id   : String     = card_node.get_meta("card_id")
	var owned     : int        = card_node.get_meta("owned")
	var in_deck   : int        = card_node.get_meta("in_deck")
	var card_rect : TextureRect = card_node.get_meta("card_rect")
	var label     : Label      = card_node.get_meta("count_label")

	# Determine the max copies allowed using name-based group limits
	var max_allowed : int = _get_max_for_card(card_id, owned)

	if event.button_index == MOUSE_BUTTON_LEFT:
		# ── Add a copy ──
		if in_deck >= max_allowed:
			return     # already at limit for this card

		in_deck += 1
		total_deck_count += 1
		deck_cards[card_id] = in_deck

		# Update the name-group counter
		var group_key := _get_name_group(card_id)
		deck_name_counts[group_key] = deck_name_counts.get(group_key, 0) + 1

		card_node.set_meta("in_deck", in_deck)

		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)

		# Start selection animation when the first copy is added
		if in_deck == 1:
			_apply_selected_animation(card_rect)

	elif event.button_index == MOUSE_BUTTON_RIGHT:
		# ── Remove a copy ──
		if in_deck <= 0:
			return     # nothing to remove

		in_deck -= 1
		total_deck_count -= 1

		# Update the name-group counter
		var group_key := _get_name_group(card_id)
		deck_name_counts[group_key] = maxi(deck_name_counts.get(group_key, 0) - 1, 0)

		if in_deck == 0:
			deck_cards.erase(card_id)
			# Stop animation when last copy is removed
			_remove_selected_animation(card_rect)
		else:
			deck_cards[card_id] = in_deck

		card_node.set_meta("in_deck", in_deck)
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)

	else:
		return   # ignore middle-click etc.

	_flash_deck_change(card_rect, event.button_index == MOUSE_BUTTON_LEFT)
	# Update the label and global UI
	label.text = "%d / %d" % [in_deck, owned]
	_update_deck_count_label()
	_refresh_save_button()


# ─── Add / remove flash ─────────────────────────────────────────────────────
## 2026-11-12 (user): a card (or Energy icon) flashes a pale hint of green when a copy goes into the
## deck and red when one comes out, so every click / button press visibly registers. It tints
## self_modulate, which the looping in-deck glow (on modulate) never touches. TWEAKABLE.
const DECK_FLASH_ADD_COL := Color(0.72, 1.0, 0.72)
const DECK_FLASH_CUT_COL := Color(1.0, 0.68, 0.68)
const DECK_FLASH_TIME    := 0.35   # seconds to fade back to normal

func _flash_deck_change(item: CanvasItem, added: bool) -> void:
	if item == null or not is_instance_valid(item):
		return
	var old: Tween = item.get_meta("flash_tween") if item.has_meta("flash_tween") else null
	if old != null and old.is_valid():
		old.kill()
	item.self_modulate = DECK_FLASH_ADD_COL if added else DECK_FLASH_CUT_COL
	var tw := item.create_tween()
	tw.tween_property(item, "self_modulate", Color.WHITE, DECK_FLASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	item.set_meta("flash_tween", tw)


## Every image of `card_id` in the deck viewer flashes (the viewer's add / remove).
func _flash_viewer_card(card_id: String, added: bool) -> void:
	if _viewer_grid == null or not is_instance_valid(_viewer_grid):
		return
	for child in _viewer_grid.get_children():
		if String(child.get_meta("card_id", "")) == card_id and not child.is_queued_for_deletion():
			_flash_deck_change(child as CanvasItem, added)


# ─── Selection animation ────────────────────────────────────────────────────

## Starts a looping glow + scale animation on a card to show it is in the deck.
## Matches the style from cardimage.gd set_selected(true).
func _apply_selected_animation(card_rect: TextureRect) -> void:
	# Kill any existing tween on this card
	var old_tween = card_rect.get_meta("deck_tween") if card_rect.has_meta("deck_tween") else null
	if old_tween:
		old_tween.kill()

	card_rect.pivot_offset = CARD_SIZE / 2.0
	card_rect.modulate     = Color.WHITE

	var tw := create_tween()
	tw.set_loops()
	card_rect.set_meta("deck_tween", tw)

	# Glow brighter + grow slightly, then return to normal — loops forever
	tw.tween_property(card_rect, "modulate", Color.WHITE * 1.4, 0.5)
	tw.parallel().tween_property(card_rect, "scale", Vector2(1.03, 1.03), 0.5)
	tw.tween_property(card_rect, "modulate", Color.WHITE * 1.0, 0.5)
	tw.parallel().tween_property(card_rect, "scale", Vector2(1.0, 1.0), 0.5)


## Stops the selection animation and resets the card to its normal state.
func _remove_selected_animation(card_rect: TextureRect) -> void:
	var tw = card_rect.get_meta("deck_tween") if card_rect.has_meta("deck_tween") else null
	if tw:
		tw.kill()
		card_rect.set_meta("deck_tween", null)
	card_rect.modulate = Color.WHITE
	card_rect.scale    = Vector2(1.0, 1.0)


# ─── Set navigation ─────────────────────────────────────────────────────────

## Move to the next unlocked set (wraps around to the start).
func _on_next_set() -> void:
	if unlocked_indices.is_empty():
		return
	# The arrows are hidden in search-results mode, but a stray keyboard "press" on a focused
	# button would still fire this and blow the results away — ignore it while a search is up.
	if search_active:
		return
	current_unlock_pos = (current_unlock_pos + 1) % unlocked_indices.size()
	_focus_grid_after_build = UIKit.nav_active()   # cursor to the new set's first card, whatever turned it
	_display_current_set()
	# Scroll back to top when switching sets
	_reset_scroll_position()


## Move to the previous unlocked set (wraps around to the end).
func _on_prev_set() -> void:
	if unlocked_indices.is_empty():
		return
	if search_active:
		return
	current_unlock_pos -= 1
	if current_unlock_pos < 0:
		current_unlock_pos = unlocked_indices.size() - 1
	_focus_grid_after_build = UIKit.nav_active()
	_display_current_set()
	_reset_scroll_position()


## Scrolls the scroll container back to the top.
func _reset_scroll_position() -> void:
	var scroll = grid.get_parent()
	if scroll is ScrollContainer:
		scroll.scroll_vertical = 0


# ─── Card search ─────────────────────────────────────────────────────────────
#
# The search button always reads "SEARCH" and always does the same thing: open the filter screen.
# Pressing it while results are on screen brings the screen back with every filter still set, so the
# player can tweak one thing and search again. From there:
#   SEARCH  -> run the (edited) filters and show the new results
#   RESET   -> wipe the filters but stay on the screen, ready to build a fresh search
#   CANCEL  -> clear the search entirely and drop back to normal set browsing
# Escape mirrors CANCEL on the screen, and clears the results when pressed over them; a second
# Escape then leaves the deck builder as usual.
#
# Because the filters have to survive being reopened, the overlay is only HIDDEN after a successful
# search — it is freed when the search is cleared, so the next one starts blank.
#
# Filter semantics: OR within a category, AND between categories, with the name box always ANDed
# on top as a case-insensitive substring. Only cards the player actually owns are ever returned —
# the blacked-out unowned placeholders that appear in the per-set view are skipped entirely.

## True only while the filter screen is actually on screen. A hidden-but-alive overlay means "a
## search is showing and these were its filters", which must not count as open.
func _search_screen_open() -> bool:
	return search_overlay != null and search_overlay.visible


## ISSUE #143 FIX: swaps the scene's background layers between browsing and filtering.
## filtering = true  -> filter_background + filter_border, scroller and right banner hidden
## filtering = false -> back to the browsing pair
## Called from every entry to and exit from the search screen (open / cancel / confirm / clear),
## so a hidden-but-alive overlay (search results showing) correctly counts as NOT filtering.
func _set_filter_chrome(filtering: bool) -> void:
	for node in [background_scroller, top_and_right_border]:
		if node != null and is_instance_valid(node):
			node.visible = not filtering
	for node in [filter_background, filter_border]:
		if node != null and is_instance_valid(node):
			node.visible = filtering


func _on_search_pressed() -> void:
	_open_search_overlay()


func _open_search_overlay() -> void:
	if _search_screen_open():
		return
	if energy_picker_active or deck_viewer_active or load_popup != null:
		return

	# ISSUE #307: a big search may still be building the grid. Let it carry on, but
	# put its input blocker aside so the filter screen is usable on top of it -
	# change the search, clear it, or CANCEL to watch the old one finish.
	_loading_overlay.set_suspended(true)

	# Hide the deck UI behind the search screen, the same way the energy picker does
	_set_ui_visibility(false)
	_set_filter_chrome(true)   # ISSUE #143

	# Reopening after a search: the overlay was only hidden, so showing it again brings back exactly
	# the filters that produced the results currently on screen.
	if search_overlay != null:
		search_overlay.visible = true
		return

	# Build the list of unlocked set_ids in release order — this drives both which set icons the
	# screen shows and which gated filter options (Baby, Stadium, ex, delta...) are available.
	var unlocked_set_ids : Array = []
	for idx in unlocked_indices:
		unlocked_set_ids.append(set_list[idx]["set_id"])

	search_overlay = CardSearchOverlay.new()
	add_child(search_overlay)
	# Keeps the menu cursor on the filter screen while it shows (ignored while hidden).
	InputDevice.push_scope(search_overlay)
	search_overlay.setup(unlocked_set_ids, set_list)
	if UIKit.nav_active():
		search_overlay.focus_first_field.call_deferred()   # cursor on the first field (card name), not Reset
	search_overlay.search_confirmed.connect(_on_search_confirmed)
	search_overlay.search_cancelled.connect(_on_search_cancelled)
	search_overlay.search_reset.connect(_on_search_reset)


## CANCEL / Escape on the search screen — back out to whatever the grid was already showing and KEEP
## the filters. The overlay is hidden rather than freed, so pressing SEARCH again brings back exactly
## the selections the player just backed out of, and a search that is already running stays on screen
## behind it. Escape a second time is what actually clears a search — see the Escape handler.
##
## If RESET was pressed while the screen was up, the search is already gone and the grid still owes a
## redraw; that is done here rather than at the moment of the reset, so its loading overlay doesn't
## flash over the search screen.
func _on_search_cancelled() -> void:
	if search_overlay != null:
		search_overlay.visible = false
	_set_filter_chrome(false)   # ISSUE #143
	_set_ui_visibility(true)
	# ISSUE #307: back to the grid - if the old search is still loading, its blocker returns.
	_loading_overlay.set_suspended(false)

	if _search_grid_stale:
		_search_grid_stale = false
		_restore_set_browsing_chrome()
		_display_current_set()
		_reset_scroll_position()


## SEARCH pressed with at least one filter set. Runs the filter, and only switches the grid over to
## results mode if something actually matched — a search that finds nothing keeps the player on the
## filter screen with their selections intact so they can adjust them.
func _on_search_confirmed(criteria: Dictionary) -> void:
	var results := await _run_search(criteria)

	if results.is_empty():
		# The screen may have been cancelled while the search was running
		if _search_screen_open():
			_show_deck_message("No cards found")
		return

	search_results = results
	search_active  = true
	_refresh_clear_filter_btn()
	# ISSUE #306: these filters are now the ones the grid shows - CANCEL returns to them.
	if search_overlay != null:
		search_overlay.commit_applied()
	# A fresh set of results replaces the grid outright, so any redraw a RESET left owing is moot.
	_search_grid_stale = false

	# Hidden rather than freed, so pressing SEARCH again restores these exact filters
	if search_overlay != null:
		search_overlay.visible = false

	_set_filter_chrome(false)   # ISSUE #143: results are browsing, not filtering
	_set_ui_visibility(true)
	await _display_search_results()


## Drops out of results mode and goes back to browsing the set the player was last on. Also frees the
## filter screen — a cleared search keeps no filters, so the next SEARCH press opens blank.
func _clear_search() -> void:
	_close_search_overlay()
	_set_filter_chrome(false)   # ISSUE #143
	var had_results := _drop_search_results()
	if not (had_results or _search_grid_stale):
		return
	_search_grid_stale = false
	_restore_set_browsing_chrome()
	_display_current_set()
	_reset_scroll_position()


## ISSUE #306: RESET no longer clears anything on its own. It only blanks the
## filter screen; the search showing behind it stays until the player CONFIRMS
## the empty screen (the overlay's SEARCH button reads "CLEAR" then), which is
## what emits search_reset and lands here. RESET then CANCEL puts the old filters
## back and leaves the results alone (the overlay restores its own selections).
func _on_search_reset() -> void:
	_set_ui_visibility(true)
	_clear_search()


## ISSUE #306: the header's "Clear filter" - drop the search and go back to the
## set the player was browsing, exactly as a confirmed RESET does.
func _on_clear_filter_pressed() -> void:
	if not search_active:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	_clear_search()


func _refresh_clear_filter_btn() -> void:
	if _clear_filter_btn != null and is_instance_valid(_clear_filter_btn):
		_clear_filter_btn.visible = search_active


## Forgets the active search without touching the overlay or the grid. Returns false when there was
## no search to forget, so callers can skip the redraw.
func _drop_search_results() -> bool:
	if not search_active:
		return false
	search_active = false
	_refresh_clear_filter_btn()   # ISSUE #306
	search_results.clear()
	_search_load_token += 1        # abort any results build still in flight
	return true


## The set name and the < > switch buttons are hidden while results are showing; bring them back.
func _restore_set_browsing_chrome() -> void:
	set_label.visible = true
	next_btn.visible  = true
	prev_btn.visible  = true
	_set_collection_chip_visible(true)   # ISSUE #390


# ISSUE #390: the "X / X" chip counts ONE set, so it means nothing over search results or the
# deck viewer. Hidden with the < > stepper, back when set browsing resumes.
func _set_collection_chip_visible(on: bool) -> void:
	if _collection_chip != null and is_instance_valid(_collection_chip):
		_collection_chip.visible = on
		print("ISSUE #390 FIX ACTIVE: collection chip visible = ", on)


func _close_search_overlay() -> void:
	if search_overlay == null:
		return
	search_overlay.queue_free()
	search_overlay = null


## Rebuilds whatever the grid is currently meant to be showing. Anything that needs to redraw the
## cards from scratch (loading a different deck, for instance) must go through here rather than
## calling _display_current_set directly, or it would silently drop the player out of their search
## results while the UI still claimed a search was active.
func _refresh_card_grid() -> void:
	if search_active:
		_display_search_results()
	else:
		_display_current_set()


## Walks every unlocked set and returns the {card_id, owned} entries that match the criteria,
## already sorted into the requested order. Unowned cards are never included.
func _run_search(criteria: Dictionary) -> Array:
	# Parsing up to 38 set JSONs plus their owned-card files can take a moment, so block input
	# behind the shared loading overlay exactly like a set load does.
	_loading_overlay.show_for_deck(self)
	await get_tree().process_frame

	var wanted_sets : Array = criteria.get("sets", [])
	var results : Array = []

	for idx in unlocked_indices:
		var set_id : String = set_list[idx]["set_id"]

		# A set filter is an OR within its own category, so a set that isn't listed can be skipped
		# wholesale rather than tested card by card.
		if not wanted_sets.is_empty() and not (set_id in wanted_sets):
			continue

		_ensure_set_metadata_loaded(set_id)
		for card_data in _load_owned_cards_for_set(set_id):
			if int(card_data.get("owned", 0)) <= 0:
				continue
			if _card_matches_search(card_data["card_id"], criteria):
				results.append(card_data)

		if not is_inside_tree():
			_loading_overlay.hide()
			return []
		await get_tree().process_frame

	_sort_search_results(results, criteria.get("sort_chain", [criteria.get("sort", "set")]))
	_loading_overlay.hide()
	return results


## ISSUE #151: true when `haystack` contains ANY of the (already lower-cased) comma-separated
## terms, and also true when there are no terms — an empty list means the player left that box
## blank, which is not a filter. Shared by the name and illustrator boxes so they cannot drift.
func _matches_any_term(haystack: String, terms: Array) -> bool:
	if terms.is_empty():
		return true
	var lower := haystack.to_lower()
	for term in terms:
		if String(term) in lower:
			return true
	return false


## Tests one card against every category. Each category is skipped when the player selected nothing
## in it; when they did select something, the card must match ONE of their choices (OR within the
## category). Every category that is in play must pass (AND between categories).
func _card_matches_search(card_id: String, criteria: Dictionary) -> bool:
	var meta = _get_card_meta(card_id)
	if meta == null:
		return false

	var card_name : String = meta["name"]
	var supertype : String = meta["supertype"]
	var subtypes  : Array  = meta["subtypes"]
	var types     : Array  = meta.get("types", [])

	# Subtype spelling isn't perfectly consistent across the card data — the 8 ex promos in np.json
	# are tagged "EX" rather than "ex", for instance. The rest of the engine already compares these
	# case-insensitively (see is_ex_pokemon / _get_name_group), so the search does too rather than
	# quietly dropping those cards out of every result.
	var subtypes_lower : Array = []
	for st in subtypes:
		subtypes_lower.append(str(st).to_lower())

	# ── Name ── ISSUE #151: one or more COMMA-separated terms, parsed out of the box by
	# CardSearchOverlay.parse_search_terms(). The terms OR together and the result still ANDs with
	# every other category, exactly as the single substring used to. An empty term list means the
	# box was blank (or held only commas), i.e. no name filter at all.
	if not _matches_any_term(card_name, criteria.get("name_terms", [])):
		return false

	# ── Set ── (already filtered per-set in _run_search, kept here so this stays a complete test)
	var wanted_sets : Array = criteria.get("sets", [])
	if not wanted_sets.is_empty() and not (card_id.split("-")[0] in wanted_sets):
		return false

	# ── Card type (supertype) ──
	var wanted_card_types : Array = criteria.get("card_types", [])
	if not wanted_card_types.is_empty() and not (supertype in wanted_card_types):
		return false

	# ── Pokemon type ── only Pokemon carry a "types" array, so this is inherently Pokemon-only
	var wanted_types : Array = criteria.get("types", [])
	if not wanted_types.is_empty():
		var type_hit := false
		for t in types:
			if t in wanted_types:
				type_hit = true
				break
		if not type_hit:
			return false

	# ── Pokemon stage ── Baby cards carry only "Baby", never "Basic", so the four are exclusive
	var wanted_stages : Array = criteria.get("stages", [])
	if not wanted_stages.is_empty() and not _any_subtype_matches(subtypes_lower, wanted_stages):
		return false

	# ── Trainer sub type ──
	var wanted_trainer_subs : Array = criteria.get("trainer_subs", [])
	if not wanted_trainer_subs.is_empty() and not _any_subtype_matches(subtypes_lower, wanted_trainer_subs):
		return false

	# ── Pokemon sub type ──
	var wanted_pokemon_subs : Array = criteria.get("pokemon_subs", [])
	if not wanted_pokemon_subs.is_empty():
		if not _card_matches_pokemon_sub(card_name, subtypes_lower, types, wanted_pokemon_subs):
			return false

	# ── Rarity ── a whole-card property, so this applies to Trainers and Energy too
	var wanted_rarities : Array = criteria.get("rarities", [])
	if not wanted_rarities.is_empty():
		if not _card_matches_rarity(str(meta.get("rarity", "")), wanted_rarities):
			return false

	# ── Has Power / Body ── ISSUE #142. A whole-card property like rarity, so it is NOT restricted
	# to Pokemon: the Claw Fossil / Root Fossil Trainers carry a real Poké-Body and must match.
	var wanted_powers : Array = criteria.get("powers", [])
	if not wanted_powers.is_empty():
		if not _card_matches_power(meta, wanted_powers):
			return false

	# ── Illustrator ── ISSUE #145, and ISSUE #151's comma terms, exactly like the name box above.
	if not _matches_any_term(str(meta.get("artist", "")), criteria.get("illus_terms", [])):
		return false

	# ── Effects ── 2026-11-23. A whole-card property like rarity (no supertype lock). The picker's
	# MATCH ANY/ALL and FOUND ON choices ride along in the criteria.
	var wanted_effects : Array = criteria.get("effects", [])
	if not wanted_effects.is_empty():
		if not _card_matches_effect(card_id, wanted_effects,
				str(criteria.get("effect_mode", "any")), int(criteria.get("effect_scope", 7))):
			return false

	return true


## True when any of the wanted subtype names is on the card. `subtypes_lower` is the card's subtype
## list already lowercased; the wanted names come from the search screen's option tables in their
## display casing, so they're lowered here to meet it.
func _any_subtype_matches(subtypes_lower: Array, wanted: Array) -> bool:
	for want in wanted:
		if str(want).to_lower() in subtypes_lower:
			return true
	return false


## The Pokemon sub types aren't all plain subtype lookups:
##   ex       — a real "ex" subtype
##   shining  — the Neo "Shining <name>" cards AND the later gold Star cards, which the search
##              screen deliberately groups under one icon
##   delta    — the delta symbol in the printed name, matching card_object.is_delta()
##   dualtype — more than one entry in the card's "types" array (Psychic/Metal Metagross,
##              Water/Darkness Team Aqua's Kyogre, and so on)
func _card_matches_pokemon_sub(card_name: String, subtypes_lower: Array, types: Array, wanted: Array) -> bool:
	for key in wanted:
		match key:
			"ex":
				if "ex" in subtypes_lower:
					return true
			"shining":
				if card_name.begins_with("Shining ") or "star" in subtypes_lower:
					return true
			"delta":
				if "δ" in card_name:
					return true
			"dualtype":
				if types.size() > 1:
					return true
	return false


## ISSUE #142: does the card carry the kind of ability the player asked for? Both flags are
## precomputed in _ensure_set_metadata_loaded, so this is two dictionary reads.
##
## OR within the row, matching every other filter category on the screen — ticking both POWER and
## BODY finds cards with either, not only the handful that have both.
func _card_matches_power(meta: Dictionary, wanted: Array) -> bool:
	for key in wanted:
		match key:
			"power":
				if bool(meta.get("has_power", false)):
					return true
			"body":
				if bool(meta.get("has_body", false)):
					return true
	return false


## Maps a card's printed rarity onto the four buckets the search screen offers.
##
## The data holds ten distinct rarity strings. Common / Uncommon / Rare map one-to-one; "holorare"
## takes everything else beginning with "Rare" — Rare Holo, Rare Holo EX, Rare Holo Star,
## Rare Shining and Rare Secret (the secret rares are all holofoil cards). Matching on the prefix
## rather than a fixed list means any new Rare variant lands in the holo bucket automatically.
##
## Two groups deliberately match NO bucket, because they carry no rarity symbol on the card:
## the 94 "Promo" cards (basep + np) and the 48 with no rarity at all (basic Energy in
## base1/gym1/gym2/neo1/ecard1, plus all 18 Southern Islands cards).
func _card_matches_rarity(card_rarity: String, wanted: Array) -> bool:
	var r := card_rarity.to_lower()
	if r == "":
		return false

	for key in wanted:
		match key:
			"common":
				if r == "common":
					return true
			"uncommon":
				if r == "uncommon":
					return true
			"rare":
				if r == "rare":
					return true
			"holorare":
				if r.begins_with("rare") and r != "rare":
					return true
	return false


## Card-effect matching for the search's EFFECTS row. The tags are generated per card by
## Scripts/Utilities/card_effect_tags_build.py; see Card_Effect_Tags.gd for mode / scope.
const _EffectTags = preload("res://Scripts/Global_Scripts/Card_Effect_Tags.gd")

func _card_matches_effect(card_id: String, wanted_effects: Array, mode: String = "any",
		scope: int = 7) -> bool:
	return _EffectTags.matches(card_id, wanted_effects, mode, scope)


## ISSUE #226: the order the Pokemon energy types sort in when sort_mode is
## "type". Anything not in this list (a Trainer, an Energy card, an unrecognised
## type) sorts after every Pokemon — see _search_type_key.
const TYPE_SORT_ORDER := ["Grass", "Fire", "Water", "Lightning", "Psychic",
	"Fighting", "Colorless", "Darkness", "Metal"]


## "set"  — release order, then card number within each set (what browsing a set already looks like)
## "name" — grouped by card name, then release order and card number within each name
## "type" — ISSUE #226: Pokemon first, bucketed by energy type in TYPE_SORT_ORDER,
##          then Trainers, then Energy cards. Within a bucket it falls back to the
##          same release-order tiebreak as "set".
## `chain` is the player's sort picks, newest first: the first key sorts, each later key
## breaks the ties left by the ones before it, and set + card number settles the rest.
## Keys: "set", "name", "type", "owned" (most owned first).
func _sort_search_results(results: Array, chain: Array) -> void:
	# Position of each set in the dictionary's release order, so sorting never has to search the list
	var set_order : Dictionary = {}
	for i in range(set_list.size()):
		set_order[set_list[i]["set_id"]] = i
	results.sort_custom(func(a, b):
		for key in chain:
			match String(key):
				"type":
					var ka : int = _search_type_key(a["card_id"])
					var kb : int = _search_type_key(b["card_id"])
					if ka != kb:
						return ka < kb
				"name":
					var name_a : String = _search_card_name(a["card_id"])
					var name_b : String = _search_card_name(b["card_id"])
					if name_a != name_b:
						return name_a.naturalnocasecmp_to(name_b) < 0
				"owned":
					var oa : int = int(a.get("owned", 0))
					var ob : int = int(b.get("owned", 0))
					if oa != ob:
						return oa > ob
				"set":
					var sa : int = _search_sort_key(a["card_id"], set_order)
					var sb : int = _search_sort_key(b["card_id"], set_order)
					if sa != sb:
						return sa < sb
		return _search_sort_key(a["card_id"], set_order) < _search_sort_key(b["card_id"], set_order)
	)


## ISSUE #226: the sort bucket for "type". Pokemon take their first listed energy
## type's index (0-8), Trainers 100 and Energy cards 200, so the three supertypes
## never interleave. A card with no metadata sorts last rather than crashing.
##
## "first listed type" is deliberate: a dual-type or delta Pokemon files under the
## type printed first on the card, which is how the player reads it.
func _search_type_key(card_id: String) -> int:
	var meta = _get_card_meta(card_id)
	if meta == null:
		return 900
	var supertype := String(meta.get("supertype", ""))
	if supertype == "Trainer":
		return 100
	if supertype == "Energy":
		return 200
	var types: Array = meta.get("types", [])
	if types.is_empty():
		return 99
	var idx := TYPE_SORT_ORDER.find(String(types[0]))
	return idx if idx >= 0 else 99


## Packs a card's set position and card number into one comparable integer so both sorts can share
## the same "release order, then card number" tiebreak.
func _search_sort_key(card_id: String, set_order: Dictionary) -> int:
	var parts := card_id.split("-")
	var set_idx : int = set_order.get(parts[0], 9999)
	# Card numbers aren't always plain integers (e.g. "H12" in the e-Card sets), so strip to digits
	# and fall back to 0 — same-numbered oddities then just keep their file order.
	var num_text := "" if parts.size() < 2 else parts[1]
	var digits := ""
	for c in num_text:
		if c >= "0" and c <= "9":
			digits += c
	var num : int = 0 if digits == "" else int(digits)
	# Letter-prefixed numbers (the e-Card "H" holos, ex10's Unown letters) sort ahead of every plain
	# number, matching their place at the front of the set file.
	if num_text != "" and not (num_text[0] >= "0" and num_text[0] <= "9"):
		return set_idx * 100000 + num
	return set_idx * 100000 + 1000 + num


func _search_card_name(card_id: String) -> String:
	var meta = _get_card_meta(card_id)
	return "" if meta == null else meta["name"]


## Fills the grid with the search results. Mirrors _display_current_set, but batches whole rows per
## frame because a broad search can return the player's entire collection.
func _display_search_results() -> void:
	_set_collection_chip_visible(false)   # ISSUE #390
	_loading_overlay.show_for_deck(self)

	_search_load_token += 1
	var token := _search_load_token

	# The loading overlay deliberately leaves the top strip of the screen clickable, and the search
	# button lives up there — so a set grid can still be building one-card-per-frame when we get
	# here. Blanking _loading_set_id makes that loop bail on its next iteration instead of dribbling
	# its remaining cards into the results grid we're about to fill.
	_loading_set_id = ""

	_clear_grid()
	_reset_scroll_position()

	# Start the results' images loading on background threads before drawing any.
	var result_paths : Array = []
	for card_data in search_results:
		if int(card_data.get("owned", 0)) > 0:
			result_paths.append(_small_card_image_path(String(card_data["card_id"])))
	# The first screenful starts now; the rest (a broad search can be the whole
	# collection) is queued so starting the loads never hitches a frame.
	SceneCache.prewarm_card_textures(result_paths.slice(0, SEARCH_PREWARM_NOW), true)
	SceneCache.prewarm_card_textures(result_paths.slice(SEARCH_PREWARM_NOW))
	SceneCache.start_build_budget()

	for card_data in search_results:
		# The player cleared the search (or started another) while this build was still running
		if token != _search_load_token:
			return
		if not is_inside_tree():
			return

		_add_card_to_grid(card_data)
		await SceneCache.yield_if_over_budget()

	_loading_overlay.hide()


# ─── Shared confirm popup ────────────────────────────────────────────────────

## The one styled Yes/No confirm on this screen. `confirm_label` names the destructive button
## ("Empty", "Delete"); `on_confirm` runs after the popup closes, so the callback never has to
## think about tearing it down. Cancel is green and confirm is red, matching the main menu's quit
## dialog — the whole game asks destructive questions the same way.
##
## Keyboard is handled in _input(): accept runs the action, cancel backs out. Layer 110 puts it
## above the load popup (100), which is where the Delete confirm is raised from.
func _show_confirm_popup(message: String, confirm_label: String, on_confirm: Callable,
		cancel_label: String = "Cancel", on_cancel: Callable = Callable(),
		confirm_variant: String = "danger") -> void:
	if confirm_popup != null and is_instance_valid(confirm_popup):
		return

	_confirm_action = on_confirm
	_confirm_cancel = on_cancel

	confirm_popup = CanvasLayer.new()
	confirm_popup.layer = 110
	add_child(confirm_popup)

	# Dim the screen behind the popup
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.78)
	overlay.anchor_right  = 1.0
	overlay.anchor_bottom = 1.0
	confirm_popup.add_child(overlay)

	# Centered panel
	var panel := UIKit.make_modal_panel()
	panel.custom_minimum_size = Vector2(560, 240)
	panel.anchor_left   = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -280
	panel.offset_top    = -120
	panel.offset_right  = 280
	panel.offset_bottom = 120
	confirm_popup.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vbox)

	var msg := Label.new()
	msg.text = message
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(500, 0)
	msg.add_theme_font_size_override("font_size", 24)
	vbox.add_child(msg)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 20)
	vbox.add_child(btn_row)

	var yes_btn := Button.new()
	yes_btn.text = confirm_label
	yes_btn.custom_minimum_size = Vector2(150, 48)
	yes_btn.add_theme_font_size_override("font_size", 22)
	# Destructive for "Empty" / "Delete"; draft mode's "happy with this deck?" is primary.
	UIKit.style_button(yes_btn, confirm_variant)
	yes_btn.pressed.connect(_run_confirm_action)
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = cancel_label
	no_btn.custom_minimum_size = Vector2(150, 48)
	no_btn.add_theme_font_size_override("font_size", 22)
	UIKit.style_button(no_btn, "negative")   # ISSUE #292
	no_btn.pressed.connect(_cancel_confirm_popup)
	btn_row.add_child(no_btn)


## No / Cancel / Escape: close the popup, then run its on_cancel (if it has one).
func _cancel_confirm_popup() -> void:
	var cb := _confirm_cancel
	_close_confirm_popup()
	if cb.is_valid():
		cb.call()


## Closes the popup FIRST, then runs the action — so a callback that opens another popup (delete
## re-opening the refreshed load list) can't collide with the one being torn down.
func _run_confirm_action() -> void:
	var cb := _confirm_action
	_close_confirm_popup()
	if cb.is_valid():
		cb.call()


func _close_confirm_popup() -> void:
	_confirm_action = Callable()
	_confirm_cancel = Callable()
	if confirm_popup != null:
		confirm_popup.queue_free()
		confirm_popup = null


# ─── Empty deck ──────────────────────────────────────────────────────────────

## Asks the player to confirm before wiping the entire deck.
## Emptying a full 60-card deck by an accidental click is painful, so we gate
## the destructive action behind a Yes/No popup.
func _on_empty_deck_pressed() -> void:
	# Nothing to clear, and don't stack popups
	if total_deck_count == 0 or confirm_popup != null:
		return
	_show_confirm_popup("Empty the entire deck?\nThis cannot be undone.", "Empty", _do_empty_deck)


## Clears the entire deck — resets all in-deck counts to 0.
func _do_empty_deck() -> void:
	deck_cards.clear()
	deck_name_counts.clear()
	total_deck_count = 0
	deck_name_edit.text = ""
	_update_deck_count_label()
	_refresh_save_button()

	# Refresh every card in the current grid to remove animations and counts
	for card_rect in grid.get_children():
		var label     : Label       = card_rect.get_meta("count_label", null)
		var owned     : int         = card_rect.get_meta("owned", 0)

		if label == null:
			continue

		card_rect.set_meta("in_deck", 0)
		label.text = "0/" + str(owned)

		# Only remove animation from owned cards — unowned cards must stay dark
		if owned > 0:
			_remove_selected_animation(card_rect)
		# Unowned cards keep their darkened modulate untouched

	# Also reset the energy icon labels and animations
	_refresh_energy_icons_from_deck()


# ─── Save ────────────────────────────────────────────────────────────────────

## Saves the current deck to a JSON file and updates player_data.json.
func _on_save_pressed() -> void:
	# ISSUE #87 FIX: every reason a save can be refused now produces a visible floating message instead
	# of the button silently doing nothing. The size checks used to be duplicated here (and hardcoded to
	# != DECK_SIZE, ignoring the debug-mode relaxation) — they all live in _deck_save_blocker() now.
	var blocker := _deck_save_blocker()
	if blocker != "":
		_show_deck_message(blocker)
		return

	if _draft_mode:
		_ask_draft_confirm()
		return

	if not _is_deck_dirty():
		_show_deck_message("No changes to save")
		return

	_write_deck_save()

	# ISSUE #308: the screen stays put after a save, so say that it worked.
	_show_deck_message(MSG_SAVED_TEXT, MSG_SAVED_COLOUR)


## Writes the deck under the typed name and makes it the active deck.
func _write_deck_save() -> void:
	var display_name := deck_name_edit.text.strip_edges()

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	# Write the deck file
	_save_deck_file(display_name)

	# Update player_data.json with the new deck name and last set loaded
	_save_player_data(display_name)

	current_deck_name = display_name
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	# Snapshot the deck so dirty-tracking knows this is the saved state
	_snapshot_deck_state()

	# Disable save button after saving (dirty check will return false)
	_refresh_save_button()


## Draft mode's save: show the whole deck, then ask. Yes saves and goes back to Olly;
## No closes the deck view and leaves the player building.
func _ask_draft_confirm() -> void:
	_on_view_deck_pressed()
	_show_confirm_popup(DRAFT_CONFIRM_TEXT, "Yes", _finish_draft, "No", _draft_keep_editing, "primary")


func _draft_keep_editing() -> void:
	if deck_viewer_active:
		_close_deck_viewer()


func _finish_draft() -> void:
	_write_deck_save()
	var back := GameState.draft_deck_return_scene
	GameState.draft_deck_return_scene = ""
	SoundManagerScript.stop_bgm()
	SceneCache.change_scene(back)


## Debug mode only: writes the deck into Opponent_Deck_Data under the typed name,
## overwriting any opponent deck of that name. Leaves the player's active deck and
## dirty-tracking alone, and skips the "no changes" check so a just-loaded
## opponent deck can be re-saved under a new name.
func _on_save_as_opponent_pressed() -> void:
	var blocker := _deck_save_blocker()
	if blocker != "":
		_show_deck_message(blocker)
		return
	var display_name := deck_name_edit.text.strip_edges()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	_save_deck_file(display_name, OPPONENT_DECKS_FOLDER)
	_show_deck_message("Saved to opponent decks", MSG_SAVED_COLOUR)


## Writes the current deck_cards dictionary to a JSON file in the
## playerdecks folder (or `folder`).  Used both by the main "save deck" button and
## by the energy style picker when it swaps energy card IDs.
func _save_deck_file(file_name: String, folder: String = PLAYER_DECKS_FOLDER) -> void:
	var deck_array : Array = []
	for card_id in deck_cards:
		deck_array.append({
			"id": card_id,
			"count": deck_cards[card_id]
		})

	# Sort by card ID for consistent file output
	deck_array.sort_custom(func(a, b): return a["id"] < b["id"])

	var deck_path := folder + file_name + ".json"
	var deck_file := FileAccess.open(deck_path, FileAccess.WRITE)
	if deck_file == null:
		push_error("DeckBuild: cannot write " + deck_path)
		return
	deck_file.store_string(JSON.stringify(deck_array, "\t"))
	deck_file.close()


## Updates player_data.json — writes the active deck name and last set viewed.
func _save_player_data(deck_file_name: String) -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("DeckBuild: cannot read " + PLAYER_DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()

	if not data is Dictionary:
		return

	data["deck"] = deck_file_name
	# Store the current set's ID so we return here next time
	var set_idx = unlocked_indices[current_unlock_pos]
	data["last_set_loaded"] = set_list[set_idx]["set_id"]

	if not GameState.write_text_atomic(PLAYER_DATA_PATH, JSON.stringify(data, "\t")):   # AUDIT 2026-11-24: safe save
		push_error("DeckBuild: cannot write " + PLAYER_DATA_PATH)
		return


# ─── Cancel ──────────────────────────────────────────────────────────────────

## ISSUE #229: leaving with unsaved deck changes now asks first.
##
## _is_deck_dirty() already exists and drives the Save button's colour, so the
## screen has always known this — it just never used it on the way out. Both exits
## come through here: the Cancel button and the Escape key (see _input, which calls
## this last once every overlay has had its chance to close).
func _on_cancel_pressed() -> void:
	if _draft_mode:
		return   # the draft deck has to be saved; there is no leaving without it
	if _is_deck_dirty():
		_show_confirm_popup(
			"You have unsaved changes.
Are you sure you want to leave?",
			"Leave", _do_leave_deck_builder)
		return
	_do_leave_deck_builder()


## The actual exit, once the unsaved-changes question (if any) has been answered.
func _do_leave_deck_builder() -> void:
	_save_last_set_loaded()
	# ISSUE #446: back to the escape menu keeps the shared menu track running.
	var into_menu: bool = GameState.menu_overlay_host != null and is_instance_valid(GameState.menu_overlay_host)
	if not into_menu:
		SoundManagerScript.stop_bgm()
	if GameState.close_sub_menu(): return   # ISSUE #53: map is still loaded behind us — just pop this overlay
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


## Writes only last_set_loaded to player_data.json without touching deck name.
func _save_last_set_loaded() -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary:
		return

	var set_idx = unlocked_indices[current_unlock_pos]
	data["last_set_loaded"] = set_list[set_idx]["set_id"]

	GameState.write_text_atomic(PLAYER_DATA_PATH, JSON.stringify(data, "\t"))   # AUDIT 2026-11-24: safe save


# ─── Input handling (Escape + Shift zoom) ───────────────────────────────────

## Handles global keyboard input for the deck build screen.
## - Escape: backs out one layer — closes whichever popup/overlay is on top
##   (load-deck, zoom, deck viewer, energy picker, search screen, search results)
##   and returns to normal deck-building mode; only an Escape with nothing open
##   leaves for the menu
## - Shift press: zooms into the hovered card's large image
## - Shift release: closes the zoom overlay and restores UI
func _input(event: InputEvent) -> void:
	if walkthrough_active:
		return   # ISSUE #350: Olly's intro is driving this screen
	if event is InputEventMouseButton and event.pressed:
		_update_composition_panel()

	# The rename box owns the keys while it is up, but it owns them by GETTING OUT OF THE WAY:
	# only Escape is consumed (to close it), and every other key returns unhandled so the LineEdit
	# still receives it. Two things break if this branch is written the usual way —
	#   - consuming everything would stop the player typing at all, since _input runs before GUI
	#     input and set_input_as_handled() would starve the LineEdit;
	#   - treating accept as "confirm" would make the SPACE BAR rename the deck, because
	#     UIInput.is_accept() counts Space and deck names contain spaces. Enter is handled by the
	#     LineEdit's own text_submitted signal instead.
	# Shift is the card-preview key further down this function, and it is also how you type a
	# capital letter — the early return is what stops a preview opening behind the box.
	if rename_popup != null and is_instance_valid(rename_popup):
		if UIInput.is_cancel(event):
			get_viewport().set_input_as_handled()
			_close_rename_popup()
		return

	# The "Empty the entire deck?" confirm owns the keys while it is up: accept
	# empties the deck, cancel backs out. Without this, Escape fell straight through
	# to _on_cancel_pressed() and left the deck builder with the popup still open,
	# and Space started a card preview behind it.
	if confirm_popup != null and is_instance_valid(confirm_popup):
		# A keyboard / pad player whose cursor is on one of the popup's buttons presses THAT
		# button - otherwise A on "Cancel" would empty / delete the deck.
		var focus_owner: Control = get_viewport().gui_get_focus_owner()
		if UIInput.is_accept(event) and UIKit.nav_active() and focus_owner is BaseButton \
				and confirm_popup.is_ancestor_of(focus_owner):
			return
		if UIInput.is_accept(event):
			get_viewport().set_input_as_handled()
			_run_confirm_action()
		elif UIInput.is_cancel(event):
			get_viewport().set_input_as_handled()
			_cancel_confirm_popup()
		return

	# ── Caps Lock / pad left stick in: the controls help panel ──
	# Not over the load popup, the search screen or while the deck name is being typed. Once
	# open, the panel (a child of this screen) takes every press first, including the one
	# that closes it.
	if UIInput.is_help_toggle(event):
		if load_popup == null and not _search_screen_open() and not deck_name_edit.has_focus() \
				and not OnScreenKeyboard.is_open():
			get_viewport().set_input_as_handled()
			if is_zoomed:
				zoom_held = false
				_hide_zoom()
			MenuHelp.open_controls(self, HELP_TITLE, HELP_ROWS_KM, HELP_ROWS_PAD, false)
		return

	# ── Cancel / Escape ──
	# Backs out exactly ONE layer per press: whichever popup or overlay is on top
	# closes and drops the player back into normal deck-building mode, and only an
	# Escape with nothing open leaves for the menu. Ordered topmost-first, so the
	# load popup — a modal CanvasLayer sitting above everything else — takes the
	# press before the overlays underneath it.
	# UIInput rather than a keycode test, so pad B backs out too (see UI_Input.gd).
	if UIInput.is_cancel(event):
		# Consumed up front: _on_cancel_pressed() at the bottom tears this screen
		# down, after which get_viewport() is no longer safe to call (ISSUE #52).
		get_viewport().set_input_as_handled()
		# Load-deck popup — same as pressing its Cancel button. Without this the
		# press fell straight through to _on_cancel_pressed() and left the deck
		# builder entirely, with the popup still open on the way out.
		if load_popup != null and is_instance_valid(load_popup):
			_close_load_popup()
			return
		# If zoomed in, close the zoom instead of leaving the scene
		if is_zoomed:
			# Drop the hold too, or _process would immediately re-open the preview (ISSUE #13)
			zoom_held = false
			_hide_zoom()
			return
		# If the deck viewer is open, close it
		if deck_viewer_active:
			_close_deck_viewer()
			return
		# If the energy picker is open, close it (same as pressing cancel)
		if energy_picker_active:
			_on_energy_picker_cancel()
			return
		# Search screen open — same as pressing its CANCEL button
		if _search_screen_open():
			# The effect picker sits on top of the search screen: Escape closes just the picker.
			if search_overlay.effects_picker_open():
				search_overlay.close_effects_picker()
				return
			# ISSUE #306: through the overlay's own CANCEL, so a RESET is undone too.
			search_overlay._on_cancel_pressed()
			return
		# Showing search results — the first Escape drops back to normal set browsing,
		# a second one then leaves the deck builder as usual
		if search_active:
			_clear_search()
			return
		_on_cancel_pressed()
		return

	# ── Page Up / Page Down, pad LT / RT: previous / next card set ──
	# Only while plainly browsing a set (no overlay, popup or search results up).
	var step := UIInput.page_step(event)
	if step != 0:
		if load_popup == null and not deck_viewer_active and not energy_picker_active \
				and not _search_screen_open() and not search_active and not is_zoomed:
			get_viewport().set_input_as_handled()
			_focus_grid_after_build = UIKit.nav_active()
			if step > 0:
				_on_next_set()
			else:
				_on_prev_set()
		return

	# ── Hold-to-preview ──
	# Shift, not Space. Space is the accept key, so the old binding fought with it: an
	# unhandled press fell through to "ui_accept" and re-pressed whichever button last had
	# focus, and it had to be consumed to stop that. Shift has no other job on this screen,
	# so nothing needs consuming and typing in the name box is unaffected.
	# Above the InputEventKey guard below so the pad shoulder button reaches it too.
	if UIInput.is_zoom_start(event):
		# Don't preview if a popup or picker is open, or the deck name field has focus
		if load_popup != null:
			return
		if energy_picker_active:
			return
		# ISSUE #153: the deck viewer used to block the preview outright. It is allowed now — the
		# viewer's cards carry card_id metadata and are hoverable, so the same hold-Shift preview
		# the main grid uses works over them. Escape still closes the preview before the viewer
		# (see the cancel chain above), so the two back out one layer at a time.
		if _search_screen_open():
			return          # typing in the search name box must not trigger the preview
		if deck_name_edit.has_focus():
			return
		zoom_held = true
		_refresh_hover_preview()
		return
	if UIInput.is_zoom_end(event):
		zoom_held = false
		_hide_zoom()
		return


## ISSUE #13: while the zoom key is held, keep the preview locked to whatever card the mouse is over.
## The is_zoom_held() re-check is for the one case the key events miss — alt-tabbing away with the
## key down eats the release, which would otherwise leave the preview stuck open.
func _process(_delta: float) -> void:
	if not zoom_held:
		return
	if not UIInput.is_zoom_held():
		zoom_held = false
		_hide_zoom()
		return
	_refresh_hover_preview()


## Shows the hovered card, swapping the image when the hover moves to a different card.
##
## ISSUE #102: this used to hide the preview the instant the mouse was over nothing. Sliding between
## two adjacent cards crosses the few pixels of grid separation, so the overlay was torn down and
## rebuilt on every crossing — one frame of the bright deck-builder UI showing through, read as a
## white flash. While the key is held the preview is now STICKY: it only ever changes to another
## card, never back to nothing. Releasing the key is the only thing that closes it.
func _refresh_hover_preview() -> void:
	var card := _get_hovered_card()
	if card == zoomed_card:
		return
	if card == null:
		return   # mouse is in the gap between cards (or off the grid) — hold the current preview
	_show_zoom(card)


# ─── Card zoom ──────────────────────────────────────────────────────────────

## Returns the card TextureRect under the mouse cursor, or null if none.
## Uses Godot's built-in gui_get_hovered_control() which returns whichever
## Control node the mouse is currently over. Because the mouse might land
## on a child node (the count label, its ColorRect background, etc.) rather
## than the card TextureRect itself, we walk up the node tree looking for
## a node that carries our "card_id" metadata — that's the actual card.
func _get_hovered_card() -> TextureRect:
	# The focused card while on the keyboard / pad, else the one under the mouse.
	var hovered = UIKit.pointer_control(self)
	if hovered == null:
		return null
	# Walk up to 5 parents looking for our card_id metadata
	var node = hovered
	for i in range(5):
		if node == null:
			return null
		if node.has_meta("card_id"):
			# ISSUE #452: an unowned slot can hold the cursor now, but never opens the zoom.
			if int(node.get_meta("owned", 1)) <= 0:
				return null
			return node as TextureRect
		node = node.get_parent()
	return null


## Shows the enlarged view of the given card.
## Creates a CanvasLayer overlay (layer 150, above everything including the
## load popup at layer 100) holding a CardDetailPanel: the card art down the
## left-hand half, and every piece of the card's data broken into its own
## message box down the right. The panel paints its own scrolling field, so
## there is no backdrop here to paint over it. See Card_Detail_Panel.gd.
func _show_zoom(card_rect: TextureRect) -> void:
	var card_id : String = card_rect.get_meta("card_id")
	zoomed_card = card_rect

	# ISSUE #102 FIX ACTIVE: an overlay is already up (the player slid onto another card while holding
	# the zoom key) — hand the new card to the live panel. Freeing and rebuilding the CanvasLayer let
	# the bright UI underneath show through for a frame, which is the white flash between cards.
	if is_zoomed and detail_panel != null and is_instance_valid(detail_panel):
		detail_panel.show_card(card_id)
		detail_panel.retarget(card_rect)
		return

	is_zoomed = true

	# Build the overlay — CanvasLayer renders above everything at layer 150
	zoom_overlay = CanvasLayer.new()
	zoom_overlay.layer = 150
	add_child(zoom_overlay)

	detail_panel = CardDetailPanel.new()
	zoom_overlay.add_child(detail_panel)
	detail_panel.show_card(card_id)
	detail_panel.open_from(card_rect)


## Removes the zoom overlay and restores all UI elements.
func _hide_zoom() -> void:
	if not is_zoomed:
		return

	is_zoomed = false
	zoomed_card = null
	# The panel plays its close animation and frees the overlay itself.
	if detail_panel != null and is_instance_valid(detail_panel):
		detail_panel.close_and_free()
	elif zoom_overlay != null:
		zoom_overlay.queue_free()
	detail_panel = null
	zoom_overlay = null



# ─── UI helpers ──────────────────────────────────────────────────────────────

## Updates the "XX/60" label in the top bar.
func _update_deck_count_label() -> void:
	deck_count_label.text = "%d / %d" % [total_deck_count, DECK_SIZE]
	_refresh_deck_count_chip()
	_update_composition_panel()






## Hides or shows all UI elements so overlays (deck viewer, energy picker) can
## take over the full screen without interference from the main deck-build UI.
func _set_ui_visibility(visible_flag: bool) -> void:
	var scroll = grid.get_parent()
	var nodes_to_toggle := [
		scroll,
		save_btn,
		cancel_btn,
		empty_btn,
		load_btn,
		next_btn,
		prev_btn,
		set_label,
		deck_name_edit,
		# ISSUE #183: deck_count_label is permanently hidden — the sidebar pill
		# replaced it. Leaving it in this list made every return from the deck
		# viewer or the search screen show the old 61px "XX / XX" back in the
		# middle of the screen.
		view_deck_btn,
		search_btn,
		_collection_chip,   # ISSUE #390: the "X / X" set-progress chip hides with the set chrome
	]
	if _save_opp_btn != null:
		nodes_to_toggle.append(_save_opp_btn)
	if _load_opp_btn != null:
		nodes_to_toggle.append(_load_opp_btn)
	if _load_theme_btn != null:
		nodes_to_toggle.append(_load_theme_btn)
	if _energy_style_btn_shown:
		nodes_to_toggle.append(change_energy_btn)

	for energy_type in ENERGY_TYPES:
		nodes_to_toggle.append(energy_icons[energy_type])
		nodes_to_toggle.append(energy_labels[energy_type])

	# The two sidebar panels and every row inside the composition box.
	nodes_to_toggle.append_array(_energy_panel_nodes)
	for key in _comp_rows:
		var row: Dictionary = _comp_rows[key]
		nodes_to_toggle.append(row["count"])
		nodes_to_toggle.append(row["meter"])
		nodes_to_toggle.append(row["name"])
	if _comp_panel != null:
		nodes_to_toggle.append(_comp_panel)
	if _comp_heading != null:
		nodes_to_toggle.append(_comp_heading)
	if _deck_count_chip_holder != null and is_instance_valid(_deck_count_chip_holder):
		nodes_to_toggle.append(_deck_count_chip_holder)   # ISSUE #188

	for node in nodes_to_toggle:
		if node != null and is_instance_valid(node):
			node.visible = visible_flag

	# In search-results mode the grid isn't showing a single set, so the < > switch buttons stay
	# hidden even when the rest of the UI is being restored.
	# ISSUE #150 FIX: the set NAME label no longer hides with them — it stays up and reads
	# SEARCH_MODE_LABEL instead, so the screen says why it isn't showing a set. _display_current_set()
	# writes the real set name back over it the moment browsing resumes.
	if visible_flag and search_active:
		set_label.visible = true
		set_label.text    = SEARCH_MODE_LABEL
		next_btn.visible  = false
		prev_btn.visible  = false
		_set_collection_chip_visible(false)   # ISSUE #390

	# ISSUE #306: "Clear filter" hides with the rest, and comes back only while a search shows.
	if _clear_filter_btn != null and is_instance_valid(_clear_filter_btn):
		_clear_filter_btn.visible = visible_flag and search_active


## Called every time the player types or deletes in the deck name field.
## text_changed passes the new text as an argument but we just need to
## re-evaluate whether the save button should be enabled or disabled.
func _on_deck_name_changed(_new_text: String) -> void:
	_refresh_save_button()


# ─── Floating message (ISSUE #87) ────────────────────────────────────────────
# TWEAKABLE VALUES for the floating message shown when a save is refused, or when a search matches
# nothing ("No cards found").
const MSG_ANCHOR_Y       := 0.82    # vertical screen position, as a fraction of screen height
const MSG_HEIGHT         := 90.0    # strip height the text is centred in
const MSG_FONT_SIZE      := 51      # +50%: this label reports a refusal, so it has to be read
const MSG_RISE_PIXELS    := 120.0   # how far it drifts upward
const MSG_RISE_SECONDS   := 4.0     # drift duration
const MSG_FADE_SECONDS   := 3.2     # fade duration (starts with the drift)
const MSG_COLOUR         := Color(1.0, 0.45, 0.45)
## ISSUE #308: the "DECK SAVED!" confirmation - same label, success green.
const MSG_SAVED_TEXT     := "DECK SAVED!"
const MSG_SAVED_COLOUR   := Color(0.45, 1.0, 0.55)

# The message has to sit above EVERYTHING, including the search screen — "No cards found" is shown
# while that screen is still up, and it was being painted over by the filter rows.
# The label is a direct child of this Control, so its z_index is its effective z. The search overlay
# is z 10 and puts its own controls on CardSearchOverlay.CONTENT_Z (250), i.e. an effective 260, so
# this must beat 260. Keep it ahead of CONTENT_Z if either number is ever changed.
const MSG_Z_INDEX        := 300

# kenvector_future.ttf ships in a single weight with no bold face, so "bold" is synthesised with a
# FontVariation — it thickens the strokes without changing glyph advances, so the text bolds in
# place and its measured width is unchanged. Same approach and same strength as the NEW! / Bonus!
# floating labels in Pack_Opening_Manager.
const MSG_EMBOLDEN       := 0.6     # 0.0 is the plain face, ~0.6 reads as bold

var _deck_message_label: Label = null
var _msg_bold_font: FontVariation = null


## The emboldened theme font, built once and reused. Returns null if the theme has no default font,
## in which case the caller just leaves the label on the plain face.
func _get_msg_bold_font() -> FontVariation:
	if _msg_bold_font != null:
		return _msg_bold_font
	var theme_res = UIKit.button_theme("secondary")
	if theme_res == null or theme_res.default_font == null:
		return null
	_msg_bold_font = FontVariation.new()
	_msg_bold_font.base_font          = theme_res.default_font
	_msg_bold_font.variation_embolden = MSG_EMBOLDEN
	return _msg_bold_font

## Shows a short message that rises and fades near the bottom of the screen, in the same style as the
## in-match floating labels. Calling it again replaces any message still on screen so rapid clicks
## never stack labels on top of each other.
func _show_deck_message(text: String, colour: Color = MSG_COLOUR) -> void:
	if _deck_message_label != null and is_instance_valid(_deck_message_label):
		_deck_message_label.queue_free()
	_deck_message_label = null

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = MSG_Z_INDEX
	var kenney_theme = UIKit.button_theme("secondary")
	if kenney_theme:
		lbl.theme = kenney_theme
	var bold := _get_msg_bold_font()
	if bold != null:
		lbl.add_theme_font_override("font", bold)
	lbl.add_theme_font_size_override("font_size", MSG_FONT_SIZE)
	lbl.add_theme_color_override("font_color", colour)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 10)
	# Full-width strip so the text is centred horizontally whatever its length. Both vertical offsets
	# are tweened together (the label is anchored, so tweening `position` would fight the layout).
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.anchor_left = 0.0
	lbl.anchor_right = 1.0
	lbl.anchor_top = MSG_ANCHOR_Y
	lbl.anchor_bottom = MSG_ANCHOR_Y
	lbl.offset_top = 0.0
	lbl.offset_bottom = MSG_HEIGHT
	add_child(lbl)
	_deck_message_label = lbl

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "offset_top", -MSG_RISE_PIXELS, MSG_RISE_SECONDS)
	tween.tween_property(lbl, "offset_bottom", MSG_HEIGHT - MSG_RISE_PIXELS, MSG_RISE_SECONDS)
	tween.tween_property(lbl, "modulate:a", 0.0, MSG_FADE_SECONDS)
	await tween.finished
	if is_instance_valid(lbl):
		lbl.queue_free()
	if _deck_message_label == lbl:
		_deck_message_label = null


## ISSUE #87: the single source of truth for "can this deck be saved?".
## Returns "" when the deck is saveable, otherwise the reason to show the player.
## The save button's colour and _on_save_pressed()'s floating message both read this, so the button's
## appearance and the explanation can never disagree.
##
## Checks, in the order they are reported:
##   1) card count — must be exactly 60 (relaxed to "at least 1" while debug mode is on)
##   2) at least one Basic Pokemon — enforced even in debug mode, because a deck with no Basic
##      cannot be set up at the start of a match at all, so saving one is never useful
##   3) a deck name has been entered
func _deck_save_blocker() -> String:
	if DebugMode.is_enabled() and not DEBUG_UNLIMITED_DECKS and not _issue475_logged:
		_issue475_logged = true
		print("ISSUE #475 FIX ACTIVE: debug mode keeps the normal deck rules (owned copies, 60 cards)")
	if DEBUG_UNLIMITED_DECKS and DebugMode.is_enabled():
		if total_deck_count < 1:
			return "Deck is empty"
	elif total_deck_count < DECK_SIZE:
		return "Deck does not have enough cards. 60 cards required"
	elif total_deck_count > DECK_SIZE:
		return "Deck has too many cards. 60 cards required"

	if not _deck_has_basic_pokemon():
		return "Deck needs at least 1 Basic Pokemon"

	if deck_name_edit.text.strip_edges() == "":
		return "No Deck name entered"

	return ""


## ISSUE #87: true when the deck contains at least one Basic Pokemon.
## A card counts as Basic when its metadata supertype is Pokemon and "Basic" is among its subtypes —
## this deliberately excludes Basic ENERGY, whose supertype is "Energy".
func _deck_has_basic_pokemon() -> bool:
	for card_id in deck_cards:
		if deck_cards[card_id] <= 0:
			continue
		var meta = _get_card_meta(card_id)
		if meta == null:
			continue
		if meta["supertype"] != "Pokémon":
			continue
		for st in meta["subtypes"]:
			if str(st).to_lower() == "basic":
				return true
	return false


## Colours the save button green when the deck is saveable and something has changed.
## ISSUE #87: the button is never actually `disabled` any more — a disabled Button emits no `pressed`
## signal, so the player got no feedback at all when they clicked it. It now always accepts the click
## and _on_save_pressed() explains why nothing was saved; the theme still shows at a glance whether
## saving will work.
func _refresh_save_button() -> void:
	var can_save := _deck_save_blocker() == "" and _is_deck_dirty()
	save_btn.disabled = false
	UIKit.style_button(save_btn, "good" if can_save else "primary")


# ─── Load deck popup ────────────────────────────────────────────────────────
# TWEAKABLE VALUES for the load-deck popup (ISSUE #155).
# The panel is wider and a little taller than it was, the title has real space above it, and the
# dead band that used to sit under Load/Cancel is gone — the deck list carries SIZE_EXPAND_FILL now,
# so leftover height goes into the list rather than pooling at the bottom of the panel.
const LOAD_PANEL_W      := 700.0
const THEME_BOX_W       := 420.0  # extra panel width for the Load theme deck popup's 3D box
const LOAD_PANEL_H      := 680.0
const LOAD_MARGIN_SIDE  := 40     # black space either side of every button
const LOAD_MARGIN_TOP   := 34     # black space above "Load a Deck"
const LOAD_MARGIN_BOTTOM := 22    # deliberately small — see the note above
const LOAD_TITLE_FONT   := 32     # was 28
const LOAD_ROW_H        := 48.0   # height of one deck row, and the side of its square delete button
const LOAD_ROW_FONT     := 20
const LOAD_ACTION_W     := 160.0
const LOAD_ACTION_H     := 52.0
const LOAD_ACTION_FONT  := 22

# The trash glyph is drawn in code — there is no bin icon anywhere in Image_Assets, and a
# hand-drawn one scales with LOAD_ROW_H for free. All values are fractions of the button, so
# changing LOAD_ROW_H rescales the icon with it.
const TRASH_COLOUR := Color(1, 1, 1, 0.95)
const RENAME_COLOUR := Color(1, 1, 1, 0.95)

# ── Rename box ──
const RENAME_PANEL_W    := 640.0
const RENAME_PANEL_H    := 260.0
const RENAME_TITLE_FONT := 24
const RENAME_EDIT_H     := 54.0
const RENAME_EDIT_FONT  := 24
const RENAME_MAX_LENGTH := 40
# Characters Windows will not accept in a filename. A deck name becomes one verbatim, so these have
# to be refused at the box rather than discovered as a failed write.
const RENAME_ILLEGAL_CHARS := ["\\", "/", ":", "*", "?", "\"", "<", ">", "|"]


## A square delete button for one deck row. Red, so it reads as destructive next to the neutral
## deck name button, and it asks before it does anything.
func _make_delete_deck_button(deck_name: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(LOAD_ROW_H, LOAD_ROW_H)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.tooltip_text = "Delete this deck"
	UIKit.style_button(btn, "secondary")

	# MOUSE_FILTER_IGNORE so the glyph never eats the click meant for the button under it.
	var glyph := Control.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.draw.connect(_draw_trash_icon.bind(glyph))
	btn.add_child(glyph)

	btn.pressed.connect(func(): _on_delete_deck_pressed(deck_name))
	return btn


## Draws the little trash bin -- shared with the Pokémon spawn editor via UIKit.
func _draw_trash_icon(c: Control) -> void:
	UIKit.draw_trash_icon(c, TRASH_COLOUR)


## A square rename button for one deck row. Blue rather than the delete button's red — renaming is
## reversible, and the destructive action should be the only red thing on the row.
##
## Sits to the LEFT of the bin so the destructive button stays on the outside edge, where a
## mis-aimed click is least likely to land on it.
func _make_rename_deck_button(deck_name: String) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(LOAD_ROW_H, LOAD_ROW_H)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.tooltip_text = "Rename this deck"
	var blue_theme = UIKit.button_theme("secondary")
	if blue_theme:
		btn.theme = blue_theme

	# MOUSE_FILTER_IGNORE so the glyph never eats the click meant for the button under it.
	var glyph := Control.new()
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
	glyph.draw.connect(_draw_rename_icon.bind(glyph))
	btn.add_child(glyph)

	btn.pressed.connect(func(): _on_rename_deck_pressed(deck_name))
	return btn


## Draws the edit glyph: a sheet of paper with two ruled lines, and a pencil laid across its
## bottom-right corner with the tip pointing down at the page.
##
## Hand-drawn for the same reason the bin is — there is no edit icon anywhere in Image_Assets, and
## every value here is a fraction of the button, so changing LOAD_ROW_H rescales it for free.
##
## The pencil is built from the axis vector rather than hardcoded points: a triangle for the tip
## and a quad for the shaft, both derived from the same direction and a perpendicular. Retuning the
## angle is then a matter of moving PENCIL_TIP / PENCIL_TOP and everything else follows.
func _draw_rename_icon(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var thick := maxf(1.0, h * 0.055)

	# ── The page: outline plus two ruled lines ──
	var page := Rect2(w * 0.16, h * 0.16, w * 0.46, h * 0.62)
	c.draw_rect(page, RENAME_COLOUR, false, thick)
	var line_x := page.position.x + page.size.x * 0.18
	var line_w := page.size.x * 0.54
	for i in range(2):
		var ly := page.position.y + page.size.y * (0.28 + 0.24 * float(i))
		c.draw_rect(Rect2(line_x, ly, line_w, thick), RENAME_COLOUR)

	# ── The pencil, crossing the page's bottom-right corner ──
	var tip := Vector2(w * 0.46, h * 0.86)
	var top := Vector2(w * 0.90, h * 0.24)
	var axis := (top - tip).normalized()
	var perp := Vector2(-axis.y, axis.x)
	var half := maxf(1.0, h * 0.090)
	var neck := tip + axis * (h * 0.22)

	# Tip triangle, then the shaft as a quad running up to the eraser end.
	c.draw_colored_polygon(PackedVector2Array([
		tip, neck + perp * half, neck - perp * half]), RENAME_COLOUR)
	c.draw_colored_polygon(PackedVector2Array([
		neck + perp * half, top + perp * half,
		top - perp * half, neck - perp * half]), RENAME_COLOUR)


## Rename pressed — opens the text box. No confirm step: the box IS the confirmation, and the
## action is reversible by renaming back.
func _on_rename_deck_pressed(deck_name: String) -> void:
	if rename_popup != null and is_instance_valid(rename_popup):
		return


	rename_popup = CanvasLayer.new()
	rename_popup.layer = 110   # above the load popup at 100, same as the delete confirm
	add_child(rename_popup)

	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.78)
	overlay.anchor_right  = 1.0
	overlay.anchor_bottom = 1.0
	rename_popup.add_child(overlay)

	var panel := UIKit.make_modal_panel()
	panel.custom_minimum_size = Vector2(RENAME_PANEL_W, RENAME_PANEL_H)
	panel.anchor_left   = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -RENAME_PANEL_W * 0.5
	panel.offset_top    = -RENAME_PANEL_H * 0.5
	panel.offset_right  = RENAME_PANEL_W * 0.5
	panel.offset_bottom = RENAME_PANEL_H * 0.5
	rename_popup.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "Rename \"%s\"" % deck_name.replace("_", " ")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", RENAME_TITLE_FONT)
	vbox.add_child(title)

	_rename_edit = LineEdit.new()
	# Pre-filled with the name as SHOWN in the list, not the raw filename — the two differ for any
	# legacy deck saved with underscores, and the player should be editing what they can see.
	_rename_edit.text = deck_name.replace("_", " ")
	_rename_edit.max_length = RENAME_MAX_LENGTH
	_rename_edit.custom_minimum_size = Vector2(0, RENAME_EDIT_H)
	_rename_edit.add_theme_font_size_override("font_size", RENAME_EDIT_FONT)
	# Enter confirms. Deliberately the LineEdit's own signal rather than UIInput.is_accept(), which
	# also counts SPACE -- and deck names have spaces in them ("Your First Deck"), so routing this
	# through the usual accept test would make the space bar rename the deck mid-word.
	_rename_edit.text_submitted.connect(func(t: String): _rename_deck(deck_name, t))
	vbox.add_child(_rename_edit)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	var ok_btn := Button.new()
	ok_btn.text = "Rename"
	ok_btn.custom_minimum_size = Vector2(LOAD_ACTION_W, LOAD_ACTION_H)
	ok_btn.add_theme_font_size_override("font_size", LOAD_ACTION_FONT)
	UIKit.style_button(ok_btn, "primary")
	ok_btn.pressed.connect(func(): _rename_deck(deck_name, _rename_edit.text))
	btn_row.add_child(ok_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(LOAD_ACTION_W, LOAD_ACTION_H)
	cancel_btn.add_theme_font_size_override("font_size", LOAD_ACTION_FONT)
	UIKit.style_button(cancel_btn, "negative")   # ISSUE #292
	cancel_btn.pressed.connect(_close_rename_popup)
	btn_row.add_child(cancel_btn)

	# Typed through the on-screen keyboard, which opens straight away. "replace" keeps the
	# old select-all behaviour: the first key typed replaces the old name. Done renames (it
	# emits text_submitted, the same as Enter did); Escape closes the keyboard, a second
	# Escape the box. Clicking the field (or A on it) reopens the keyboard to edit.
	OnScreenKeyboard.attach(_rename_edit, {"title": "New deck name"})
	await get_tree().process_frame
	if _rename_edit != null and is_instance_valid(_rename_edit):
		OnScreenKeyboard.open(_rename_edit, {"title": "New deck name", "replace": true})


func _close_rename_popup() -> void:
	_rename_edit = null
	if rename_popup != null and is_instance_valid(rename_popup):
		rename_popup.queue_free()
	rename_popup = null


## Renames a deck file, after checking everything that can go wrong with turning typed text into a
## filename. Rejections leave the box open so the name can be corrected rather than retyped.
func _rename_deck(old_name: String, raw_new: String) -> void:
	var new_name := raw_new.strip_edges()

	if new_name == "":
		_show_deck_message("Enter a name for the deck")
		return

	# Deck names ARE filenames — _save_deck_file() writes PLAYER_DECKS_FOLDER + name + ".json" with
	# no sanitising at all — so anything the filesystem rejects has to be caught here instead.
	for bad in RENAME_ILLEGAL_CHARS:
		if bad in new_name:
			_show_deck_message("A deck name cannot contain  %s" % " ".join(RENAME_ILLEGAL_CHARS))
			return

	if new_name == old_name:
		_close_rename_popup()
		return

	var new_path := PLAYER_DECKS_FOLDER + new_name + ".json"
	if FileAccess.file_exists(new_path):
		_show_deck_message("A deck called \"%s\" already exists" % new_name)
		return

	var old_path := PLAYER_DECKS_FOLDER + old_name + ".json"
	var err := DirAccess.rename_absolute(old_path, new_path)
	if err != OK:
		push_error("DeckBuild: could not rename " + old_path + " (error " + str(err) + ")")
		_show_deck_message("Could not rename that deck")
		return
	print("DeckBuild: renamed deck ", old_path, " -> ", new_path)

	# The name is a KEY, not just a label: Player_Current_Data.json remembers the active deck by
	# name, so renaming the active one without following up leaves that pointer aimed at a file
	# that no longer exists. Checked against the file rather than against current_deck_name,
	# because the active deck is not necessarily the one open in the builder right now.
	if _active_deck_name() == old_name:
		_save_player_data(new_name)
	# And if it IS the one open in the builder, the header box has to follow too.
	if current_deck_name == old_name:
		current_deck_name = new_name
		if deck_name_edit != null and is_instance_valid(deck_name_edit):
			deck_name_edit.text = new_name

	_close_rename_popup()
	# Rebuild the list so it reflects the new name, exactly as _delete_deck() does.
	_close_load_popup()
	_on_load_deck_pressed()


## The deck name Player_Current_Data.json currently points at, or "" if it cannot be read.
func _active_deck_name() -> String:
	var f := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if f == null:
		return ""
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if data is Dictionary:
		return str(data.get("deck", ""))
	return ""


## Trash pressed — confirm first, in the same styled Yes/No box the game uses to ask before
## quitting or emptying a deck.
func _on_delete_deck_pressed(deck_name: String) -> void:
	var shown := deck_name.replace("_", " ")
	_show_confirm_popup("Are you sure you want to delete\n\"%s\"?\nThis cannot be undone." % shown,
		"Delete", func(): _delete_deck(deck_name))


## Deletes a deck file and reopens the load popup over the refreshed list.
## Deleting the deck that is currently loaded is deliberately allowed — the cards stay in memory and
## the player can save them again under the same or a new name. _load_deck() already survives a
## missing file, so a stale name left in player_data.json cannot break the next visit either.
func _delete_deck(deck_name: String) -> void:
	var path := PLAYER_DECKS_FOLDER + deck_name + ".json"
	var err := DirAccess.remove_absolute(path)
	if err != OK:
		push_error("DeckBuild: could not delete " + path + " (error " + str(err) + ")")
		_show_deck_message("Could not delete that deck")
		return

	# Rebuild the popup so the list reflects the deletion. If that was the last deck,
	# _on_load_deck_pressed() finds nothing to show and simply leaves the screen clear.
	_close_load_popup()
	_on_load_deck_pressed()

## Opens a popup showing all saved decks in the playerdecks folder.
## The player picks one from the list and clicks Load, or clicks Cancel.
## `from_opponents` (debug "Load opponent deck" button) lists Opponent_Deck_Data
## instead, with no rename/delete buttons, and does not make the loaded deck the
## player's active deck.
## `from_theme` (debug "Load theme deck" button) lists THEME_DECKS_FOLDER's set sub-folders
## in set order (Base first, then Jungle, ... EX Power Keepers), each under a set heading.
## Like opponent decks it never becomes the active deck, and it loads UNSAVED so the
## player can Save it straight away as their own deck (or Save as opponent deck).
func _on_load_deck_pressed(from_opponents: bool = false, from_theme: bool = false) -> void:
	# Prevent opening multiple popups
	if load_popup != null:
		return

	var folder := OPPONENT_DECKS_FOLDER if from_opponents else PLAYER_DECKS_FOLDER

	# One entry per deck: {name, folder, header}. `header` is the set name for theme decks
	# (a heading row is drawn whenever it changes) and "" otherwise.
	var deck_entries : Array = []
	if from_theme:
		deck_entries = _list_theme_decks()
	else:
		var deck_files : Array = _list_deck_jsons(folder)
		if deck_files.is_empty() and DirAccess.open(folder) == null:
			push_error("DeckBuild: cannot open " + folder)
			return
		for deck_file in deck_files:
			deck_entries.append({"name": deck_file, "folder": folder, "header": ""})

	if deck_entries.is_empty():
		return

	# ── Build the popup UI ──
	# CanvasLayer ensures the popup renders above everything else.
	load_popup = CanvasLayer.new()
	load_popup.layer = 100
	add_child(load_popup)

	# Semi-transparent background overlay to dim the screen behind the popup
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.78)
	overlay.anchor_right  = 1.0
	overlay.anchor_bottom = 1.0
	load_popup.add_child(overlay)

	# Main panel — centered on screen. ISSUE #155: wider (500 -> LOAD_PANEL_W) and slightly taller
	# (600 -> LOAD_PANEL_H).
	var panel := UIKit.make_modal_panel()
	# Theme decks: the panel widens to fit the turning 3D box beside the list.
	var panel_w : float = LOAD_PANEL_W + (THEME_BOX_W if from_theme else 0.0)
	panel.custom_minimum_size = Vector2(panel_w, LOAD_PANEL_H)
	panel.anchor_left   = 0.5
	panel.anchor_top    = 0.5
	panel.anchor_right  = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left   = -panel_w * 0.5
	panel.offset_top    = -LOAD_PANEL_H * 0.5
	panel.offset_right  = panel_w * 0.5
	panel.offset_bottom = LOAD_PANEL_H * 0.5
	load_popup.add_child(panel)

	# ISSUE #155: the breathing room. Left/right margins are the black space either side of the
	# buttons, the top margin is the space above the title, and the bottom margin is deliberately
	# small — the old layout left a big dead band under Load/Cancel because nothing in the VBox
	# expanded, so all the slack piled up at the bottom.
	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left",   LOAD_MARGIN_SIDE)
	margins.add_theme_constant_override("margin_right",  LOAD_MARGIN_SIDE)
	margins.add_theme_constant_override("margin_top",    LOAD_MARGIN_TOP)
	margins.add_theme_constant_override("margin_bottom", LOAD_MARGIN_BOTTOM)
	panel.add_child(margins)

	# Vertical layout inside the panel
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margins.add_child(vbox)

	# Title
	var title_label := Label.new()
	title_label.text = "Load a Theme Deck" if from_theme else ("Load an Opponent Deck" if from_opponents else "Load a Deck")
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", LOAD_TITLE_FONT)
	vbox.add_child(title_label)

	# Scrollable list of decks. ISSUE #155: EXPAND_FILL is what removes the dead space under the
	# Load/Cancel row — the list soaks up whatever height is left over instead of the panel doing it.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical    = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal  = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode   = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true   # the D-pad scrolls a long deck list along with the cursor
	# Theme decks: [list | 3D box], the box showing whichever deck is selected or focused.
	var theme_box : ThemeDeckBox3D = null
	if from_theme:
		var split := HBoxContainer.new()
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.add_theme_constant_override("separation", 16)
		vbox.add_child(split)
		split.add_child(scroll)
		theme_box = ThemeDeckBox3D.new()
		theme_box.custom_minimum_size = Vector2(THEME_BOX_W - 16.0, 0)
		theme_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		split.add_child(theme_box)
	else:
		vbox.add_child(scroll)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(list_vbox)

	# Track which deck is currently highlighted.
	# Using a Dictionary because GDScript lambdas capture objects by reference
	# but Strings by value — so a plain String variable updated in one lambda
	# would not be visible to another lambda. The Dictionary acts as a shared
	# mutable container that both lambdas can read and write.
	var selection := {"deck_name": "", "folder": folder, "button": null}

	# One row per deck: the name button, then a square delete button (ISSUE #155).
	var last_header := ""
	for entry in deck_entries:
		var deck_name : String = entry["name"]
		var deck_folder : String = entry["folder"]
		if entry["header"] != "" and entry["header"] != last_header:
			last_header = entry["header"]
			var heading := Label.new()
			heading.text = last_header
			UIKit.style_label(heading, "small_label", "field_mute", LOAD_ROW_FONT)
			list_vbox.add_child(heading)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		list_vbox.add_child(row)

		var btn := Button.new()
		btn.text = deck_name.replace("_", " ")
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UIKit.style_button(btn, "secondary")
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, LOAD_ROW_H)
		btn.add_theme_font_size_override("font_size", LOAD_ROW_FONT)
		# When clicked, highlight this button and store the deck name
		btn.pressed.connect(
			func():
				# Un-highlight previous selection
				if selection["button"] != null and is_instance_valid(selection["button"]):
					UIKit.style_button(selection["button"], "secondary")
				# Highlight new selection
				UIKit.style_button(btn, "selected")
				selection["button"] = btn
				selection["deck_name"] = deck_name
				selection["folder"] = deck_folder
				if theme_box != null:
					theme_box.show_deck(entry["set_id"], deck_name)
		)
		if theme_box != null:
			btn.focus_entered.connect(func(): theme_box.show_deck(entry["set_id"], deck_name))
		row.add_child(btn)
		# Rename/delete act on PLAYER_DECKS_FOLDER only.
		if not from_opponents and not from_theme:
			row.add_child(_make_rename_deck_button(deck_name))
			row.add_child(_make_delete_deck_button(deck_name))

	# Bottom row: Load + Cancel buttons
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	var load_confirm_btn := Button.new()
	load_confirm_btn.text = "Load"
	load_confirm_btn.custom_minimum_size = Vector2(LOAD_ACTION_W, LOAD_ACTION_H)
	load_confirm_btn.add_theme_font_size_override("font_size", LOAD_ACTION_FONT)
	UIKit.style_button(load_confirm_btn, "primary")
	load_confirm_btn.pressed.connect(
		func():
			if selection["deck_name"] != "":
				var chosen_name : String = selection["deck_name"]
				var chosen_folder : String = selection["folder"]
				_close_load_popup()
				# Load the chosen deck
				current_deck_name = chosen_name
				deck_name_edit.text = chosen_name.replace("_", " ")
				_load_deck(chosen_name, chosen_folder)
				_update_deck_count_label()

				# Detect which energy style this deck uses by checking
				# if any of its card IDs match a known energy style.
				# E.g. if the deck contains base1-99, switch to "Base1";
				# if it contains ex13-105, switch to "ex13".
				var detected_style := _detect_energy_style_from_deck()
				if detected_style != "":
					current_energy_style = detected_style
					_save_energy_style_to_player_data(detected_style)
					_update_energy_icons()

				_refresh_energy_icons_from_deck()
				_refresh_card_grid()

				# Treat the loaded deck as already saved and active —
				# write it as the player's active deck in player_data.json.
				# An opponent deck has no player file, so it never becomes active.
				if not from_opponents and not from_theme:
					_save_player_data(chosen_name)

				# Snapshot for dirty-tracking so save button stays disabled
				# until the player actually makes a change
				_snapshot_deck_state()
				# A theme deck isn't one of the player's decks yet, so it loads UNSAVED:
				# Save works straight away (into the player's decks, never back over the recipe).
				if from_theme:
					_saved_deck_name = ""
				_refresh_save_button()
	)
	btn_row.add_child(load_confirm_btn)

	var cancel_popup_btn := Button.new()
	cancel_popup_btn.text = "Cancel"
	cancel_popup_btn.custom_minimum_size = Vector2(LOAD_ACTION_W, LOAD_ACTION_H)
	cancel_popup_btn.add_theme_font_size_override("font_size", LOAD_ACTION_FONT)
	UIKit.style_button(cancel_popup_btn, "negative")   # ISSUE #292
	cancel_popup_btn.pressed.connect(_close_load_popup)
	btn_row.add_child(cancel_popup_btn)


## Removes the load-deck popup from the scene tree.
func _close_load_popup() -> void:
	if load_popup != null:
		load_popup.queue_free()
		load_popup = null


## Deck file names (no ".json") in `folder`, sorted. Empty if the folder can't be opened.
func _list_deck_jsons(folder: String) -> Array:
	var out : Array = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append(fname.trim_suffix(".json"))
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort_custom(func(a, b): return a.naturalnocasecmp_to(b) < 0)
	return out


## Every theme deck as {name, folder, header}: set folders in set_list order (Base, Jungle,
## Fossil, Rocket, ... EX Power Keepers - any folder not in set_list goes last), decks
## alphabetical inside each set.
func _list_theme_decks() -> Array:
	var set_rank : Dictionary = {}
	var set_ids : Dictionary = {}   # set_name -> set_id, for the box art's "<set_id>_<Deck Name>.png"
	for i in range(set_list.size()):
		set_rank[str(set_list[i]["set_name"])] = i
		set_ids[str(set_list[i]["set_name"])] = str(set_list[i]["set_id"])
	var sets : Array = []
	var dir := DirAccess.open(THEME_DECKS_FOLDER)
	if dir == null:
		push_error("DeckBuild: cannot open " + THEME_DECKS_FOLDER)
		return []
	for sub in dir.get_directories():
		sets.append(sub)
	sets.sort_custom(func(a, b):
		var ra : int = set_rank.get(a, 9999)
		var rb : int = set_rank.get(b, 9999)
		return ra < rb if ra != rb else a < b)
	var out : Array = []
	for set_name in sets:
		var sub_folder : String = THEME_DECKS_FOLDER + set_name + "/"
		for deck_name in _list_deck_jsons(sub_folder):
			out.append({"name": deck_name, "folder": sub_folder, "header": set_name,
					"set_id": set_ids.get(set_name, "")})
	return out


# ============================================================
# INTRO WALKTHROUGH — ISSUE #350
# ============================================================
# Olly's intro opens this screen on its own (OllyIntroCutscene._deck_walkthrough) and drives it:
# the bonus pack's cards fly into their slots, then the deck is rebuilt into the better one card by
# card, renamed and saved. The player can't touch anything while it runs (walkthrough_active: _input
# returns at once and a clear blocker stops the mouse). All TWEAKABLE timings are below.

signal grid_built

const WALK_SCROLL_TIME   := 0.8    # scrolling down to the first new card's row
const WALK_FLY_TIME      := 0.7    # a card fading in and floating down into its slot
const WALK_FLY_RISE      := 90.0   # how far above its slot it starts
const WALK_PAIR_DELAY    := 0.22   # the second copy of a card, off-sync with the first
const WALK_CARD_GAP      := 0.18   # between one card's flight and the next card's
const WALK_ROW_SCROLL    := 0.25   # scrolling a changed card into view during the rebuild

var walkthrough_active: bool = false
var _owned_override: Dictionary = {}   # card_id -> copies to hold back from the grid
var _walk_held: Dictionary = {}        # ISSUE #466: card_id -> copies owned, held back by "__all__"
## ISSUE #466: TWEAKABLE - each card's fade + fall into its slot, the gap before the next one sets off,
## and how quickly the grid scroll catches up with the newest card (higher = tighter follow).
## 2026-11-12: twice as fast as before (0.5 / 0.1), with the grid easing down behind them.
const WALK_ALL_FLY_TIME := 0.25
const WALK_ALL_STAGGER  := 0.05
const WALK_ALL_FOLLOW   := 5.0
## ISSUE #469: TWEAKABLE - the +1 / -1 that floats off a card while Olly rebuilds the deck.
## 2026-11-12: bigger, bolder and more saturated so the player can follow the rebuild.
const WALK_DELTA_RISE   := 70.0
const WALK_DELTA_TIME   := 1.4
const WALK_DELTA_FONT   := 60
const WALK_DELTA_OUTLINE := 16
const WALK_DELTA_ADD_COL := Color("00FF4C")
const WALK_DELTA_CUT_COL := Color("FF1F1F")
## The rebuild scrolls each changed card into view this slowly (it was 0.25 for everything).
const WALK_CONVERT_ROW_SCROLL := 0.42   # 2026-11-12: 30% faster (was 0.6)
var _walk_blocker: Control = null
var _walk_ring_layer: Control = null
var _walk_pulse: Tween = null


func walkthrough_begin() -> void:
	walkthrough_active = true
	_walk_blocker = ColorRect.new()
	(_walk_blocker as ColorRect).color = Color(0, 0, 0, 0)
	_walk_blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walk_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_walk_blocker.z_index = 400
	# The blocker eats every click and scroll, so a left click is handed to Olly's message box
	# here (it never reaches the player's _unhandled_input, which is what normally clears it).
	_walk_blocker.gui_input.connect(_walk_blocker_input)
	add_child(_walk_blocker)
	# Nothing on this screen may take the keyboard / pad focus while Olly drives it.
	get_viewport().gui_release_focus()


func _walk_blocker_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if MapManager.wants_message_input():
			MapManager.handle_message_accept()
	_walk_blocker.accept_event()


## The blocker back on top of everything (a full-screen overlay added after it would take input).
func _walk_blocker_to_top() -> void:
	if _walk_blocker != null and is_instance_valid(_walk_blocker):
		move_child(_walk_blocker, get_child_count() - 1)


## The View Deck button glows (the selection ring) and pulses, or stops.
func walkthrough_highlight_view_deck(on: bool) -> void:
	if _walk_pulse != null and _walk_pulse.is_valid():
		_walk_pulse.kill()
	_walk_pulse = null
	view_deck_btn.scale = Vector2.ONE
	if _walk_ring_layer != null and is_instance_valid(_walk_ring_layer):
		_walk_ring_layer.queue_free()
	_walk_ring_layer = null
	if not on:
		return
	_walk_ring_layer = Control.new()
	_walk_ring_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_walk_ring_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_walk_ring_layer.z_index = 390
	add_child(_walk_ring_layer)
	_walk_blocker_to_top()
	var ring := UIKit.add_selection_ring(_walk_ring_layer, view_deck_btn)
	UIKit.strengthen_ring(ring)
	view_deck_btn.pivot_offset = view_deck_btn.size * 0.5
	# 2026-11-12 (user): the ring grows and shrinks WITH the button - it is re-fitted to the button's
	# scaled rect on every step of the pulse.
	var btn := view_deck_btn
	var step := func(s: float) -> void:
		if is_instance_valid(btn) and is_instance_valid(ring):
			btn.scale = Vector2.ONE * s
			UIKit.place_selection_ring(ring, UIKit.transformed_rect(btn, Rect2(Vector2.ZERO, btn.size)))
	_walk_pulse = view_deck_btn.create_tween().set_loops()
	_walk_pulse.tween_method(step, 1.0, 1.08, 0.25).set_trans(Tween.TRANS_SINE)
	_walk_pulse.tween_method(step, 1.08, 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)


## Opens / closes the deck viewer exactly as View Deck / Close would, still behind the blocker.
func walkthrough_open_viewer() -> void:
	walkthrough_highlight_view_deck(false)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	_on_view_deck_pressed()
	_walk_blocker_to_top()
	get_viewport().gui_release_focus()


func walkthrough_close_viewer() -> void:
	if deck_viewer_active:
		_close_deck_viewer()
	_walk_blocker_to_top()
	get_viewport().gui_release_focus()


func walkthrough_end() -> void:
	walkthrough_active = false
	walkthrough_highlight_view_deck(false)
	_owned_override.clear()
	if _walk_blocker != null and is_instance_valid(_walk_blocker):
		_walk_blocker.queue_free()
	_walk_blocker = null


## 2026-11-12: the two halves of the reveal, so Olly can talk in between. First the set with every
## owned card held back as an empty slot (the binder, empty)...
var _walk_entries: Array = []   # [cell, card_id, copies], filled by walkthrough_show_empty

func walkthrough_show_empty(set_id: String) -> void:
	_walk_entries = await _walk_hold_all(set_id)
	_walk_blocker_to_top()
	get_viewport().gui_release_focus()


## ...then every card flies into its slot while the grid eases down like pages of a binder.
func walkthrough_fly_in() -> void:
	await _walk_fly_entries(_walk_entries)
	_walk_entries = []


## The pre-#466 reveal: only the new cards, one after another. Kept, unused.
func _walk_reveal_new_only(set_id: String, new_counts: Dictionary) -> void:
	_owned_override = new_counts.duplicate()
	for pos in unlocked_indices.size():
		if set_list[unlocked_indices[pos]]["set_id"] == set_id:
			current_unlock_pos = pos
	_display_current_set()
	await grid_built
	await get_tree().process_frame
	_owned_override.clear()
	var cells := _walk_cells()
	var first_idx := -1
	for i in cells.size():
		if new_counts.has(String(cells[i].get_meta("card_id", ""))):
			first_idx = i
			break
	if first_idx < 0:
		return
	await _walk_scroll_to_row(int(first_idx / COLUMNS), WALK_SCROLL_TIME)
	# In grid order, so the reveal sweeps down the screen.
	for i in cells.size():
		var cid := String(cells[i].get_meta("card_id", ""))
		if not new_counts.has(cid):
			continue
		await _walk_scroll_to_row(int(i / COLUMNS), WALK_ROW_SCROLL)
		var copies: int = int(new_counts[cid])
		for k in copies:
			if k < copies - 1:
				_walk_fly_into(i, cid)
				await get_tree().create_timer(WALK_PAIR_DELAY).timeout
			else:
				await _walk_fly_into(i, cid)
		await get_tree().create_timer(WALK_CARD_GAP).timeout


## Turns the deck on screen into `target` (card_id -> count) one copy at a time over about `seconds`,
## so every count can be seen going up or down. New cards go in first, then the cards being cut come
## out, Energy last (down first, then up) -- the order a person would edit it in.
func walkthrough_convert_to(target: Dictionary, seconds: float) -> void:
	var energy_ids: Array = []
	for ids in GameState.ENERGY_STYLES.values():
		energy_ids.append_array(ids)
	var steps: Array = []   # [card_id, +1/-1]
	var all_ids: Array = deck_cards.keys()
	for cid in target:
		if not cid in all_ids:
			all_ids.append(cid)
	var adds: Array = []
	var cuts: Array = []
	var e_down: Array = []
	var e_up: Array = []
	for cid in all_ids:
		var have: int = int(deck_cards.get(cid, 0))
		var want: int = int(target.get(cid, 0))
		var is_e: bool = cid in energy_ids
		for n in absi(want - have):
			if want > have:
				(e_up if is_e else adds).append([cid, 1])
			else:
				(e_down if is_e else cuts).append([cid, -1])
	# 2026-11-12: in card ID order (set, then number), adds and cuts mixed, so the grid only ever
	# moves DOWN and the player can follow each change. Energy still comes last (it is at the end).
	steps = adds + cuts + e_down + e_up
	steps.sort_custom(func(x, y): return _walk_id_key(String(x[0])) < _walk_id_key(String(y[0])))
	if steps.is_empty():
		return
	var gap: float = seconds / float(steps.size())
	for st in steps:
		await _walk_change_count(String(st[0]), int(st[1]))
		await get_tree().create_timer(gap).timeout


## The sidebar Energy icon for `cid` if it is one of the current energy style's basic Energy, else null.
func _style_energy_icon(cid: String) -> TextureRect:
	var ids: Array = GameState.ENERGY_STYLES.get(current_energy_style, [])
	var i := ids.find(cid)
	if i < 0 or i >= ENERGY_TYPES.size():
		return null
	return energy_icons.get(ENERGY_TYPES[i], null)


## "base1-55" -> "base1-00055", so IDs sort by number within a set.
func _walk_id_key(cid: String) -> String:
	var parts := cid.split("-")
	if parts.size() != 2:
		return cid
	return parts[0] + "-" + parts[1].pad_zeros(5)


## 2026-11-12 (user): Olly's Energy gift lands in the collection. Every card on the gift reveal -- each
## pile's front card and its whole trail -- shrinks and flies into its Energy icon in the sidebar, top
## of each pile first, while the reveal's dim fades away. Each icon flashes as its cards land.
## `rects`: the reveal's TextureRects (on another CanvasLayer); `card_ids`: the reveal's ids, left to
## right; `dim`: the reveal's dim overlay (or null). TWEAKABLE below.
const WALK_ENERGY_FLY_TIME     := 0.55    # one card's flight into its icon
const WALK_ENERGY_STAGGER      := 0.03    # between cards of the same pile setting off
const WALK_ENERGY_COLUMN_DELAY := 0.08    # each pile starts this much after the one to its left
const WALK_ENERGY_FADE_SHARE   := 0.3     # the last share of the flight it fades out over

func walkthrough_absorb_energy(rects: Array, card_ids: Array, dim: Control) -> void:
	# Which pile each card belongs to: by its texture's file name, else by left-to-right order.
	var tex_x := {}   # texture -> leftmost x
	for r in rects:
		var tr := r as TextureRect
		tex_x[tr.texture] = minf(float(tex_x.get(tr.texture, INF)), tr.global_position.x)
	var by_x: Array = tex_x.keys()
	by_x.sort_custom(func(a, b): return tex_x[a] < tex_x[b])
	var tex_cid := {}
	for i in by_x.size():
		var t: Texture2D = by_x[i]
		var named := t.resource_path.get_file().get_basename()
		tex_cid[t] = named if named in card_ids else (String(card_ids[i]) if i < card_ids.size() else "")

	# Top of each pile first: a higher child index is drawn on top.
	var piles := {}   # cid -> [rect...]
	for r in rects:
		var cid: String = tex_cid.get((r as TextureRect).texture, "")
		if not piles.has(cid):
			piles[cid] = []
		piles[cid].append(r)
	var longest := 0.0
	var col := 0
	for t in by_x:
		var cid: String = tex_cid[t]
		var icon := _energy_icon_any_style(cid)
		var pile: Array = piles.get(cid, [])
		pile.sort_custom(func(a, b): return (a as Node).get_index() > (b as Node).get_index())
		for k in pile.size():
			var delay: float = col * WALK_ENERGY_COLUMN_DELAY + k * WALK_ENERGY_STAGGER
			_walk_energy_fly(pile[k], icon, delay, k == 0)
			longest = maxf(longest, delay + WALK_ENERGY_FLY_TIME)
		col += 1
	if dim != null and is_instance_valid(dim):
		var dt := dim.create_tween()
		dt.tween_property(dim, "modulate:a", 0.0, longest)
	await get_tree().create_timer(longest + 0.05).timeout


## One card from the reveal into `icon`: position and size eased in (it speeds up as it goes), fading
## over the end. The icon flashes green as it lands; the first card of each pile also ticks.
func _walk_energy_fly(rect: TextureRect, icon: TextureRect, delay: float, first: bool) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	rect.scale = Vector2.ONE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	var to := Rect2(rect.global_position + rect.size * 0.5, Vector2.ZERO)   # no icon: shrink on the spot
	if icon != null and is_instance_valid(icon):
		var r := _rect_in_canvas_of(UIKit.drawn_texture_rect(icon), icon, rect)
		# The card keeps its own shape, fitted inside the icon.
		var k: float = minf(r.size.x / maxf(rect.size.x, 1.0), r.size.y / maxf(rect.size.y, 1.0))
		var sz: Vector2 = rect.size * k
		to = Rect2(r.get_center() - sz * 0.5, sz)
	var tw := rect.create_tween().set_parallel(true)
	tw.tween_property(rect, "global_position", to.position, WALK_ENERGY_FLY_TIME).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(rect, "size", to.size, WALK_ENERGY_FLY_TIME).set_delay(delay) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var fade_t: float = WALK_ENERGY_FLY_TIME * WALK_ENERGY_FADE_SHARE
	tw.tween_property(rect, "modulate:a", 0.0, fade_t).set_delay(delay + WALK_ENERGY_FLY_TIME - fade_t)
	tw.chain().tween_callback(func() -> void:
		if icon != null and is_instance_valid(icon):
			_flash_deck_change(icon, true)
		if first:
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
		if is_instance_valid(rect):
			rect.visible = false)


## `r` (in `from`'s canvas) re-expressed in `to`'s canvas -- the gift reveal and this screen sit on
## different CanvasLayers.
func _rect_in_canvas_of(r: Rect2, from: CanvasItem, to: CanvasItem) -> Rect2:
	var screen: Transform2D = from.get_canvas_transform()
	var back: Transform2D = to.get_canvas_transform().affine_inverse()
	var a: Vector2 = back * (screen * r.position)
	var b: Vector2 = back * (screen * r.end)
	return Rect2(a, b - a)


## The sidebar Energy icon for a basic Energy of ANY energy style (by its type), or null.
func _energy_icon_any_style(cid: String) -> TextureRect:
	for ids in GameState.ENERGY_STYLES.values():
		var i: int = (ids as Array).find(cid)
		if i >= 0 and i < ENERGY_TYPES.size():
			return energy_icons.get(ENERGY_TYPES[i], null)
	return null


## Names the deck, "presses" Save (the button pops) and shows "<NAME> SAVED!". The old deck's file is
## left where it was, so Load Deck still has it.
func walkthrough_save_as(deck_name: String) -> void:
	deck_name_edit.text = deck_name
	_on_deck_name_changed(deck_name)
	var tw := create_tween()
	save_btn.pivot_offset = save_btn.size / 2.0
	tw.tween_property(save_btn, "scale", Vector2(0.9, 0.9), 0.08)
	tw.tween_property(save_btn, "scale", Vector2.ONE, 0.12)
	await tw.finished
	_write_deck_save()
	_show_deck_message(deck_name.to_upper() + " SAVED!", MSG_SAVED_COLOUR)


func _walk_cells() -> Array:
	var out: Array = []
	for c in grid.get_children():
		if c.is_queued_for_deletion() or not c.has_meta("card_id"):
			continue
		out.append(c)
	return out


func _walk_scroll_to_row(row: int, seconds: float) -> void:
	var scroll = grid.get_parent()
	if not scroll is ScrollContainer:
		return
	var y: int = int(row * (CARD_SIZE.y + CARD_V_SEP))
	var bar: VScrollBar = (scroll as ScrollContainer).get_v_scroll_bar()
	if bar != null:
		y = mini(y, int(bar.max_value - bar.page))
	y = maxi(y, 0)
	# Already in view: leave it.
	var top: int = (scroll as ScrollContainer).scroll_vertical
	if y >= top and y + CARD_SIZE.y <= top + scroll.size.y and seconds < WALK_SCROLL_TIME:
		return
	var tw := create_tween()
	tw.tween_property(scroll, "scroll_vertical", y, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished


## One copy flies into grid cell `idx`: it fades in above the slot and floats down. On landing the
## cell is rebuilt as an owned card (if it was an empty slot) and its count goes up by one.
func _walk_fly_into(idx: int, cid: String) -> void:
	var cells := _walk_cells()
	if idx >= cells.size():
		return
	var cell: Control = cells[idx]
	var tex := _load_card_texture_small_first(_small_card_image_path(cid))
	var fly := TextureRect.new()
	fly.texture = tex
	fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fly.z_index = 350
	add_child(fly)
	fly.size = CARD_SIZE
	var land: Vector2 = cell.global_position
	fly.global_position = land - Vector2(0, WALK_FLY_RISE)
	fly.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(fly, "modulate:a", 1.0, WALK_FLY_TIME * 0.5)
	tw.tween_property(fly, "global_position", land, WALK_FLY_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished
	fly.queue_free()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	cells = _walk_cells()
	if idx >= cells.size():
		return
	cell = cells[idx]
	var owned: int = int(cell.get_meta("owned", 0)) + 1
	if int(cell.get_meta("owned", 0)) == 0:
		# The empty slot becomes the real card, in the same place in the grid.
		var at := cell.get_index()
		_add_card_to_grid({"card_id": cid, "owned": owned})
		var fresh: Control = grid.get_child(grid.get_child_count() - 1)
		grid.move_child(fresh, at)
		grid.remove_child(cell)
		cell.queue_free()
		return
	cell.set_meta("owned", owned)
	var lbl: Label = cell.get_meta("count_label")
	lbl.text = "%d / %d" % [int(cell.get_meta("in_deck", 0)), owned]


## The set on screen with every owned card held back; returns [cell, card_id, copies] per owned card.
func _walk_hold_all(set_id: String) -> Array:
	_walk_held.clear()
	_owned_override = {"__all__": true}
	for pos in unlocked_indices.size():
		if set_list[unlocked_indices[pos]]["set_id"] == set_id:
			current_unlock_pos = pos
	_display_current_set()
	await grid_built
	await get_tree().process_frame
	_owned_override.clear()
	var cells := _walk_cells()
	var entries: Array = []   # [cell, card_id, copies]
	for i in cells.size():
		var cid := String(cells[i].get_meta("card_id", ""))
		if int(_walk_held.get(cid, 0)) > 0:
			entries.append([cells[i], cid, int(_walk_held[cid])])
	_walk_held.clear()
	var scroll = grid.get_parent()
	if scroll is ScrollContainer:
		(scroll as ScrollContainer).scroll_vertical = 0
	return entries


## Every entry flies in, one every WALK_ALL_STAGGER. The grid scroll follows a target that moves
## CONTINUOUSLY with the launches (interpolated between one card's row and the next), eased, so the
## view glides down at a steady pace instead of hopping a row at a time.
func _walk_fly_entries(entries: Array) -> void:
	print("ISSUE #466 FIX ACTIVE: flying ", entries.size(), " owned cards in together")
	if entries.is_empty():
		return
	var scroll = grid.get_parent()
	var landed := [0]
	var t := 0.0
	var launched := 0
	var scroll_f := -1.0
	while landed[0] < entries.size() and is_inside_tree():
		var dt := get_process_delta_time()
		t += dt
		while launched < entries.size() and t >= launched * WALK_ALL_STAGGER:
			var e: Array = entries[launched]
			var land_one := func() -> void:
				await _walk_fly_follow(e[0], String(e[1]), int(e[2]))
				landed[0] += 1
			land_one.call()
			launched += 1
		if scroll is ScrollContainer:
			var sc := scroll as ScrollContainer
			if scroll_f < 0.0:
				scroll_f = float(sc.scroll_vertical)
			var bar: VScrollBar = sc.get_v_scroll_bar()
			var max_y: float = maxf(0.0, bar.max_value - bar.page) if bar != null else 0.0
			# Where the launches have got to, as a fractional entry index.
			var k: float = clampf(t / WALK_ALL_STAGGER, 0.0, float(entries.size() - 1))
			var a = entries[int(floor(k))][0]
			var b = entries[mini(int(floor(k)) + 1, entries.size() - 1)][0]
			if is_instance_valid(a) and is_instance_valid(b):
				var row_y: float = lerpf((a as Control).position.y, (b as Control).position.y, k - floor(k))
				var want: float = clampf(row_y + CARD_SIZE.y - sc.size.y + 20.0, 0.0, max_y)
				if want > scroll_f:
					scroll_f = lerpf(scroll_f, want, 1.0 - exp(-dt * WALK_ALL_FOLLOW))
					sc.scroll_vertical = int(scroll_f + 0.5)
		await get_tree().process_frame


## ISSUE #466: one card fades in above its (scrolling) slot and falls into it, tracking the slot every
## frame; on landing the empty slot becomes the real card with all its copies.
func _walk_fly_follow(cell: Control, cid: String, copies: int) -> void:
	var fly := TextureRect.new()
	fly.texture = _load_card_texture_small_first(_small_card_image_path(cid))
	fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fly.z_index = 350
	fly.modulate.a = 0.0
	add_child(fly)
	fly.size = CARD_SIZE
	var step := func(k: float) -> void:
		if is_instance_valid(cell) and is_instance_valid(fly):
			var e := 1.0 - pow(1.0 - k, 3.0)
			fly.global_position = cell.global_position - Vector2(0, WALK_FLY_RISE * (1.0 - e))
			fly.modulate.a = minf(1.0, k * 2.0)
	step.call(0.0)
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, WALK_ALL_FLY_TIME)
	await tw.finished
	if is_instance_valid(fly):
		fly.queue_free()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	if not is_instance_valid(cell) or cell.get_parent() != grid:
		return
	var at := cell.get_index()
	_add_card_to_grid({"card_id": cid, "owned": copies})
	var fresh: Control = grid.get_child(grid.get_child_count() - 1)
	grid.move_child(fresh, at)
	grid.remove_child(cell)
	cell.queue_free()


## ISSUE #469: a green "+1" or red "-1" floats up off a card and fades while Olly edits the deck.
func _walk_delta_label(cell: Control, delta: int) -> void:
	_walk_delta_label_at(Rect2(cell.global_position, CARD_SIZE), delta)


## The +1 / -1 over any screen rect (a grid card, or one of the sidebar's Energy icons).
func _walk_delta_label_at(r: Rect2, delta: int) -> void:
	var lbl := Label.new()
	lbl.text = "+1" if delta > 0 else "-1"
	var bold := _get_msg_bold_font()
	if bold != null:
		lbl.add_theme_font_override("font", bold)
	lbl.add_theme_font_size_override("font_size", WALK_DELTA_FONT)
	lbl.add_theme_color_override("font_color", WALK_DELTA_ADD_COL if delta > 0 else WALK_DELTA_CUT_COL)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", WALK_DELTA_OUTLINE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 360
	add_child(lbl)
	lbl.reset_size()
	var start: Vector2 = r.position + Vector2(r.size.x * 0.5 - lbl.size.x * 0.5, r.size.y * 0.25)
	lbl.global_position = start
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", start.y - WALK_DELTA_RISE, WALK_DELTA_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, WALK_DELTA_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(lbl.queue_free)


## +1 / -1 copy of `cid` in the deck, exactly as a click would, with the card scrolled into view.
func _walk_change_count(cid: String, delta: int) -> void:
	var have: int = int(deck_cards.get(cid, 0))
	var now: int = maxi(0, have + delta)
	if now == have:
		return
	total_deck_count += now - have
	if now == 0:
		deck_cards.erase(cid)
	else:
		deck_cards[cid] = now
	_rebuild_deck_name_counts()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select if delta > 0 else SoundManagerScript.SFX_minus_select)
	var cells := _walk_cells()
	for i in cells.size():
		var cell: Control = cells[i]
		if String(cell.get_meta("card_id", "")) != cid:
			continue
		await _walk_scroll_to_row(int(i / COLUMNS), WALK_CONVERT_ROW_SCROLL)
		print("ISSUE #469 FIX ACTIVE: ", "+1 " if delta > 0 else "-1 ", cid)
		_walk_delta_label(cell, delta)
		cell.set_meta("in_deck", now)
		var lbl: Label = cell.get_meta("count_label")
		lbl.text = "%d / %d" % [now, int(cell.get_meta("owned", 0))]
		if cell is TextureRect:
			if now > 0 and have == 0:
				_apply_selected_animation(cell)
			elif now == 0:
				_remove_selected_animation(cell)
			_flash_deck_change(cell, delta > 0)
		break
	# 2026-11-12 (user): a basic Energy is not in the grid -- its +1 / -1 floats off (and flashes) the
	# matching Energy icon in the sidebar instead.
	var e_icon := _style_energy_icon(cid)
	if e_icon != null:
		_walk_delta_label_at(UIKit.transformed_rect(e_icon, Rect2(Vector2.ZERO, e_icon.size)), delta)
		_flash_deck_change(e_icon, delta > 0)
	_refresh_energy_icons_from_deck()
	_update_deck_count_label()
	_refresh_save_button()

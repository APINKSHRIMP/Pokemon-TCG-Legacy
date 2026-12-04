class_name CharacterEditor
extends CanvasLayer

## In-game NPC / opponent authoring form. Debug builds only -- PlacementTool only
## ever constructs this, and PlacementTool is itself gated behind
## DebugMode.is_enabled().
##
## Creating a character used to mean hand-writing an entry into the map's character
## file AND a matching entry into All_NPC_Constant_Data.json, spelling the key
## identically in both, naming a sprite that exists on disk, and picking a coin no
## other character already grants. Every one of those is a silent failure if you get
## it wrong. This asks for the same information with pickers over the real assets and
## writes both files itself.
##
## The form does not touch disk. Confirm hands a draft back to PlacementTool, which
## holds it until you press Enter -- so F still discards cleanly.
##
##   N (in the placement tool)   create a new character
##   M (in the placement tool)   edit the selected one
##   Escape                      cancel

signal confirmed(draft: Dictionary)
signal cancelled
## N -> POKÉMON. The form frees itself; the placement tool opens PokemonSpawnEditor.
signal pokemon_chosen
## N -> FLYER TABLES. Same hand-over, but the Pokémon form opens on the map's flyer tables.
signal flyers_chosen

enum Mode { NEW, EDIT }

# ---- tweakables -------------------------------------------------------------
## Sprite a brand new character starts on. Any name in Overworld_Sprites/ works.
const DEFAULT_SPRITE := "Roughneck"
## Preselected battle track for a new opponent. Most existing opponents still say
## "REPLACEMUSIC" or "TEST", neither of which resolves to a file, so they play nothing.
## Must be a name the picker offers -- i.e. a file in Audio/BGM with "battle" in it.
const DEFAULT_MUSIC := "normal_battle (PTCG Normal Duel)"
const DEFAULT_PRIZE_CARDS := 6
const DEFAULT_MESSAGE_COLOUR := "grey"
const DEFAULT_CASH_REWARD := "100"
## Schedule a brand new character starts on: an empty days spec is "every day", and
## all four times. Both are what the grid opens showing, and both are easier to
## narrow down than to build up.
const DEFAULT_SLOTS := [{"days": "", "times": "M,A,E,N"}]

const FORM_FONT_SIZE := 21
const TITLE_FONT_SIZE := 32
const LABEL_WIDTH := 200
## The form is two fixed columns. They have to add up to less than the scroll's
## inner width -- horizontal scrolling is off, so anything wider is simply lost off
## the right of the screen.
const COLUMN_WIDTH := 880
const COLUMN_GAP := 46
const ROW_GAP := 6
const TEXT_ROWS := 2
const TEXT_ROW_HEIGHT := 30
## The stylebox's own padding, on top of the rows. Without it the last row is cut
## through the middle, which reads as a rendering fault rather than as "scroll me".
const TEXT_AREA_PADDING := 14
const ASSET_PREVIEW := Vector2(60, 60)

const FORM_MARGIN := 40
const SCROLL_TOP := 92
const SCROLL_HEIGHT := 924
## The status line and the two buttons, pinned below the scroll. Everything from
## here to the bottom of a 1080 screen is theirs.
const FOOTER_TOP := 1024
const FOOTER_HEIGHT := 48
# -----------------------------------------------------------------------------

const DECK_DIR := "res://NPC_and_Opponent_Data/Opponent_Deck_Data/"
## The "Deck rules" + "Match effects" sections (restrictions / match_effects). Preloaded, no
## class_name, so a fresh checkout never trips the editor's class cache.
const RulesEditor := preload("res://Scripts/Utilities/Opponent_Rules_Editor.gd")
## The IF -> THEN section (map-load gate + talk-time rules + trades), 2026-12-04.
const NpcRulesEditor := preload("res://Scripts/Utilities/Npc_Rules_Editor.gd")
const CONSTANTS_PATH := "res://NPC_and_Opponent_Data/All_NPC_Constant_Data.json"
const COIN_SHOP_PATH := "res://NPC_and_Opponent_Data/coin_shop_inventory.json"
const COSMETIC_SHOP_PATH := "res://NPC_and_Opponent_Data/cosmetic_shop_inventory.json"
const PROGRESS_SEED_PATH := "res://Player_Data/Player_Game_Progress.json"

## Gift types the form offers. `cash` and `energy_style` are deliberately left out
## -- cash gifts were dropped, and the five energy styles are years from being
## reachable. `pack_of_cards` is out because MapManager only push_warning()s it.
const GIFT_TYPES := ["none", "card", "coin", "costume", "sleeve", "pack", "available_pack", "trade"]
const GIFT_HINTS := {
	"none": "",
	"card": "Card ids, like  base1-4, base2-5",
	"coin": "Pick the coin below.",
	"costume": "Pick the costume below.",
	"sleeve": "Pick the sleeve below.",
	"pack": "Packs they hand over to open, like  base5_a, base5_b",
	"available_pack": "A pack to unlock in the shop, like  base4",
	"trade": "A card trade: their first line + the trade screen every talk until it is done, then the after line.",
}

## Which file each field belongs in. Anything in CONSTANT_FIELDS_* goes to
## All_NPC_Constant_Data.json unless the character file already overrides it;
## everything else is character-file only.
const CONSTANT_FIELDS_NPC := ["friendly_name", "sprite", "message_colour",
		"gift_type", "gift_value", "trade"]
const CONSTANT_FIELDS_OPP := ["sprite", "message_colour", "deck", "music",
		"prize_cards", "cash_reward", "coin_reward", "card_reward", "pack_reward",
		"costume_reward", "match_format", "stars", "restrictions", "match_effects"]

## Optional fields that can legitimately be emptied. An empty box writes nothing
## rather than an empty string, so without this list clearing a reward in edit mode
## would look like it worked and leave the old value in the file.
const CLEARABLE_FIELDS_NPC := ["gift_type", "gift_value", "fishing", "trade", "reactions", "requires"]
const CLEARABLE_FIELDS_OPP := ["coin_reward", "card_reward", "pack_reward",
		"costume_reward", "match_format", "sleeve_reward", "fishing", "stars",
		"restrictions", "match_effects", "requires"]

## The Difficulty dropdown. Index 0 = auto (the deck test decides, Opponent_Ratings.gd);
## 1-5 set it by hand; 6, 7 and 8 are the secret orange, red and purple stars
## (Opponent_Ratings.MAX_STARS). The placement tool's side panel has a clickable star
## picker for the same value.
const STAR_CHOICES := ["Automatic (from the deck test)", "1 star", "2 stars", "3 stars", "4 stars",
		"5 stars", "6 - secret orange (Card Elders)", "7 - secret red (gym leaders)",
		"8 - secret purple (Mewtwo only)"]

## The user's star rating per deck (+ any set rule that comes with it). Picking one of
## these decks fills Difficulty and the allowed sets while those are still untouched.
const DECK_RATINGS_PATH := "res://NPC_and_Opponent_Data/Deck_Ratings.json"

var _map_data: String = ""
var _mode: int = Mode.NEW
## What the form edits as -- "npcs" or "opponents" -- and which block of the constants
## file it reads and writes.
var _section: String = "npcs"
## Where the character lives in the MAP file. Usually the same as _section; differs for a
## character switched by a `"kind"` when-rule (an NPC by day who battles at night).
var _file_section: String = "npcs"
var _actor: Node2D = null

## The raw character body from the map file, and which `when` rule produced the
## actor today. -1 means the character's own top-level fields matched.
var _character_raw: Dictionary = {}
var _rule_index: int = -1
var _existing_name: String = ""

## Lowercased name -> true, across the constants file and every character file.
var _taken_names: Dictionary = {}
## Coin basename -> true for every coin already granted by anybody.
var _taken_coins: Dictionary = {}
## Sleeve basename -> Array of "where" notes, for every sleeve the player can already
## get: starter sleeves, shop stock, opponent sleeve_reward and NPC sleeve gifts.
## Only marked in the picker, never blocked -- an opponent's battle sleeve may
## legitimately be one a shop also sells.
var _used_sleeves: Dictionary = {}

var _root: Control = null
var _status: Label = null
var _confirm_btn: Button = null
var _scope_label: Label = null

# Widgets, looked up by field name so reading the form back is one loop.
var _w: Dictionary = {}
var _gift_group: ButtonGroup = null
var _gift_type: String = "none"

## When this character is on the map, as [{days, times}, ...]. A list rather than one
## pair because a schedule like "day 2 mornings, day 3 evenings" is two rules in the
## file; SchedulePickerOverlay hands the whole list back and _build_draft writes it.
var _slots: Array = []
## The when-rule indices `_slots` currently occupies, ascending. Empty when the
## character has no rules and its own top-level days/times are the schedule.
var _owner_rules: Array = []
## Slots belonging to the character's OTHER variants -- rules whose overrides differ
## from the one being edited. Shown in the grid as context, never editable there.
var _other_slots: Array = []

var _picker: AssetPickerOverlay = null
var _schedule_picker: SchedulePickerOverlay = null
## BGM that was playing before an audition, restored on the way out.
var _bgm_before_audition: String = ""
var _auditioning: bool = false


# ============================================================
# SETUP
# ============================================================

## `reserved_names` and `reserved_coins` are the drafts the placement tool is
## already holding but has not written yet. Without them, creating two characters
## before pressing Enter would derive the same key for both and let them grant the
## same coin -- the files on disk say nothing about a draft.
func setup(map_data: String, mode: int, actor: Node2D = null,
		reserved_names: Array = [], reserved_coins: Array = []) -> void:
	_map_data = map_data
	_mode = mode
	_actor = actor
	layer = 129
	_collect_taken_names()
	_collect_taken_coins()
	_collect_used_sleeves()
	for name in reserved_names:
		_taken_names[str(name).to_lower()] = true
	for coin in reserved_coins:
		_note_coin(coin)

	if _mode == Mode.EDIT:
		if not _load_existing():
			cancelled.emit()
			queue_free()
			return
		_build_form()
	else:
		_build_kind_choice()


## Pull the selected actor's real, resolved values out of the map file so the form
## opens showing exactly what is on screen right now.
func _load_existing() -> bool:
	if _actor == null or not is_instance_valid(_actor) or not _actor.has_meta("source"):
		return false
	var src: Dictionary = _actor.get_meta("source", {})
	_file_section = str(src.get("section", "npcs"))
	# The form (and the constants block) follows what the actor IS on screen, which a
	# `"kind"` when-rule can make different from where it lives in the map file.
	_section = str(src.get("spawned_as", _file_section))
	_existing_name = str(src.get("name", ""))
	_rule_index = int(src.get("rule", -1))
	var doc := CharacterSchedule.load_map(_map_data)
	var character = doc.get(_file_section, {}).get(_existing_name)
	if not (character is Dictionary):
		push_error("CharacterEditor: %s/%s not found in %s" % [_file_section, _existing_name, _map_data])
		return false
	_character_raw = character
	# The character's own name is not "taken" as far as it is concerned.
	_taken_names.erase(_existing_name.to_lower())
	return true


# ============================================================
# NAME AND COIN UNIQUENESS
# ============================================================

## Every character name in use anywhere. Uniqueness has to be global, not per-map:
## opponents_beaten, npc_interactions and gifts_received are all flat dictionaries
## keyed by this name, and so is the constants file.
func _collect_taken_names() -> void:
	var consts := _read_json(CONSTANTS_PATH)
	for section in ["npcs", "opponents"]:
		for name in consts.get(section, {}):
			_taken_names[str(name).to_lower()] = true
	for map_name in _character_files():
		var doc := _read_json(CharacterSchedule.DIR + map_name + ".json")
		for section in ["npcs", "opponents"]:
			for name in doc.get(section, {}):
				_taken_names[str(name).to_lower()] = true


## Every coin already handed out, so no two characters grant the same one. Covers
## opponent coin_reward, NPC coin gifts (including inside `when` rules), and the
## coin shop's stock.
func _collect_taken_coins() -> void:
	var consts := _read_json(CONSTANTS_PATH)
	for name in consts.get("opponents", {}):
		_note_coin(consts["opponents"][name].get("coin_reward", ""))
	for name in consts.get("npcs", {}):
		var body: Dictionary = consts["npcs"][name]
		if str(body.get("gift_type", "")) == "coin":
			_note_coin(body.get("gift_value", ""))

	for map_name in _character_files():
		var doc := _read_json(CharacterSchedule.DIR + map_name + ".json")
		for section in ["npcs", "opponents"]:
			for name in doc.get(section, {}):
				var body = doc[section][name]
				if not (body is Dictionary):
					continue
				_scan_body_for_coins(body)
				var rules = body.get("when")
				if rules is Array:
					for rule in rules:
						if rule is Dictionary:
							_scan_body_for_coins(rule)

	var shop := _read_json(COIN_SHOP_PATH)
	for entry in shop.get("coins", []):
		if entry is Dictionary:
			_note_coin(str(entry.get("filename", "")).get_basename())


func _scan_body_for_coins(body: Dictionary) -> void:
	_note_coin(body.get("coin_reward", ""))
	if str(body.get("gift_type", "")) == "coin":
		_note_coin(body.get("gift_value", ""))


func _note_coin(value: Variant) -> void:
	var text := str(value).strip_edges()
	# The data writes coins without an extension, but be forgiving either way --
	# a stray ".png" would otherwise let the same coin through twice.
	if text.ends_with(".png"):
		text = text.get_basename()
	if text != "":
		_taken_coins[text] = true


func _collect_used_sleeves() -> void:
	for sleeve in _read_json(PROGRESS_SEED_PATH).get("sleeves", []):
		_note_sleeve(sleeve, "starter")

	var consts := _read_json(CONSTANTS_PATH)
	for section in ["npcs", "opponents"]:
		for name in consts.get(section, {}):
			var body = consts[section][name]
			if body is Dictionary:
				_scan_body_for_sleeves(body, str(name))

	for map_name in _character_files():
		var doc := _read_json(CharacterSchedule.DIR + map_name + ".json")
		for section in ["npcs", "opponents"]:
			for name in doc.get(section, {}):
				var body = doc[section][name]
				if not (body is Dictionary):
					continue
				_scan_body_for_sleeves(body, str(name))
				var rules = body.get("when")
				if rules is Array:
					for rule in rules:
						if rule is Dictionary:
							_scan_body_for_sleeves(rule, str(name))

	# A shop block's "kind" is the default for its rows, a page's "kind" overrides
	# that, and a row's own "kind" overrides both (cosmetic_shop_inventory.json).
	var shops := _read_json(COSMETIC_SHOP_PATH)
	for shop_id in shops:
		var block = shops[shop_id]
		if not (block is Dictionary):
			continue
		var block_kind := str(block.get("kind", ""))
		var lists: Array = [[block_kind, block.get("items", [])]]
		for page in block.get("pages", []):
			if page is Dictionary:
				lists.append([str(page.get("kind", block_kind)), page.get("items", [])])
		for pair in lists:
			if not (pair[1] is Array):
				continue
			for row in pair[1]:
				if row is Dictionary and str(row.get("kind", pair[0])) == "sleeve":
					_note_sleeve(row.get("name", ""), "shop " + str(shop_id))


func _scan_body_for_sleeves(body: Dictionary, who: String) -> void:
	_note_sleeve(body.get("sleeve_reward", ""), who + " reward")
	if str(body.get("gift_type", "")) == "sleeve":
		_note_sleeve(body.get("gift_value", ""), who + " gift")


func _note_sleeve(value: Variant, where: String) -> void:
	var text := str(value).strip_edges()
	if text.ends_with(".png") or text.ends_with(".jpg"):
		text = text.get_basename()
	if text == "":
		return
	var notes: Array = _used_sleeves.get(text, [])
	if not (where in notes):
		notes.append(where)
	_used_sleeves[text] = notes


func _character_files() -> Array:
	var out: Array = []
	var dir := DirAccess.open(CharacterSchedule.DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append(fname.trim_suffix(".json"))
		fname = dir.get_next()
	dir.list_dir_end()
	return out


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}


## friendly -> a key nothing else uses. Follows the convention already in the data:
## Badman 1 / Badman 2, Gym Receptionist 1-4.
## Every character key (proper case), for the IF section's "Has talked to / Has beaten" lists.
func _all_character_names() -> Array:
	var seen: Dictionary = {}
	var consts := _read_json(CONSTANTS_PATH)
	for section in ["npcs", "opponents"]:
		for name in consts.get(section, {}):
			seen[str(name)] = true
	for map_name in _character_files():
		var doc := _read_json(CharacterSchedule.DIR + map_name + ".json")
		for section in ["npcs", "opponents"]:
			for name in doc.get(section, {}):
				seen[str(name)] = true
	seen.erase(_existing_name)   # offered as THIS NPC instead
	return seen.keys()


## Clearing the map gate while editing a `when` setup that has its own gate AND the character has one
## too: the save would erase both (PlacementTool clears a field everywhere), so it is refused instead.
func _requires_clear_is_shared() -> bool:
	if _mode != Mode.EDIT or _w["if_then"].requires() != null:
		return false
	return _overridden_in_rule("requires") and _character_raw.has("requires")


func _derive_unique_name(friendly: String) -> String:
	var base := friendly.strip_edges()
	if base == "":
		return ""
	if not _taken_names.has(base.to_lower()):
		return base
	var n := 2
	while _taken_names.has(("%s %d" % [base, n]).to_lower()):
		n += 1
	return "%s %d" % [base, n]


# ============================================================
# KIND CHOICE (new characters only)
# ============================================================

func _build_kind_choice() -> void:
	_root = _make_backdrop()
	# Centred on any screen width (the layout below is drawn for 1920).
	var ox: float = (get_viewport().get_visible_rect().size.x - 1920.0) / 2.0
	var title := Label.new()
	title.text = "What do you want to add?"
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.position = Vector2(0 + ox, 380)
	title.size = Vector2(1920, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(title)

	var npc_btn := Button.new()
	npc_btn.text = "Person\n(talks, may give a gift)"
	npc_btn.position = Vector2(195 + ox, 470)
	npc_btn.size = Vector2(360, 120)
	npc_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE + 3)
	npc_btn.pressed.connect(func(): _choose_kind("npcs"))
	_root.add_child(npc_btn)

	var opp_btn := Button.new()
	opp_btn.text = "Opponent\n(someone to battle)"
	opp_btn.position = Vector2(585 + ox, 470)
	opp_btn.size = Vector2(360, 120)
	opp_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE + 3)
	opp_btn.pressed.connect(func(): _choose_kind("opponents"))
	_root.add_child(opp_btn)

	# Not a character at all: hands straight over to PokemonSpawnEditor, which the
	# placement tool opens in place of this form.
	var pokemon_btn := Button.new()
	pokemon_btn.text = "Pokémon spawn\n(wild Pokémon)"
	pokemon_btn.position = Vector2(975 + ox, 470)
	pokemon_btn.size = Vector2(360, 120)
	pokemon_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE + 3)
	pokemon_btn.pressed.connect(func():
		pokemon_chosen.emit()
		queue_free())
	_root.add_child(pokemon_btn)

	# The map's four time-of-day flyer tables -- the way back into them once saved.
	var flyers_btn := Button.new()
	flyers_btn.text = "Flying Pokémon\n(this map's flocks)"
	flyers_btn.position = Vector2(1365 + ox, 470)
	flyers_btn.size = Vector2(360, 120)
	flyers_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE + 3)
	flyers_btn.pressed.connect(func():
		flyers_chosen.emit()
		queue_free())
	_root.add_child(flyers_btn)

	var hint := Label.new()
	hint.text = "Esc to cancel"
	hint.position = Vector2(0 + ox, 630)
	hint.size = Vector2(1920, 40)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	hint.add_theme_color_override("font_color", Color(0.86, 0.89, 0.96))
	_root.add_child(hint)


func _choose_kind(section: String) -> void:
	_section = section
	_file_section = section
	_root.queue_free()
	_root = null
	_build_form()


## Opaque, not translucent: at 0.94 the placement tool's HUD and the map itself
## showed through every heading, which is half of why the form was unreadable. The
## theme is set here so the whole form inherits it in one place.
func _make_backdrop() -> Control:
	var dim := ColorRect.new()
	dim.color = DebugFormTheme.BACKDROP
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.theme = DebugFormTheme.build()
	add_child(dim)
	return dim


# ============================================================
# THE FORM
# ============================================================

func _is_opponent() -> bool:
	return _section == "opponents"


## Being edited as a different kind from the map-file section it lives in.
func _kind_switched() -> bool:
	return _section != _file_section


func _build_form() -> void:
	_root = _make_backdrop()

	var title := Label.new()
	title.text = "%s %s" % ["Edit" if _mode == Mode.EDIT else "New",
			"opponent" if _is_opponent() else "person (NPC)"]
	title.position = Vector2(FORM_MARGIN, 12)
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	_root.add_child(title)

	_scope_label = Label.new()
	_scope_label.position = Vector2(FORM_MARGIN, 54)
	_scope_label.size = Vector2(1920 - FORM_MARGIN * 2, 30)
	_scope_label.clip_text = true
	_scope_label.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_scope_label.add_theme_color_override("font_color", DebugFormTheme.INK_DIM)
	_scope_label.text = _scope_text()
	_root.add_child(_scope_label)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(FORM_MARGIN, SCROLL_TOP)
	scroll.size = Vector2(1920 - FORM_MARGIN * 2, SCROLL_HEIGHT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	scroll.add_child(page)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	page.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	left.add_theme_constant_override("separation", ROW_GAP)
	columns.add_child(left)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(COLUMN_WIDTH, 0)
	right.add_theme_constant_override("separation", ROW_GAP)
	columns.add_child(right)

	_build_identity(left)
	if _is_opponent():
		_build_opponent_battle(left)
		var rules = RulesEditor.new()
		rules.changed.connect(_revalidate)
		left.add_child(rules)
		_w["rules"] = rules
		_build_opponent_rewards(right)
	else:
		_build_npc_gift(left)
	_build_dialogue(right)
	_clamp_widths(columns)

	# IF -> THEN, full width under both columns.
	var if_then = NpcRulesEditor.new()
	if_then.custom_minimum_size = Vector2(COLUMN_WIDTH * 2 + COLUMN_GAP, 0)
	if_then.setup(_is_opponent(), _existing_name, _all_character_names())
	if_then.changed.connect(_revalidate)
	page.add_child(if_then)
	_w["if_then"] = if_then

	_status = Label.new()
	_status.position = Vector2(FORM_MARGIN, FOOTER_TOP)
	_status.size = Vector2(1320, FOOTER_HEIGHT)
	_status.clip_text = true
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_root.add_child(_status)

	_confirm_btn = Button.new()
	_confirm_btn.text = "Done"
	_confirm_btn.theme_type_variation = "PrimaryButton"
	_confirm_btn.tooltip_text = "Puts them on the map. Press Enter in the placement tool to save."
	_confirm_btn.position = Vector2(1400, FOOTER_TOP)
	_confirm_btn.size = Vector2(220, FOOTER_HEIGHT)
	_confirm_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_confirm_btn.pressed.connect(_confirm)
	_root.add_child(_confirm_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.tooltip_text = "Esc"
	cancel_btn.position = Vector2(1640, FOOTER_TOP)
	cancel_btn.size = Vector2(220, FOOTER_HEIGHT)
	cancel_btn.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	cancel_btn.pressed.connect(_cancel)
	_root.add_child(cancel_btn)

	if _mode == Mode.EDIT:
		_load_values_into_form()
	else:
		_apply_new_defaults()
	_revalidate()


## Which days and times a save would rewrite -- the same blast radius the placement
## tool spells out before Enter, for the same reason.
func _scope_text() -> String:
	if _mode == Mode.NEW:
		return "Fill this in, press Done, then put them where you want them. Nothing is saved until you press Enter in the placement tool."
	if _rule_index < 0:
		var rules = _character_raw.get("when")
		if rules is Array and not rules.is_empty():
			return "Changes here apply on every day they appear, unless a day has its own setting."
		return "Changes here apply on every day they appear."
	return "This person has different setups on different days. You are editing the one for today; anything it shares with the others changes for them too."


## The same question for the schedule grid, which rewrites whole rules rather than
## fields: which of the character's rules are this variant's, and therefore replaced
## wholesale by whatever comes back from the grid.
func _schedule_scope_text() -> String:
	if _mode == Mode.NEW:
		return "Tick the days and times they should be on this map."
	if _owner_rules.is_empty():
		return "Tick the days and times they should be on this map."
	var numbers: Array = []
	for index in _owner_rules:
		numbers.append("#%d" % int(index))
	if _other_slots.is_empty():
		return "Tick the days and times they should be on this map."
	return "Tick the days and times for this setup. Grey squares belong to their other setups (different dialogue or spot)."


# ---- section builders --------------------------------------------------------

func _build_identity(col: VBoxContainer) -> void:
	_add_heading(col, "Who they are")

	_w["sprite"] = _add_asset_row(col, "Sprite", AssetPickerOverlay.Kind.SPRITE)

	if _is_opponent():
		# Opponents have no friendly_name -- MapManager upper-cases the unique key
		# straight into the message box, so this string is what the player reads.
		var name_edit := _make_line_edit("The name the player sees", 60)
		name_edit.text_changed.connect(func(_t: String): _on_name_changed())
		_w["name"] = name_edit
		_add_row(col, "Name", name_edit)
	else:
		var friendly := _make_line_edit("The name shown when they talk", 40)
		friendly.text_changed.connect(func(_t: String): _on_name_changed())
		_w["friendly_name"] = friendly
		_add_row(col, "Friendly name", friendly)

	var key_label := Label.new()
	key_label.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	key_label.add_theme_color_override("font_color", DebugFormTheme.INK_DIM)
	_w["unique_key"] = key_label
	_add_row(col, "Saved as", key_label)

	# Renaming rewrites the key EVERYWHERE: every map file, the constants file, every
	# `beaten:` / `met:` gate and the difficulty ratings (the placement tool does it on
	# confirm). Scripts that name the character in code are listed, not edited.
	if _mode == Mode.EDIT:
		var rename := _make_line_edit("Type a new name to rename them everywhere", 60)
		rename.text_changed.connect(func(_t: String): _revalidate())
		_w["rename_to"] = rename
		_add_row(col, "Rename", rename)

	var colour := OptionButton.new()
	colour.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	for key in MessageBoxTheme.THEMES:
		# "match" is the in-match box's own accent, never a speaker's.
		if str(key) != "match":
			colour.add_item(str(key))
	colour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_w["message_colour"] = colour
	_add_row(col, "Message colour", colour)

	_add_heading(col, "When they are here")

	# One button rather than a days box and four tick boxes. "1-2,4/2" is a correct
	# and unreadable way to say when somebody is on the map; the grid behind this
	# button says the same thing as ticks against day numbers, and can also say
	# things a single days/times pair cannot.
	#
	# Laid out like the Deck and Music rows -- value on the left, the control that
	# changes it on the right. A lone white plate showing a value is indistinguishable
	# from the text fields above it, and nothing would say it could be clicked.
	var schedule_row := HBoxContainer.new()
	schedule_row.add_theme_constant_override("separation", 10)
	var schedule := Button.new()
	schedule.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	schedule.alignment = HORIZONTAL_ALIGNMENT_LEFT
	schedule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	schedule.pressed.connect(_open_schedule_picker)
	_w["schedule"] = schedule
	schedule_row.add_child(schedule)
	var pick_days := Button.new()
	pick_days.text = "Change..."
	pick_days.custom_minimum_size = Vector2(150, 0)
	pick_days.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	pick_days.pressed.connect(_open_schedule_picker)
	schedule_row.add_child(pick_days)
	_add_row(col, "When", schedule_row)

	var loop := CheckBox.new()
	loop.text = "Comes back when the calendar repeats (untick for story characters)"
	loop.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	loop.button_pressed = true
	_w["loop"] = loop
	_add_row(col, "Repeats", loop)

	# Holds a rod facing the way their idle_<dir> pattern pins them; puts it away while
	# talked to. See WorldObjectBase._setup_fishing_rod.
	var fishing := CheckBox.new()
	fishing.text = "Holding a fishing rod (they must stand facing one way)"
	fishing.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_w["fishing"] = fishing
	_add_row(col, "Fishing", fishing)


## Deck_Ratings.json: fill Difficulty while it is still Automatic, and tick the deck's
## allowed sets while no set is ticked. Never overwrites anything already chosen.
func _apply_deck_rating(deck_name: String) -> void:
	if not FileAccess.file_exists(DECK_RATINGS_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DECK_RATINGS_PATH))
	if not (parsed is Dictionary) or not (parsed.get("decks") is Dictionary):
		return
	var rating = parsed["decks"].get(deck_name)
	if not (rating is Dictionary):
		return
	var stars := int(rating.get("stars", 0))
	if stars > 0 and _w.has("stars") and _w["stars"].selected == 0:
		_w["stars"].select(clampi(stars, 0, STAR_CHOICES.size() - 1))
	var sets = rating.get("allowed_set_ids", [])
	if sets is Array and not sets.is_empty() and _w.has("rules"):
		var rules: Dictionary = _w["rules"].restrictions()
		var ticked = rules.get("allowed_set_ids", [])
		if not (ticked is Array) or ticked.is_empty():
			rules["allowed_set_ids"] = sets.duplicate()
			_w["rules"].load_from(rules, _w["rules"].match_effects())


func _build_opponent_battle(col: VBoxContainer) -> void:
	_add_heading(col, "The battle")

	var deck_row := HBoxContainer.new()
	deck_row.add_theme_constant_override("separation", 10)
	var deck_edit := _make_line_edit("Deck name", 60)
	deck_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_edit.text_changed.connect(func(_t: String): _revalidate())
	_w["deck"] = deck_edit
	deck_row.add_child(deck_edit)
	var deck_pick := OptionButton.new()
	deck_pick.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	deck_pick.custom_minimum_size = Vector2(260, 0)
	deck_pick.add_item("Pick a deck...")
	for name in _list_basenames(DECK_DIR, ".json"):
		deck_pick.add_item(str(name))
	deck_pick.item_selected.connect(func(idx: int):
		if idx > 0:
			deck_edit.text = deck_pick.get_item_text(idx)
			_apply_deck_rating(deck_edit.text)
			_revalidate())
	deck_row.add_child(deck_pick)
	_add_row(col, "Deck", deck_row)

	var music_row := HBoxContainer.new()
	music_row.add_theme_constant_override("separation", 10)
	var music := OptionButton.new()
	music.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Battle tracks only. Audio/BGM also holds the map, menu and shop music, and none of
	# that belongs on an opponent -- the Sound Manager tells the two apart by filename.
	for name in SoundManagerScript.list_battle_bgm():
		music.add_item(name)
	# Track names run to eighty characters and the box is half that wide, so the
	# whole name lives in the tooltip.
	music.item_selected.connect(func(idx: int): music.tooltip_text = music.get_item_text(idx))
	_w["music"] = music
	music_row.add_child(music)
	var audition := Button.new()
	audition.text = "Play"
	audition.custom_minimum_size = Vector2(110, 0)
	audition.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	audition.pressed.connect(_toggle_audition.bind(audition))
	music_row.add_child(audition)
	_add_row(col, "Music", music_row)

	var prizes := SpinBox.new()
	prizes.min_value = 1
	prizes.max_value = 6
	prizes.value = DEFAULT_PRIZE_CARDS
	prizes.get_line_edit().add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_w["prize_cards"] = prizes
	_add_row(col, "Prize cards", prizes)

	var bo3 := CheckBox.new()
	bo3.text = "Best of 3 (first to two wins)"
	bo3.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	_w["match_format"] = bo3
	_add_row(col, "Match format", bo3)

	# Shown as stars on the challenge box. Auto = the placement tool's DECK TEST.
	var stars := OptionButton.new()
	stars.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	stars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for choice in STAR_CHOICES:
		stars.add_item(choice)
	_w["stars"] = stars
	_add_row(col, "Difficulty", stars)

	_w["sleeve"] = _add_asset_row(col, "Sleeve", AssetPickerOverlay.Kind.SLEEVE)

	var grant := CheckBox.new()
	grant.text = "Give the player this sleeve when they first win"
	grant.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	grant.toggled.connect(func(_p: bool): _revalidate())
	_w["sleeve_reward"] = grant
	_add_row(col, "", grant)


func _build_opponent_rewards(col: VBoxContainer) -> void:
	_add_heading(col, "Rewards for the first win")

	var cash := _make_line_edit("100", 8)
	cash.text_changed.connect(func(_t: String): _revalidate())
	_w["cash_reward"] = cash
	_add_row(col, "Cash", cash)

	_w["coin_reward"] = _add_asset_row(col, "Coin", AssetPickerOverlay.Kind.COIN)

	var card := _make_line_edit("Card ids, like  base1-4, base2-5", 200)
	_w["card_reward"] = card
	_add_row(col, "Cards", card)

	# The value is the pack ART BASENAME from Image_Assets/Packs/ — "gym1_a", not
	# "Gym1-a". The UNDERSCORE matters: PackOpeningManager takes everything before
	# the last underscore as the set id to roll cards from, so a hyphenated name
	# rolls nothing. Match_End_Outro drops any name with no art on disk and pushes
	# an error naming the file it looked for.
	# Granted on the FIRST win only, like every other reward.
	var pack := _make_line_edit("Pack names, like  gym1_a, base5_c", 120)
	_w["pack_reward"] = pack
	_add_row(col, "Packs", pack)

	_w["costume_reward"] = _add_asset_row(col, "Costume", AssetPickerOverlay.Kind.COSTUME, true)


func _build_npc_gift(col: VBoxContainer) -> void:
	_add_heading(col, "Gift")

	_gift_group = ButtonGroup.new()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 20)
	for gift in GIFT_TYPES:
		var cb := CheckBox.new()
		cb.text = {"none": "Nothing", "card": "Cards", "coin": "Coin", "costume": "Costume", "sleeve": "Sleeve", "pack": "Packs", "available_pack": "Shop unlock", "trade": "Trade"}.get(str(gift), str(gift))
		cb.button_group = _gift_group
		cb.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
		cb.set_meta("gift", str(gift))
		if str(gift) == "none":
			cb.button_pressed = true
		grid.add_child(cb)
	_gift_group.pressed.connect(_on_gift_type_changed)
	_add_row(col, "Gift type", grid)

	var hint := Label.new()
	hint.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	hint.add_theme_color_override("font_color", Color(0.86, 0.89, 0.96))
	_w["gift_hint"] = hint
	_add_row(col, "", hint)

	var value := _make_line_edit("", 200)
	value.text_changed.connect(func(_t: String): _revalidate())
	_w["gift_value"] = value
	_add_row(col, "Gift value", value)

	_w["gift_asset"] = _add_asset_row(col, "Gift asset", AssetPickerOverlay.Kind.COIN)

	# Trade: what the player gives / gets ("base2-68 x2, base3-50"), with the friendly names.
	var tf: Dictionary = NpcRulesEditor.make_trade_fields(_revalidate)
	_w["trade_box"] = tf["box"]
	_w["trade_give"] = tf["give"]
	_w["trade_receive"] = tf["receive"]
	col.add_child(tf["box"])
	_set_gift_visibility()


func _build_dialogue(col: VBoxContainer) -> void:
	_add_heading(col, "What they say")
	_w["meet"] = _add_text_area(col, "First time you talk to them")
	_w["repeat"] = _add_text_area(col, "Every time after that")
	if _is_opponent():
		_w["first_win"] = _add_text_area(col, "When you beat them the first time")
		_w["rematch_win"] = _add_text_area(col, "When you beat them again")
		_w["loss"] = _add_text_area(col, "When they beat you")


# ---- widget helpers ----------------------------------------------------------

## Stop any single widget from widening the column it sits in.
##
## This is what pushed the opponent form's right-hand column off the screen: an
## OptionButton defaults to fit_to_longest_item, so the music picker -- whose longest
## entry is "Gym Leader Challenge Battle (PTCG2 Duel Vs Fortress Leader)"
## -- claimed a minimum width far past the column, and with horizontal scrolling disabled
## everything to its right went past 1920 and was clipped away. A Button or Label
## sized to its own text does the same thing more quietly.
##
## Clipping is a backstop, not the plan: every caption is written to fit. It only
## bites when a value on disk is longer than expected, and losing the tail of a
## costume name beats losing the CONFIRM button.
func _clamp_widths(node: Node) -> void:
	for child in node.get_children():
		if child is OptionButton:
			child.fit_to_longest_item = false
			child.clip_text = true
			child.alignment = HORIZONTAL_ALIGNMENT_LEFT
		elif child is CheckBox or child is CheckButton:
			# Deliberately not clipped. clip_text drops a Button's minimum width to
			# zero, which is harmless for a widget told to expand but collapses a
			# check box in a GridContainer down to its tick. Their captions are kept
			# short enough to fit instead.
			pass
		elif child is Label and child.autowrap_mode != TextServer.AUTOWRAP_OFF:
			# A wrapping label already fits its width; clip_text would collapse it to
			# zero height (the rules section's hints and preview vanished that way).
			pass
		elif child is Button or child is Label:
			child.clip_text = true
		_clamp_widths(child)


func _add_heading(col: VBoxContainer, text: String) -> void:
	# No spacer above the first heading in a column -- it would be a gap under the
	# title, and the opponent form has no vertical room to spare.
	if col.get_child_count() > 0:
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, 10)
		col.add_child(spacer)
	var heading := DebugFormTheme.heading(text)
	heading.get_child(0).add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	col.add_child(heading)


func _add_row(col: VBoxContainer, label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	label.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	col.add_child(row)


func _make_line_edit(placeholder: String, max_length: int) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.max_length = max_length
	edit.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	return edit


## Caption and box are one group, tight together, with the column's normal gap only
## between groups -- five equally spaced captions read as if each one belonged to the
## box above it.
func _add_text_area(col: VBoxContainer, label_text: String) -> TextEdit:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 2)
	col.add_child(group)

	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	group.add_child(label)

	var edit := TextEdit.new()
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.custom_minimum_size = Vector2(0, TEXT_ROWS * TEXT_ROW_HEIGHT + TEXT_AREA_PADDING)
	edit.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	group.add_child(edit)
	return edit


## A picker button plus a live preview of what is currently chosen. `append` makes
## the picker add to a comma list rather than replace -- costume_reward supports
## several, and the data already uses that.
func _add_asset_row(col: VBoxContainer, label_text: String, kind: int,
		append: bool = false) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var preview := TextureRect.new()
	preview.custom_minimum_size = ASSET_PREVIEW
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(preview)

	var button := Button.new()
	button.text = "None"
	button.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
	# Left, not centred: costume_reward holds a comma list, and a centred clip would
	# eat the first name as well as the last.
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("kind", kind)
	button.set_meta("preview", preview)
	button.set_meta("append", append)
	button.set_meta("value", "")
	button.pressed.connect(_open_picker.bind(button))
	row.add_child(button)

	if append:
		var clear := Button.new()
		clear.text = "Clear"
		clear.custom_minimum_size = Vector2(110, 0)
		clear.add_theme_font_size_override("font_size", FORM_FONT_SIZE)
		clear.pressed.connect(func(): _set_asset(button, ""))
		row.add_child(clear)

	_add_row(col, label_text, row)
	return button


func _list_basenames(folder: String, suffix: String) -> Array:
	var names: Dictionary = {}
	var dir := DirAccess.open(folder)
	if dir == null:
		return []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean := fname
			if clean.ends_with(".import"):
				clean = clean.trim_suffix(".import")
			elif clean.ends_with(".remap"):
				clean = clean.trim_suffix(".remap")
			if clean.ends_with(suffix):
				names[clean.trim_suffix(suffix)] = true
		fname = dir.get_next()
	dir.list_dir_end()
	var out: Array = names.keys()
	out.sort_custom(func(a, b): return str(a).naturalnocasecmp_to(str(b)) < 0)
	return out


# ============================================================
# PICKERS
# ============================================================

func _open_picker(button: Button) -> void:
	if _picker != null and is_instance_valid(_picker):
		return
	var kind: int = int(button.get_meta("kind"))
	var current := str(button.get_meta("value", ""))
	var unavailable: Dictionary = {}
	if kind == AssetPickerOverlay.Kind.COIN:
		unavailable = _taken_coins
	var marked: Dictionary = {}
	if kind == AssetPickerOverlay.Kind.SLEEVE:
		for sleeve in _used_sleeves:
			marked[sleeve] = ", ".join(_used_sleeves[sleeve])
	# An appending field starts each pick fresh rather than preselecting the last
	# one, so the picker is not scrolled to a costume you already added.
	if bool(button.get_meta("append", false)):
		current = ""
	_picker = AssetPickerOverlay.new()
	get_tree().current_scene.add_child(_picker)
	_picker.picked.connect(func(value: String): _set_asset(button, value))
	_picker.setup(kind, current, unavailable, kind == AssetPickerOverlay.Kind.SPRITE and _is_opponent(),
			[], marked)


func _set_asset(button: Button, value: String) -> void:
	var final_value := value
	if bool(button.get_meta("append", false)) and value != "":
		var existing := str(button.get_meta("value", ""))
		if existing != "":
			# Do not add the same costume twice -- the outro would skip the duplicate
			# anyway, but it reads as a mistake in the file.
			var parts := existing.split(",")
			for part in parts:
				if part.strip_edges() == value:
					return
			final_value = existing + ", " + value
	button.set_meta("value", final_value)
	button.text = final_value if final_value != "" else "None"
	# The button is narrower than some asset names, so the full value has to be
	# readable somewhere.
	button.tooltip_text = final_value

	var preview: TextureRect = button.get_meta("preview")
	if preview != null and is_instance_valid(preview):
		# A comma list previews its first entry; there is one preview slot.
		var first: String = final_value.split(",")[0].strip_edges() if final_value != "" else ""
		preview.texture = _preview_texture(int(button.get_meta("kind")), first)
	_revalidate()


func _preview_texture(kind: int, value: String) -> Texture2D:
	if value == "":
		return null
	match kind:
		AssetPickerOverlay.Kind.SPRITE:
			return AssetPickerOverlay.sprite_frame(value)
		AssetPickerOverlay.Kind.COIN:
			return _load_first(AssetPickerOverlay.COIN_DIR, value)
		AssetPickerOverlay.Kind.SLEEVE:
			return _load_first(AssetPickerOverlay.SLEEVE_DIR, value)
		AssetPickerOverlay.Kind.COSTUME:
			return _load_first(AssetPickerOverlay.COSTUME_DIR, value)
	return null


func _load_first(folder: String, value: String) -> Texture2D:
	for ext in [".png", ".jpg"]:
		var path: String = folder + value + ext
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _asset_value(key: String) -> String:
	var button = _w.get(key)
	if button == null:
		return ""
	return str(button.get_meta("value", ""))


# ============================================================
# SCHEDULE GRID
# ============================================================

func _open_schedule_picker() -> void:
	if _schedule_picker != null and is_instance_valid(_schedule_picker):
		return
	_schedule_picker = SchedulePickerOverlay.new()
	get_tree().current_scene.add_child(_schedule_picker)
	_schedule_picker.picked.connect(func(slots: Array):
		_slots = slots
		_refresh_schedule_button()
		_revalidate())
	var who := _typed_name()
	if who == "":
		who = "NEW " + ("OPPONENT" if _is_opponent() else "NPC")
	_schedule_picker.setup(_slots, _other_slots, _calendar(),
			"When is %s here?" % who, _schedule_scope_text())


## The map's calendar block, so the grid can say which days the loop generates.
func _calendar() -> Dictionary:
	var doc := CharacterSchedule.load_map(_map_data)
	var calendar = doc.get("calendar", {})
	return calendar if calendar is Dictionary else {}


func _refresh_schedule_button() -> void:
	var button: Button = _w.get("schedule")
	if button == null:
		return
	if _slots.is_empty():
		button.text = "Never. Click to choose when they appear."
		button.tooltip_text = ""
		return
	# One slot fits spelled out, which is the common case and much easier to read at
	# a glance. Several have to go compact, and the tooltip carries the long form.
	button.text = SchedulePickerOverlay.summarise_long(_slots) if _slots.size() == 1 \
			else SchedulePickerOverlay.summarise(_slots)
	button.tooltip_text = SchedulePickerOverlay.summarise_long(_slots)


# ============================================================
# GIFT TYPE
# ============================================================

func _on_gift_type_changed(button: BaseButton) -> void:
	_gift_type = str(button.get_meta("gift", "none"))
	_set_gift_visibility()
	_revalidate()


func _set_gift_visibility() -> void:
	var uses_picker := _gift_type in ["coin", "costume", "sleeve"]
	var uses_text := _gift_type in ["card", "pack", "available_pack"]
	_w["gift_value"].get_parent().visible = uses_text
	_w["trade_box"].visible = _gift_type == "trade"
	_w["gift_asset"].get_parent().get_parent().visible = uses_picker
	_w["gift_hint"].text = str(GIFT_HINTS.get(_gift_type, ""))
	if uses_picker:
		var kind: int = AssetPickerOverlay.Kind.COIN
		if _gift_type == "costume":
			kind = AssetPickerOverlay.Kind.COSTUME
		elif _gift_type == "sleeve":
			kind = AssetPickerOverlay.Kind.SLEEVE
		# Switching gift kind invalidates whatever was picked for the old one.
		if int(_w["gift_asset"].get_meta("kind")) != kind:
			_w["gift_asset"].set_meta("kind", kind)
			_set_asset(_w["gift_asset"], "")


# ============================================================
# MUSIC AUDITION
# ============================================================

func _toggle_audition(button: Button) -> void:
	if _auditioning:
		_stop_audition()
		button.text = "Play"
		return
	var music: OptionButton = _w.get("music")
	if music == null or music.selected < 0:
		return
	# Remember what the map was playing so closing the form puts it back. Re-read
	# each time: a second audition starts from the restored map track, not from the
	# first audition.
	_bgm_before_audition = SoundManagerScript._current_bgm_path
	_auditioning = true
	button.text = "Stop"
	# The preview runs on its own audio bus, so it stays audible with the music slider
	# muted — muting the overworld loop while assigning tracks is the normal way to work.
	# The map track is stopped anyway so the two never play over each other.
	SoundManagerScript.stop_bgm()
	SoundManagerScript.play_audition_bgm(music.get_item_text(music.selected))


func _stop_audition() -> void:
	if not _auditioning:
		return
	_auditioning = false
	SoundManagerScript.stop_audition_bgm()
	if _bgm_before_audition != "":
		SoundManagerScript.play_bgm(_bgm_before_audition, true)


# ============================================================
# LOADING EXISTING VALUES
# ============================================================

func _apply_new_defaults() -> void:
	_set_asset(_w["sprite"], DEFAULT_SPRITE)
	_select_option(_w["message_colour"], DEFAULT_MESSAGE_COLOUR)
	_slots = DEFAULT_SLOTS.duplicate(true)
	_refresh_schedule_button()
	if _is_opponent():
		_select_music(DEFAULT_MUSIC)
		_w["cash_reward"].text = DEFAULT_CASH_REWARD


## The character's values as they resolve right now: its own fields, with the
## matched `when` rule layered on top, with the constants file underneath.
func _resolved_body() -> Dictionary:
	var body: Dictionary = {}
	for key in _character_raw:
		if key not in CharacterSchedule.SCHEDULE_KEYS:
			body[key] = _character_raw[key]
	var rules = _character_raw.get("when")
	if rules is Array and _rule_index >= 0 and _rule_index < rules.size():
		var hit = rules[_rule_index]
		if hit is Dictionary:
			for key in hit:
				if key in ["days", "times"]:
					continue
				if hit[key] == null:
					body.erase(key)
				else:
					body[key] = hit[key]
	var consts = _read_json(CONSTANTS_PATH).get(_section, {}).get(_existing_name, {})
	if consts is Dictionary:
		for key in consts:
			if not body.has(key):
				body[key] = consts[key]
	return body


## The schedule the grid opens on, split into what this variant owns and what the
## character's other variants own.
##
## days/times are schedule keys and are stripped before the entry is built, so they
## come from the raw body rather than the resolved one. A character with no when-rules
## has exactly one slot: its own top-level pair. A character with rules owns every
## rule that overrides precisely what the matched one overrides -- two rules differing
## only in days and times are two slots of ONE appearance, which is what 247 of the
## 344 rules in the data are. A rule that overrides anything else is a different
## variant, with its own dialogue and position, and is not this form's to rewrite.
func _load_schedule() -> void:
	_slots = []
	_owner_rules = []
	_other_slots = []
	var rules = _character_raw.get("when")
	if not (rules is Array) or rules.is_empty():
		_slots = [{
			"days": str(_character_raw.get("days", "")),
			"times": str(_character_raw.get("times", "")),
		}]
		_refresh_schedule_button()
		return
	# A stale -1 (the file was edited by hand since the map loaded) falls back to the
	# first rule rather than showing an empty grid.
	var matched: int = clampi(_rule_index, 0, rules.size() - 1)
	var mine := _content_signature(rules[matched])
	for i in rules.size():
		var rule = rules[i]
		if not (rule is Dictionary):
			continue
		var slot: Dictionary = {
			"days": str(rule.get("days", "")), "times": str(rule.get("times", "")),
		}
		if _content_signature(rule) == mine:
			_owner_rules.append(i)
			_slots.append(slot)
		else:
			slot["rule"] = i
			_other_slots.append(slot)
	_refresh_schedule_button()


## Everything a when-rule states APART from when it applies, in a stable order, so
## two rules that differ only in days and times compare equal.
func _content_signature(rule: Dictionary) -> String:
	var keys: Array = []
	for key in rule:
		if key not in ["days", "times"]:
			keys.append(str(key))
	keys.sort()
	var parts: Array = []
	for key in keys:
		parts.append(str(key) + "=" + JSON.stringify(rule[key]))
	return "|".join(parts)


func _load_values_into_form() -> void:
	var body := _resolved_body()
	var says = body.get("says", {})
	if not (says is Dictionary):
		says = {}

	_set_asset(_w["sprite"], str(body.get("sprite", "")))
	_select_option(_w["message_colour"], str(body.get("message_colour", DEFAULT_MESSAGE_COLOUR)))

	if _is_opponent():
		_w["name"].text = _existing_name
	else:
		_w["friendly_name"].text = str(body.get("friendly_name", _existing_name))
	# Renaming is not offered: the name is the key in the map file, the key in the
	# constants file, the target of every `beaten:` / `met:` gate, and the key the
	# save file records progress under. Changing one side and not the others is how
	# the migration made every NPC lose its sprite.
	_w["unique_key"].text = _existing_name

	_load_schedule()
	_w["loop"].button_pressed = bool(_character_raw.get("loop", true))
	_w["fishing"].button_pressed = bool(body.get("fishing", false))

	_w["meet"].text = str(says.get("meet", ""))
	_w["repeat"].text = str(says.get("repeat", ""))

	if _is_opponent():
		_w["deck"].text = str(body.get("deck", ""))
		_select_music(str(body.get("music", "")))
		_w["prize_cards"].value = int(body.get("prize_cards", DEFAULT_PRIZE_CARDS))
		_w["match_format"].button_pressed = str(body.get("match_format", "")) == "best_of_3"
		_w["stars"].select(clampi(int(body.get("stars", 0)), 0, STAR_CHOICES.size() - 1))
		_set_asset(_w["sleeve"], str(body.get("sleeve", "")))
		var granted := str(body.get("sleeve_reward", ""))
		_w["sleeve_reward"].button_pressed = granted != ""
		_w["cash_reward"].text = str(body.get("cash_reward", ""))
		var own_coin := str(body.get("coin_reward", ""))
		# This character's own coin must stay choosable in its own picker.
		_taken_coins.erase(own_coin)
		_set_asset(_w["coin_reward"], own_coin)
		_w["card_reward"].text = str(body.get("card_reward", ""))
		_w["pack_reward"].text = str(body.get("pack_reward", ""))
		_set_asset(_w["costume_reward"], str(body.get("costume_reward", "")))
		_w["rules"].load_from(body.get("restrictions", {}), body.get("match_effects", []))
		_w["first_win"].text = str(says.get("first_win", ""))
		_w["rematch_win"].text = str(says.get("rematch_win", ""))
		_w["loss"].text = str(says.get("loss", ""))
	else:
		var gift := str(body.get("gift_type", "none"))
		if gift == "" or not (gift in GIFT_TYPES):
			gift = "none"
		var trade = body.get("trade", {})
		if trade is Dictionary and not trade.is_empty():
			gift = "trade"
			_w["trade_give"].text = NpcRulesEditor.cards_text(trade.get("give", {}))
			_w["trade_receive"].text = NpcRulesEditor.cards_text(trade.get("receive", {}))
			_w["trade_give"].text_changed.emit(_w["trade_give"].text)
			_w["trade_receive"].text_changed.emit(_w["trade_receive"].text)
		for cb in _gift_group.get_buttons():
			cb.button_pressed = str(cb.get_meta("gift", "")) == gift
		_gift_type = gift
		_set_gift_visibility()
		var gift_value := str(body.get("gift_value", ""))
		if gift in ["coin", "costume", "sleeve"]:
			_set_asset(_w["gift_asset"], gift_value)
		elif gift != "trade":
			_w["gift_value"].text = gift_value
	_w["if_then"].load_from(body.get("requires"), body.get("reactions", []))


## get_item_text(-1) is an error, and an OptionButton whose folder listing came back
## empty has nothing selected. Fall back rather than write a broken value.
func _option_value(option: OptionButton, fallback: String) -> String:
	if option == null or option.selected < 0 or option.selected >= option.item_count:
		return fallback
	return option.get_item_text(option.selected)


## Point the music picker at a stored value.
##
## The list only offers battle tracks, so anything else a character is already carrying --
## a location track, or one of the "REPLACEMUSIC" / "TEST" placeholders still scattered
## through the data -- is appended as a one-off entry first. Without that _select_option
## would quietly fall back to item 0 and CONFIRM would rewrite the character's track to
## whatever happens to sort first.
func _select_music(value: String) -> void:
	var music: OptionButton = _w.get("music")
	if music == null:
		return
	value = value.strip_edges()
	if value != "" and not _has_option(music, value):
		music.add_item(value)
	_select_option(music, value)


func _has_option(option: OptionButton, value: String) -> bool:
	for i in option.item_count:
		if option.get_item_text(i) == value:
			return true
	return false


func _select_option(option: OptionButton, value: String) -> void:
	for i in option.item_count:
		if option.get_item_text(i) == value:
			option.select(i)
			option.tooltip_text = value
			return
	if option.item_count > 0 and option.selected < 0:
		option.select(0)
		option.tooltip_text = option.get_item_text(0)


# ============================================================
# VALIDATION
# ============================================================

func _on_name_changed() -> void:
	if _mode == Mode.EDIT:
		return
	var typed := _typed_name()
	var derived := _derive_unique_name(typed)
	if derived == "":
		_w["unique_key"].text = "-"
	elif derived == typed:
		_w["unique_key"].text = derived
	else:
		_w["unique_key"].text = "%s   (\"%s\" is already used)" % [derived, typed]
	_revalidate()


## The key typed into Rename to, or "" when it is not being renamed.
func _rename_target() -> String:
	if not _w.has("rename_to"):
		return ""
	var typed: String = _w["rename_to"].text.strip_edges()
	return "" if typed == _existing_name else typed


func _typed_name() -> String:
	if _is_opponent():
		return _w["name"].text.strip_edges()
	return _w["friendly_name"].text.strip_edges()


func _problems() -> Array:
	var out: Array = []
	if _typed_name() == "":
		out.append("a name")
	if _asset_value("sprite") == "":
		out.append("a sprite")
	# The grid cannot produce a malformed spec, only an empty one -- and a character
	# with no slots would never appear anywhere.
	if _slots.is_empty():
		out.append("when they appear")
	var rename_to := _rename_target()
	if rename_to != "" and _taken_names.has(rename_to.to_lower()):
		out.append("a different new name (\"%s\" is already used)" % rename_to)
	if _is_opponent():
		if _w["deck"].text.strip_edges() == "":
			out.append("a deck")
		if _asset_value("sleeve") == "":
			out.append("a sleeve")
		var cash: String = _w["cash_reward"].text.strip_edges()
		if cash != "" and not cash.is_valid_int():
			out.append("cash as a whole number")
	else:
		if _gift_type in ["coin", "costume", "sleeve"] and _asset_value("gift_asset") == "":
			out.append("which gift to give")
		if _gift_type in ["card", "pack", "available_pack"] \
				and _w["gift_value"].text.strip_edges() == "":
			out.append("what the gift is")
		if _gift_type == "trade":
			for side in ["trade_give", "trade_receive"]:
				var p: String = NpcRulesEditor.trade_problem(_w[side].text)
				if p != "":
					out.append("trade: %s (%s)" % [p, "player gives" if side == "trade_give" else "player gets"])
	if _w.has("if_then"):
		out.append_array(_w["if_then"].problems())
		if _requires_clear_is_shared():
			out.append("a map condition (this setup shares its gate with the others - clear it in the file)")
	return out


func _revalidate() -> void:
	if _confirm_btn == null or _status == null:
		return
	var problems := _problems()
	_confirm_btn.disabled = not problems.is_empty()
	if problems.is_empty():
		_status.text = "Ready. Press Done to put them on the map, then Enter in the placement tool to save."
		_status.add_theme_color_override("font_color", DebugFormTheme.SUCCESS)
	else:
		_status.text = "Still needed:  " + ", ".join(problems)
		_status.add_theme_color_override("font_color", DebugFormTheme.WARN)
	# Opponents also need an in-battle portrait, which 210 overworld sprites lack.
	var sprite := _asset_value("sprite")
	if problems.is_empty() and _is_opponent() and sprite != "" \
			and not AssetPickerOverlay.has_battle_portrait(sprite):
		_status.text = "Heads up: \"%s\" has no battle portrait, so the match intro will show nobody." % sprite
		_status.add_theme_color_override("font_color", DebugFormTheme.WARN)


# ============================================================
# BUILDING THE DRAFT
# ============================================================

## Everything the form knows, as flat field -> value. Empty values are dropped so a
## blank box never writes an empty string into the data.
func _collect_values() -> Dictionary:
	var v: Dictionary = {}
	v["sprite"] = _asset_value("sprite")
	v["message_colour"] = _option_value(_w["message_colour"], DEFAULT_MESSAGE_COLOUR)
	# Only written when ticked; unticking clears it (it is in both CLEARABLE lists).
	if _w["fishing"].button_pressed:
		v["fishing"] = true

	var says: Dictionary = {}
	for key in ["meet", "repeat", "first_win", "rematch_win", "loss"]:
		if _w.has(key):
			var text: String = _w[key].text.strip_edges()
			if text != "":
				says[key] = text
	if not says.is_empty():
		v["says"] = says

	if _is_opponent():
		v["deck"] = _w["deck"].text.strip_edges()
		v["music"] = _option_value(_w["music"], DEFAULT_MUSIC)
		v["prize_cards"] = int(_w["prize_cards"].value)
		# cash_reward is a String everywhere in the data and int()d on read.
		var cash: String = _w["cash_reward"].text.strip_edges()
		v["cash_reward"] = cash if cash != "" else "0"
		v["coin_reward"] = _asset_value("coin_reward")
		v["card_reward"] = _w["card_reward"].text.strip_edges()
		v["pack_reward"] = _w["pack_reward"].text.strip_edges()
		v["costume_reward"] = _asset_value("costume_reward")
		v["sleeve"] = _asset_value("sleeve")
		if _w["match_format"].button_pressed:
			v["match_format"] = "best_of_3"
		if _w["stars"].selected > 0:
			v["stars"] = _w["stars"].selected
		if _w["sleeve_reward"].button_pressed:
			v["sleeve_reward"] = _asset_value("sleeve")
		# Only written when something is set; emptying both clears them (CLEARABLE_FIELDS_OPP).
		var restrictions: Dictionary = _w["rules"].restrictions()
		if not restrictions.is_empty():
			v["restrictions"] = restrictions
		var effects: Array = _w["rules"].match_effects()
		if not effects.is_empty():
			v["match_effects"] = effects
	else:
		v["friendly_name"] = _typed_name()
		if _gift_type == "trade":
			v["trade"] = {"give": NpcRulesEditor.parse_cards(_w["trade_give"].text),
					"receive": NpcRulesEditor.parse_cards(_w["trade_receive"].text)}
		elif _gift_type != "none":
			v["gift_type"] = _gift_type
			if _gift_type in ["coin", "costume", "sleeve"]:
				v["gift_value"] = _asset_value("gift_asset")
			else:
				v["gift_value"] = _w["gift_value"].text.strip_edges()

	# IF -> THEN: the map-load gate and the talk-time rules (both map-file fields).
	if _w.has("if_then"):
		var req = _w["if_then"].requires()
		if req != null:
			v["requires"] = req
		if not _is_opponent():
			var rules: Array = _w["if_then"].reactions()
			if not rules.is_empty():
				v["reactions"] = rules

	for key in v.keys():
		if v[key] is String and str(v[key]) == "":
			v.erase(key)
	return v


## Split the form's values across the two files, and inside the map file across the
## character's defaults and the rule that matched.
func _build_draft() -> Dictionary:
	var name := _existing_name if _mode == Mode.EDIT else _derive_unique_name(_typed_name())
	# "THIS NPC" in the map-load gate is written as the real key, which a new character only has now.
	_w["if_then"].set_self_name(name)
	var values := _collect_values()
	var constant_fields: Array = CONSTANT_FIELDS_OPP if _is_opponent() else CONSTANT_FIELDS_NPC

	var to_constants: Dictionary = {}
	var to_character: Dictionary = {}
	var to_rule: Dictionary = {}

	for field in values:
		var target := "character"
		if field in constant_fields:
			# A field the map file already overrides stays overridden there -- moving
			# it back to constants would silently change the character everywhere
			# else they appear.
			if _mode == Mode.EDIT and _overridden_in_rule(field):
				target = "rule"
			elif _mode == Mode.EDIT and _character_raw.has(field):
				target = "character"
			else:
				target = "constants"
		elif _mode == Mode.EDIT and _overridden_in_rule(field):
			target = "rule"
		elif _mode == Mode.EDIT and _kind_switched() and _rule_index >= 0 \
				and not _character_raw.has(field):
			# Edited as the other kind (Brienne the opponent, living under "npcs"): a
			# new map-file field -- a sleeve, say -- belongs to the rule that makes them
			# that kind, not to the defaults every NPC appearance inherits too.
			target = "rule"
		match target:
			"constants": to_constants[field] = values[field]
			"rule":      to_rule[field] = values[field]
			_:           to_character[field] = values[field]

	# `loop` defaults to true, so it is only written when it is false -- writing
	# `"loop": true` on every character would be noise in every file.
	if not _w["loop"].button_pressed:
		to_character["loop"] = false
	elif _mode == Mode.EDIT and _character_raw.has("loop"):
		to_character["loop"] = true

	# A new character needs a `move` in the file -- every one of the 249 existing
	# characters has one. The placement tool's R key rewrites it through the normal
	# path afterwards, which targets the same place.
	if _mode == Mode.NEW:
		# A fisher needs a pinned direction to hold the rod in, so never idle_random.
		to_character["move"] = "idle_random" if _is_opponent() and not values.has("fishing") \
				else "idle_down"

	# Anything optional that used to have a value and no longer does is removed
	# outright, wherever it lives -- clearing a reward has to actually clear it.
	var to_remove: Array = []
	if _mode == Mode.EDIT:
		var before := _resolved_body()
		var clearable: Array = CLEARABLE_FIELDS_OPP if _is_opponent() else CLEARABLE_FIELDS_NPC
		for field in clearable:
			if before.has(field) and not values.has(field):
				to_remove.append(field)

	return {
		# Map-file section (where the character lives) vs the kind it is edited as,
		# which is also the constants block and what the actor respawns as.
		"section": _file_section,
		"constants_section": _section,
		"name": name,
		"is_new": _mode == Mode.NEW,
		"rule_index": _rule_index if _mode == Mode.EDIT else -1,
		"constants": to_constants,
		"character": to_character,
		"rule": to_rule,
		"remove": to_remove,
		# Schedule keys never live in constants, and one slot per when-rule means the
		# placement tool rewrites the rule list rather than two string fields.
		"schedule": {
			"slots": _slots.duplicate(true),
			"group": _owner_rules.duplicate(),
		},
		"entry": _build_entry(name, values, to_remove),
		"rename_to": _rename_target(),
	}


## Did the matched rule state this field itself, rather than inherit it? Mirrors
## CharacterSchedule._rule_sets -- a field the rule owns is rewritten in the rule,
## keeping a Tuesday-evening override scoped to Tuesday evenings.
func _overridden_in_rule(field: String) -> bool:
	if _rule_index < 0:
		return false
	var rules = _character_raw.get("when")
	if not (rules is Array) or _rule_index >= rules.size():
		return false
	var rule = rules[_rule_index]
	return rule is Dictionary and rule.get(field) != null


## The spawn-shaped entry MapManager consumes, so the draft can be shown in the
## world before anything is written. Position is filled in by the placement tool.
##
## An edit starts from the character exactly as it resolves on disk right now,
## expanded by CharacterSchedule -- the same call the map itself spawned them
## through -- and only then layers the form's values on top. Building the entry out
## of the form alone silently dropped everything the form does not ask about: a
## patrol line's axis, distance and speed, a wanderer's radius, npc_type. The actor
## came back standing still, and the placement tool, reading the pattern off the
## respawned node, then believed that was the pattern the character had.
func _build_entry(name: String, values: Dictionary, removals: Array = []) -> Dictionary:
	var entry: Dictionary = {"name": name}
	if _mode == Mode.EDIT:
		entry = CharacterSchedule.to_entry(name, _resolved_body())
		entry["name"] = name
		# The placement tool owns where the actor stands -- it hands the position in
		# separately, and for an edit that is wherever they already are.
		entry.erase("position")
		# A field the save is about to clear has to be gone here too, or the actor in
		# front of you keeps a reward the file no longer grants.
		for field in removals:
			entry.erase(field)
		# `says` is rewritten wholesale whenever the form has any text at all, so the
		# old lines go with it. With every box emptied the file keeps what it had, and
		# so does the actor.
		if values.get("says") is Dictionary:
			for key in ["meet_text", "repeat_text", "first_win_text", "rematch_win_text", "loss_text"]:
				entry.erase(key)
	for key in values:
		if key == "says":
			continue
		entry[key] = values[key]
	var says = values.get("says", {})
	if says is Dictionary:
		if says.has("meet"):        entry["meet_text"] = says["meet"]
		if says.has("repeat"):      entry["repeat_text"] = says["repeat"]
		if says.has("first_win"):   entry["first_win_text"] = says["first_win"]
		if says.has("rematch_win"): entry["rematch_win_text"] = says["rematch_win"]
		if says.has("loss"):        entry["loss_text"] = says["loss"]
	if not _is_opponent() and not entry.has("npc_type"):
		entry["npc_type"] = "text_only"
	# Only a brand new character needs a pattern invented for it. An edited one keeps
	# whatever it was walking with -- the placement tool's R key is the only thing
	# that changes a movement pattern.
	if not entry.has("pattern"):
		entry["pattern"] = "idle_random" if _is_opponent() and not values.has("fishing") \
				else "idle_down"
	return entry


# ============================================================
# EXIT
# ============================================================

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
	# ONLY Escape is consumed. _input() runs before GUI input, so marking an event
	# handled here stops it ever reaching the focused LineEdit -- consuming the whole
	# event stream would leave every text box in this form unable to be typed into.
	#
	# Nothing else needs consuming: PlacementTool._input() stands down entirely while
	# the form is open, MapManager's debug keys stand down while the tool is open, and
	# BaseMapScene already stands down for the tool. Enter is deliberately not bound --
	# a multiline dialogue box needs it for newlines, so Confirm is a button.
	if event.keycode == KEY_ESCAPE:
		_cancel()
		get_viewport().set_input_as_handled()


func _confirm() -> void:
	if not _problems().is_empty():
		return
	var draft := _build_draft()
	_stop_audition()
	confirmed.emit(draft)
	queue_free()


func _cancel() -> void:
	_stop_audition()
	cancelled.emit()
	queue_free()


## Both pickers are parented to the map scene rather than to this form -- they have
## to outrank it, and a CanvasLayer cannot nest inside another one. So neither goes
## away on its own if the form is torn down underneath it (the placement tool frees
## the form in its own _exit_tree), and each is an opaque full-screen backdrop: one
## left behind is a black screen that nothing on the map can be seen or clicked
## through.
func _exit_tree() -> void:
	for overlay in [_picker, _schedule_picker]:
		if overlay != null and is_instance_valid(overlay):
			overlay.queue_free()
	_picker = null
	_schedule_picker = null

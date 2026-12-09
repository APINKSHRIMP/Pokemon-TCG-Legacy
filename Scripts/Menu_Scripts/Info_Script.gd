extends Control

const DifficultyStars := preload("res://Scripts/Global_Scripts/Difficulty_Stars.gd")

# ─── Constants ───────────────────────────────────────────────────────────────

const SPRITE_FOLDER      := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const MAX_NAME_LENGTH    := 21
const OWNED_CARDS_SUFFIX := "_player_owned_cards.json"

# ISSUE #136: the cosmetic-collection folder constants that used to sit here now live in
# GameState (COIN_ASSET_FOLDER / COSTUME_ASSET_FOLDER / SLEEVE_SMALL_FOLDER / COIN_BACK_IMAGE /
# DEFAULT_SLEEVE_PREFIX), so the X / Y counters below and the CHT.All_* cheats read one list.

# ── Layout: THE BLUE CARD (2026-12-09, user) ─────────────────────────────────
# The glass-panel dashboard is gone. The screen is one drawn trainer card again
# (TrainerCardArt - the old Trainer_card_blue.png's shapes), laid out as the
# "Legacy UI Lab" mockup's trainer card: the trainer standing on the arrow bar
# beside the old half-triangle emblem, sleeve and coin under them, name / birthday
# / cash / League rank on the pale plate, and every stat as a row down the right.
# All positions are in CARD coordinates (1540x800, card top left = 0,0) and read
# straight off the mockup; the card is centred on screen.
const SET_DICT_PATH := "res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json"

## basep (Wizard Promos) and np (EX Promos) are gift-only, so they can never be
## completed by playing and must not sit at the top of the nearest-sets list.
const PROMO_SET_IDS := ["basep", "np"]
const NEAREST_SETS  := 3

## The trainer's fit box. The mockup's 14x22 stand-in stood at x 340..522 with its
## feet on the arrow bar (y 392); real costumes are mostly square, so the box is
## wider and the art is fitted inside it, centred on the same x, feet on the bar.
const SPRITE_BOX    := Vector2(300.0, 340.0)
const SPRITE_FOOT   := Vector2(431.0, 390.0)   # bottom centre of the fit box
const SPRITE_SIZE   := SPRITE_BOX
## Equipped sleeve and coin, each with its caption underneath (mockup positions).
const SLEEVE_POS    := Vector2(318.0, 458.0)
const SLEEVE_SIZE   := Vector2(74.0, 104.0)
const COIN_POS      := Vector2(438.0, 470.0)   # bottom level with the sleeve, so the captions line up
const COIN_SIZE     := Vector2(92.0, 92.0)
const THUMB_CAPTION_GAP := 8.0
## The name plate's text block: the plate rect, inset 34px either side, two lines
## centred in it - the name (with League rank stars at the right), then the
## birthday and cash (with League Points at the right).
const PLATE_RECT    := Rect2(158.0, 642.0, 431.0, 124.0)
const PLATE_PAD_X   := 34.0
const PLATE_GAP     := 4.0
const NAME_FONT     := 40          # shrinks to fit a long name, never below NAME_FONT_MIN
const NAME_FONT_MIN := 22
const NAME_ROW_H    := 44.0
const PLATE_SUB_FONT := 18
const PLATE_SUB_H   := 22.0
const RANK_STAR_PX  := 19.0
const RANK_STAR_GAP := 3.0
## The stat column on the right of the card.
const STATS_RECT    := Rect2(712.0, 44.0, 784.0, 712.0)
const ROW_H         := 38.0
const ROW_GAP       := 8.0
const ROW_PAIR_GAP  := 12.0
const ROW_RADIUS    := 7
const ROW_PAD_X     := 16.0
const ROW_FONT      := 18
const SECTION_MARGIN_TOP := 8
const SECTION_MARGIN_BOTTOM := 2
const MAX_NAME_LENGTH_HINT := MAX_NAME_LENGTH
const BAG_SCENE      := "res://Scenes/Main_Menu_Scenes/Bag_Scene.tscn"
const MEDALS_BTN_W   := 240.0
const GUIDE_BTN_W    := 300.0
const BAG_BTN_W      := 220.0

## The card's top left on screen, set in _ready (the card is centred).
var _card_origin := Vector2.ZERO
var _card_art: TrainerCardArt = null
## The League stars and LP line on the plate (rebuilt with the stats).
var _plate_extras: Array = []

var PLAYER_DATA_PATH: String:
	get: return GameState.PLAYER_CURRENT_DATA_PATH
# The current save slot's folder, without the trailing slash — the scan adds its own.
var OWNED_CARDS_FOLDER: String:
	get: return GameState.OWNED_CARDS_FOLDER.trim_suffix("/")

# ─── State ───────────────────────────────────────────────────────────────────

var saved_player_name : String = ""

var _cheat_label       : RichTextLabel = null   # ISSUE #134: RichTextLabel, for the [rainbow] BBCode
var _cheat_label_token : int   = 0

var _sparkle : CPUParticles2D = null

# ─── Node references ─────────────────────────────────────────────────────────

@onready var name_box      : LineEdit    = $"player_name"
@onready var dob_cash_lbl  : Label       = $"dobandcash"
@onready var audio_player = AudioStreamPlayer.new()
@onready var save_btn      : Button      = $"info_save_button"
@onready var cancel_btn    : Button      = $"info_cancel_button"
@onready var medals_btn    : Button      = $"medals_button"
@onready var guide_btn     : Button      = $"field_guide_button"
@onready var player_sprite : TextureRect = $"PlayerSprite"
@onready var stats_control : Control     = $"statistics"

# ─── Lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	# ISSUE #130: every sub-menu plays the same track. This screen had none, so it ran on
	# whatever the main menu was still playing behind it -- and once that overlap was fixed
	# (Main_Menu_Script.pause_music) it would have been left silent instead.
	add_child(audio_player)
	var audio_stream = load(SoundManagerScript.menu_bgm())
	audio_player.stream = audio_stream
	audio_player.bus = SoundManagerScript.MUSIC_BUS
	if audio_stream != null:
		audio_stream.loop = true
		if not SoundManagerScript.play_menu_family_bgm():   # ISSUE #446
			audio_player.play()


	# ISSUE #201 (retest 2): DATA FIRST, THEN LAYOUT. The stack below the costume is
	# measured from the bottom of the ART, and the art's real height is not known
	# until its texture has been loaded and fitted — so _build_chrome (which calls
	# _build_left_panel) has to run after the sprite exists, not before it.
	var screen := UIKit.screen_size()
	_card_origin = ((screen - TrainerCardArt.CARD_SIZE) * 0.5).round()
	_load_player_data()
	_build_chrome()

	name_box.max_length = MAX_NAME_LENGTH
	name_box.text_changed.connect(_on_name_changed)
	_fit_name_font()
	# Renamed through the on-screen keyboard: click the name, or put the menu cursor on
	# it and press Space / Enter / pad A. Done closes it; Save still saves.
	OnScreenKeyboard.attach(name_box, {"title": "Trainer name", "submit": false})

	save_btn.disabled = true
	save_btn.pressed.connect(_on_save_pressed)
	cancel_btn.pressed.connect(_on_cancel_pressed)

	_populate_stats()


## The bars, the header/footer buttons, and the card with everything on its left half.
func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, "Trainer card")

	# Medals chart (Medals_Script.gd); wired to _on_medals_pressed below.
	medals_btn.text = "View medals"
	UIKit.adopt_button(medals_btn, bars["header"].right, "neutral", false)   # ISSUE #292
	medals_btn.custom_minimum_size.x = MEDALS_BTN_W
	medals_btn.pressed.connect(_on_medals_pressed)

	# The Bag (key items: rods, permits). Built here rather
	# than in the scene -- it is a plain button and the header slot lays it out.
	var bag_btn := Button.new()
	bag_btn.name = "bag_button"
	bag_btn.text = "View bag"
	UIKit.adopt_button(bag_btn, bars["header"].right, "neutral", false)   # ISSUE #292
	bag_btn.custom_minimum_size.x = BAG_BTN_W
	bag_btn.pressed.connect(_on_bag_pressed)
	# Shortcuts: B / pad RB = View Bag, G / pad Back = Field Guide, M / pad R3 = Medals.
	UIKit.set_shortcut(bag_btn, UIInput.MENU_PAD_VIEW, [KEY_B])
	UIKit.set_shortcut(guide_btn, UIInput.MENU_PAD_ALT, [KEY_G])
	UIKit.set_shortcut(medals_btn, UIInput.MENU_PAD_LOAD, [KEY_M])

	guide_btn.text = "View field guide"
	UIKit.adopt_button(guide_btn, bars["header"].right, "neutral", false)   # ISSUE #292
	guide_btn.custom_minimum_size.x = GUIDE_BTN_W
	guide_btn.pressed.connect(_on_field_guide_pressed)

	cancel_btn.text = "Close"
	save_btn.text = "Save"
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")   # ISSUE #292: Cancel is the negative colour
	UIKit.adopt_button(save_btn, bars["footer"].centre, "primary")

	# The card itself, just above the field and under everything printed on it.
	_card_art = TrainerCardArt.new()
	_card_art.position = _card_origin
	add_child(_card_art)
	move_child(_card_art, 1)

	# stats_control holds the stat column; it is cleared and rebuilt by _populate_stats.
	stats_control.position = Vector2.ZERO
	stats_control.size = UIKit.screen_size()
	# ISSUE #202: a full-screen Control later than player_name swallows its clicks
	# unless it ignores the mouse.
	stats_control.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_build_card_left()


## The left half of the card: the trainer on the arrow bar, sleeve and coin, and
## the name plate's name and birthday/cash lines.
func _build_card_left() -> void:
	# The scene left scale = (2,2) on the sprite from the old card art; it is fitted now.
	player_sprite.scale = Vector2.ONE
	if player_sprite.texture == null:
		player_sprite.size = SPRITE_SIZE
	player_sprite.position = _card_origin + SPRITE_FOOT - Vector2(player_sprite.size.x * 0.5, player_sprite.size.y)

	var data := _read_current_data()
	var sleeve := String(data.get("sleeve", ""))
	if sleeve != "":
		_add_equipped_thumb(GameState.SLEEVE_SMALL_FOLDER + "/" + sleeve + ".jpg",
			_card_origin + SLEEVE_POS, SLEEVE_SIZE, "Sleeve")
	var coin := String(data.get("coin", ""))
	if coin != "":
		if not coin.ends_with(".png"):
			coin += ".png"
		_add_equipped_thumb(GameState.COIN_ASSET_FOLDER + "/" + coin,
			_card_origin + COIN_POS, COIN_SIZE, "Coin")

	# The name, printed on the plate. Still the editable LineEdit (click it, or
	# Space / Enter / pad A on it, for the on-screen keyboard) - just with no box.
	var text_x := PLATE_RECT.position.x + PLATE_PAD_X
	var text_w := PLATE_RECT.size.x - PLATE_PAD_X * 2.0
	var block_h := NAME_ROW_H + PLATE_GAP + PLATE_SUB_H
	var top := PLATE_RECT.position.y + (PLATE_RECT.size.y - block_h) * 0.5
	name_box.theme = null
	name_box.position = _card_origin + Vector2(text_x, top)
	name_box.size = Vector2(text_w, NAME_ROW_H)
	name_box.custom_minimum_size = name_box.size
	name_box.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "focus", "read_only"]:
		var empty := StyleBoxEmpty.new()
		name_box.add_theme_stylebox_override(state, empty)
	name_box.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	name_box.add_theme_color_override("caret_color", TrainerCardArt.C_INK)
	name_box.add_theme_color_override("selection_color", Color(TrainerCardArt.C_INK, 0.25))
	name_box.add_theme_font_override("font", UITheme.font("name"))
	name_box.add_theme_font_size_override("font_size", NAME_FONT)

	dob_cash_lbl.theme = null
	UIKit.style_label(dob_cash_lbl, "body")
	dob_cash_lbl.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_UI_SEMIBOLD))
	dob_cash_lbl.add_theme_font_size_override("font_size", PLATE_SUB_FONT)
	dob_cash_lbl.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	dob_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dob_cash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dob_cash_lbl.position = _card_origin + Vector2(text_x, top + NAME_ROW_H + PLATE_GAP)
	dob_cash_lbl.size = Vector2(text_w, PLATE_SUB_H)


## Shrinks the name until it fits beside the rank stars (a 21-character name at 40px
## would run off the plate).
func _fit_name_font() -> void:
	var avail: float = name_box.size.x - 8.0
	if GameState.league_active():
		avail -= RANK_STAR_PX * 5.0 + RANK_STAR_GAP * 4.0 + 12.0
	var f: Font = UITheme.font("name")
	var fs := NAME_FONT
	var t: String = name_box.text if name_box.text != "" else " "
	while fs > NAME_FONT_MIN and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 1
	name_box.add_theme_font_size_override("font_size", fs)


## One equipped-cosmetic thumbnail with its caption underneath, on the card.
func _add_equipped_thumb(path: String, pos: Vector2, box: Vector2, caption: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.position = pos
	rect.size = box
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)

	var lbl := Label.new()
	_card_label(lbl, caption)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(pos.x - 20.0, pos.y + box.y + THUMB_CAPTION_GAP)
	lbl.size = Vector2(box.x + 40.0, 22.0)
	add_child(lbl)


## A small label printed on the card: the Sentence-case label role, in card ink.
func _card_label(lbl: Label, text: String) -> void:
	UIKit.set_label(lbl, "small_label", text)
	lbl.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Player_Current_Data.json as a Dictionary, or empty on failure.
func _read_current_data() -> Dictionary:
	var f := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}



# ─── Data loading ────────────────────────────────────────────────────────────

func _load_player_data() -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Info: cannot open " + PLAYER_DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary:
		push_error("Info: player_data.json is malformed")
		return

	# Name
	saved_player_name = data.get("name", "")
	name_box.text = saved_player_name

	# DOB and cash share one centred Label under the name box.
	# ISSUE #320: the "Trainer since" line is gone - the card shows the birthday only.
	var dob: String = data.get("date_of_birth", "")
	# 2026-12-09: one line on the plate, as the mockup prints it.
	dob_cash_lbl.text = "Born " + (dob if dob != "" else "--/--") \
		+ " · $" + _thousands(GameState.get_cash())

	# Battle sprite — fit inside SPRITE_SIZE so different-shaped sprites all appear the same size
	var sprite_name: String = data.get("sprite", "")
	if sprite_name != "":
		if not sprite_name.ends_with(".png"):
			sprite_name += ".png"
		# EXPORT 2026-11-24: case-insensitive resolve (the PCK is case-sensitive).
		var tex := GameState.costume_texture(sprite_name)
		# ISSUE #310: fit the CHARACTER, not its padded canvas (same as the intro, #380).
		tex = UIKit.visible_sprite(tex)
		if tex:
			_apply_fit_size(player_sprite, tex, SPRITE_SIZE)
			# Feet on the arrow bar, centred on the mockup trainer's x.
			player_sprite.position = _card_origin + SPRITE_FOOT \
				- Vector2(player_sprite.size.x * 0.5, player_sprite.size.y)



# ─── Trainer-card colour cycling ───────────────────────────











# ─── Uniform image sizing ────────────────────────────────────────────────────

# Scales the texture to fit entirely inside target (letterbox / minf).
# Sets size explicitly — does not rely on the layout engine.
func _apply_fit_size(rect: TextureRect, tex: Texture2D, target: Vector2) -> void:
	var tex_size := tex.get_size()
	var s        := minf(target.x / tex_size.x, target.y / tex_size.y)
	rect.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture      = tex
	# ISSUE #201: CLEAR THE MINIMUM SIZE FIRST. _build_left_panel sets
	# custom_minimum_size to the full 230x300 box, and Godot clamps `size` up to
	# the combined minimum — so the fitted size below was silently thrown away and
	# a portrait sprite was stretched to fill a wider box. The fit maths was always
	# right; the minimum was overruling it.
	rect.custom_minimum_size = Vector2.ZERO
	rect.size         = Vector2(tex_size.x * s, tex_size.y * s)


# ─── Name box ────────────────────────────────────────────────────────────────

func _on_name_changed(_new_text: String) -> void:
	_fit_name_font()
	_refresh_save_button_state()


# ─── Save button state ───────────────────────────────────────────────────────

func _refresh_save_button_state() -> void:
	var name_changed := name_box.text.strip_edges() != saved_player_name
	if name_changed:
		save_btn.disabled = false
		UIKit.style_button(save_btn, "good")
	else:
		save_btn.disabled = true
		UIKit.style_button(save_btn, "primary")


# ─── Save / Cancel ───────────────────────────────────────────────────────────

func _on_save_pressed() -> void:
	var file := FileAccess.open(PLAYER_DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Info: cannot read " + PLAYER_DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary:
		push_error("Info: player_data.json is malformed")
		return

	var new_name := name_box.text.strip_edges()
	# ISSUE #321: a blank (or all-spaces) name used to fall through here - Save went grey as if
	# it had worked, but nothing was written. Refuse it out loud and leave Save live.
	if new_name == "":
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		_flash_cheat_message(INVALID_NAME_TEXT, false)
		return
	data["name"]      = new_name
	saved_player_name = new_name

	if not GameState.write_text_atomic(PLAYER_DATA_PATH, JSON.stringify(data, "\t")):   # AUDIT 2026-11-24: safe save
		push_error("Info: cannot write " + PLAYER_DATA_PATH)
		return

	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	save_btn.disabled = true
	UIKit.style_button(save_btn, "primary")

	var cheat_msg := CheatManager.check_and_apply(new_name)
	if cheat_msg != "":
		_flash_cheat_message(cheat_msg)
		# ISSUE #135 FIX: the cheats that just ran can move almost every counter on this card —
		# cards owned, sets unlocked, sets completed, coins, costumes, sleeves — but the stat rows
		# were built once in _ready() and never touched again, so the player had to leave and
		# re-enter the trainer card to see any of it. Rebuild them in place instead.
		# Deliberately gated on cheat_msg: a plain name change moves nothing, so a normal Save
		# does not pay for a full collection rescan.
		_populate_stats()


func _on_field_guide_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var path := "res://Scenes/Main_Menu_Scenes/Field_Guide_Scene.tscn"
	# ISSUE #53 shape: opened over the map it becomes another overlay on the
	# sub-menu stack; opened from the main menu it is a scene change.
	if GameState.open_sub_menu(path):
		return
	SceneCache.change_scene(path)


func _on_medals_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var path := "res://Scenes/Main_Menu_Scenes/Medals_Scene.tscn"
	if GameState.open_sub_menu(path):
		return
	SceneCache.change_scene(path)


func _on_bag_pressed() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	# Same shape as the Field Guide: an overlay over the map, else a scene change.
	if GameState.open_sub_menu(BAG_SCENE):
		return
	SceneCache.change_scene(BAG_SCENE)


func _on_cancel_pressed() -> void:
	if GameState.close_sub_menu(): return   # ISSUE #53: map is still loaded behind us — just pop this overlay
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


# ─── Escape key ──────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if UIInput.is_cancel(event):   # Escape, Backspace or pad B
		get_viewport().set_input_as_handled()   # the map underneath must not see the same B / Esc
		if GameState.close_sub_menu(): return   # ISSUE #53: map is still loaded behind us — just pop this overlay
		SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


# ─── Statistics ──────────────────────────────────────────────────────────────

func _populate_stats() -> void:
	# ISSUE #135: callable more than once — the Save button rebuilds these rows after a cheat has
	# changed the underlying numbers.
	for old_row in stats_control.get_children():
		stats_control.remove_child(old_row)
		old_row.free()

	var prog := GameState.progress
	var packs_opened : int = int(prog.get("packs_opened_total", 0))
	var matches_won  : int = int(prog.get("matches_won", 0))

	var cards := _scan_card_collection()
	var sets_total : int = int(cards["sets_total"])

	# "Unlocked" means the set's pack is buyable — progress["packs_unlocked"] holds set ids.
	var sets_unlocked := 0
	for set_id in GameState.get_unlocked_set_ids():
		if cards["set_ids"].has(String(set_id)):
			sets_unlocked += 1

	# ISSUE #141 FIX: include_defaults = true, so the three "1_Default*" card backs the player
	# owns from first launch count on BOTH sides of the fraction.
	var sleeve_universe  := GameState.get_sleeve_universe(true)
	var coin_universe    := GameState.get_coin_universe()
	var costume_universe := GameState.get_costume_universe()

	# FRACTIONS GET A METER, whole numbers get a box. A bar with no ceiling is a
	# progress track that does not exist, which is the same reason the "next
	# unlock" panels were cut from the collection screens.
	var meters := [
		["Unique cards",  int(cards["unique"]),  int(cards["collectible"])],
		["Sets unlocked", sets_unlocked,         sets_total],
		["Sets completed", int(cards["sets_completed"]), sets_total],
		["Pokémon met", GameState.get_met_species_total(), _species_total()],
		["Coins",    _count_owned(coin_universe, GameState.get_coins()),       coin_universe.size()],
		["Costumes", _count_owned(costume_universe, GameState.get_costumes()), costume_universe.size()],
		["Sleeves",  _count_owned(sleeve_universe, GameState.get_sleeves()),   sleeve_universe.size()],
	]
	var record := [
		["Matches won",  _thousands(matches_won)],
		["Packs opened", _thousands(packs_opened)],
		["Cards owned",  _thousands(int(cards["total"]))],
		["Decks built",  str(_count_decks())],
		["Fish caught",  _thousands(GameState.get_fish_caught())],
	]
	_build_stat_column(meters, record, _nearest_sets(cards["per_set"]))
	_build_league_plate()


## The right half of the card: three sections of rows, centred top to bottom.
## FRACTIONS GET A FILL, whole numbers do not - a row with no ceiling has nothing
## to fill towards. Record rows go two to a line; an odd one out takes a full line.
func _build_stat_column(meters: Array, record: Array, nearest: Array) -> void:
	var col := VBoxContainer.new()
	col.position = _card_origin + STATS_RECT.position
	col.size = STATS_RECT.size
	col.custom_minimum_size = STATS_RECT.size
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", int(ROW_GAP))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_control.add_child(col)

	var full_w := STATS_RECT.size.x
	col.add_child(_section_label("Collection"))
	for m in meters:
		col.add_child(_stat_row(String(m[0]), _fraction(int(m[1]), int(m[2])),
			float(m[1]) / maxf(float(m[2]), 1.0), full_w))

	col.add_child(_section_label("Record"))
	var half_w := (full_w - ROW_PAIR_GAP) * 0.5
	var i := 0
	while i < record.size():
		if i + 1 < record.size():
			var pair := HBoxContainer.new()
			pair.add_theme_constant_override("separation", int(ROW_PAIR_GAP))
			pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pair.add_child(_stat_row(String(record[i][0]), String(record[i][1]), -1.0, half_w))
			pair.add_child(_stat_row(String(record[i + 1][0]), String(record[i + 1][1]), -1.0, half_w))
			col.add_child(pair)
			i += 2
		else:
			col.add_child(_stat_row(String(record[i][0]), String(record[i][1]), -1.0, full_w))
			i += 1

	col.add_child(_section_label("Nearest sets to completion"))
	if nearest.is_empty():
		col.add_child(_stat_row("Every unlocked set is complete", "", -1.0, full_w))
	for n in nearest:
		col.add_child(_stat_row(String(n["name"]), _fraction(int(n["owned"]), int(n["total"])),
			float(n["owned"]) / maxf(float(n["total"]), 1.0), full_w))


## A section heading on the card, with a little air above it.
func _section_label(text: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", SECTION_MARGIN_TOP)
	m.add_theme_constant_override("margin_bottom", SECTION_MARGIN_BOTTOM)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lbl := Label.new()
	_card_label(lbl, text)
	m.add_child(lbl)
	return m


## One stat row: the pale bar with its name on the left and value on the right.
## `frac` >= 0 fills it from the left that far; < 0 is a whole number, no fill.
func _stat_row(label_text: String, value_text: String, frac: float, w: float) -> Control:
	var row := Panel.new()
	row.custom_minimum_size = Vector2(w, ROW_H)
	row.size = row.custom_minimum_size
	row.clip_contents = true
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = TrainerCardArt.C_ROW
	sb.set_corner_radius_all(ROW_RADIUS)
	sb.anti_aliasing = true
	row.add_theme_stylebox_override("panel", sb)

	if frac > 0.0:
		var fill := Panel.new()
		fill.position = Vector2.ZERO
		fill.size = Vector2(w * clampf(frac, 0.0, 1.0), ROW_H)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = TrainerCardArt.C_FILL
		fsb.corner_radius_top_left = ROW_RADIUS
		fsb.corner_radius_bottom_left = ROW_RADIUS
		if frac >= 1.0:
			fsb.corner_radius_top_right = ROW_RADIUS
			fsb.corner_radius_bottom_right = ROW_RADIUS
		fsb.anti_aliasing = true
		fill.add_theme_stylebox_override("panel", fsb)
		row.add_child(fill)

	var name_lbl := Label.new()
	name_lbl.text = label_text
	name_lbl.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_UI_BOLD))
	name_lbl.add_theme_font_size_override("font_size", ROW_FONT)
	name_lbl.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.position = Vector2(ROW_PAD_X, 0.0)
	name_lbl.size = Vector2(w - ROW_PAD_X * 2.0, ROW_H)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_lbl)

	var val := Label.new()
	val.text = value_text
	val.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_MONO))
	val.add_theme_font_size_override("font_size", ROW_FONT)
	val.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.position = Vector2(ROW_PAD_X, 0.0)
	val.size = Vector2(w - ROW_PAD_X * 2.0, ROW_H)
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(val)
	return row


## LEAGUE RANK (once registered), on the plate: the rank as stars at the end of the
## name line, the League Points at the end of the birthday line.
func _build_league_plate() -> void:
	for n in _plate_extras:
		if is_instance_valid(n):
			n.queue_free()
	_plate_extras.clear()
	if not GameState.league_active():
		return
	var lxp: int = GameState.league_xp()
	var lrank: int = League.rank_for_xp(lxp)
	var next_xp: int = League.next_visible_rank_xp(lxp)   # 2026-11-21: ranks 6-7 are secret - no "/ target" from rank 5 up
	var lp := "%s LP" % _thousands(lxp)
	if next_xp > 0:
		lp = "%s / %s LP" % [_thousands(lxp), _thousands(next_xp)]

	var stars := InkStars.new()
	stars.rank = lrank
	stars.star_px = RANK_STAR_PX
	stars.gap = RANK_STAR_GAP
	stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shown: int = maxi(5, lrank)
	stars.size = Vector2(RANK_STAR_PX * shown + RANK_STAR_GAP * (shown - 1), RANK_STAR_PX)
	stars.position = Vector2(name_box.position.x + name_box.size.x - stars.size.x,
		name_box.position.y + (name_box.size.y - stars.size.y) * 0.5)
	add_child(stars)
	_plate_extras.append(stars)

	var lp_lbl := Label.new()
	lp_lbl.text = lp
	lp_lbl.add_theme_font_override("font", UITheme.font_at(UITheme.FONT_MONO))
	lp_lbl.add_theme_font_size_override("font_size", PLATE_SUB_FONT)
	lp_lbl.add_theme_color_override("font_color", TrainerCardArt.C_INK)
	lp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lp_lbl.position = dob_cash_lbl.position
	lp_lbl.size = dob_cash_lbl.size
	lp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lp_lbl)
	_plate_extras.append(lp_lbl)
	_fit_name_font()


## 12345 -> "12,345"
func _thousands(n: int) -> String:
	var t := str(n)
	var out := ""
	for k in range(t.length()):
		if k > 0 and (t.length() - k) % 3 == 0:
			out += ","
		out += t[k]
	return out


## The League rank printed on the card: filled stars in card ink up to the rank,
## outlines after it (up to the usual five), as the mockup draws them.
class InkStars extends Control:
	const DifficultyStars := preload("res://Scripts/Global_Scripts/Difficulty_Stars.gd")
	var rank := 1
	var star_px := 19.0
	var gap := 3.0

	func _draw() -> void:
		var shown: int = maxi(DifficultyStars.NORMAL_STARS, rank)
		for n in range(shown):
			var centre := Vector2(float(n) * (star_px + gap) + star_px * 0.5, size.y * 0.5)
			var pts: PackedVector2Array = DifficultyStars.star_points(centre, star_px * 0.5)
			if n < rank:
				draw_colored_polygon(pts, TrainerCardArt.C_INK)
			var outline := pts.duplicate()
			outline.append(pts[0])
			draw_polyline(outline, TrainerCardArt.C_INK, 1.6, true)


## The three sets closest to being finished.
##
## The ONE progress track this screen keeps — the user asked for it by name, and
## unlike a "next unlock" hint it is measuring something real: cards the player
## already owns against a set they can already buy.
##
## Only UNLOCKED sets are eligible (an unbuyable set is not something you are
## working on), already-complete sets are skipped, and PROMOS are excluded
## outright — basep and np are gift-only, so they can never be completed by
## playing and would sit at the top of the list forever.
func _nearest_sets(per_set: Dictionary) -> Array:
	var unlocked: Array = GameState.get_unlocked_set_ids()
	var names := _set_name_map()
	var candidates: Array = []
	for set_id in per_set:
		var sid := String(set_id)
		if sid in PROMO_SET_IDS:
			continue
		if not (sid in unlocked):
			continue
		var d: Dictionary = per_set[sid]
		var total: int = int(d["total"])
		var owned: int = int(d["owned"])
		if total <= 0 or owned >= total:
			continue
		candidates.append({ "id": sid, "name": String(names.get(sid, sid)), "owned": owned,
			"total": total, "frac": float(owned) / float(total) })
	candidates.sort_custom(func(a, b): return a["frac"] > b["frac"])
	return candidates.slice(0, NEAREST_SETS)


## set_id -> display name, from the dictionary the deck builder and shops share.
func _set_name_map() -> Dictionary:
	var out := {}
	var f := FileAccess.open(SET_DICT_PATH, FileAccess.READ)
	if f == null:
		return out
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary and parsed.has("set_list"):
		for entry in parsed["set_list"]:
			out[String(entry.get("set_id", ""))] = String(entry.get("set_name", ""))
	return out


## How many decks the player has saved. Derived from the folder rather than
## tracked in progress, so it cannot drift from what the load screen lists.
## The Field Guide's universe: every species with an overworld sheet, which is
## also every species with a Field Guide portrait — the two folders are keyed by
## the same basenames. Guarded so a screen that never opens the guide still draws
## its meter rather than dividing by nothing.
func _species_total() -> int:
	return maxi(1, OverworldPokemonData.all_species().size())


func _count_decks() -> int:
	var dir := DirAccess.open(GameState.PLAYER_DECKS_FOLDER)
	if dir == null:
		return 0
	var n := 0
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			n += 1
		fname = dir.get_next()
	dir.list_dir_end()
	return n


# "12 / 37" — used by every X / Y counter so they all format identically.
func _fraction(owned: int, total: int) -> String:
	return _thousands(owned) + " / " + _thousands(total)




# One pass over user://Player_Owned_Cards/ answers every card statistic on this screen:
#   total / unique  — copies owned, and distinct cards owned
#   collectible     — the denominator for Unique Cards Collected: every card the owned-cards
#                     files track between them. Basic Energy is left out of those files, so
#                     it can't inflate the target with cards the player is handed for free.
#   sets_total      — the denominator for both set counters (one file per set, 37 of them)
#   sets_completed  — a set counts as complete once at least one copy of EVERY card in it is
#                     owned. The owned-cards files leave basic Energy out (base1 lists 96 of its
#                     102 cards), so those unlimited cards can't block completion.
#   set_ids         — {"base1": true, ...}, used to sanity-check progress["packs_unlocked"]
# The folder also holds a Set_ID_Names_Dictionary and hand-made backups ("base1_player_owned_cards
# ALL.json"); the OWNED_CARDS_SUFFIX test is what keeps those out of the counts.
func _scan_card_collection() -> Dictionary:
	var result := {
		"total": 0,
		"unique": 0,
		"collectible": 0,
		"sets_total": 0,
		"sets_completed": 0,
		"set_ids": {},
		# set_id -> { "owned": n, "total": n }, for the nearest-to-completion panel.
		"per_set": {},
	}

	var dir := DirAccess.open(OWNED_CARDS_FOLDER)
	if dir == null:
		return result

	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if fname.ends_with(OWNED_CARDS_SUFFIX):
			var path := OWNED_CARDS_FOLDER + "/" + fname
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				var parsed = JSON.parse_string(f.get_as_text())
				f.close()
				if parsed is Dictionary and parsed.has("owned_cards"):
					result["sets_total"] += 1
					result["set_ids"][fname.trim_suffix(OWNED_CARDS_SUFFIX)] = true
					var cards_in_set := 0
					var owned_in_set := 0
					for entry in parsed["owned_cards"]:
						if entry is Dictionary:
							cards_in_set += 1
							var owned := int(entry.get("owned", 0))
							if owned > 0:
								owned_in_set    += 1
								result["total"] += owned
								result["unique"] += 1
					result["collectible"] += cards_in_set
					if cards_in_set > 0 and owned_in_set == cards_in_set:
						result["sets_completed"] += 1
					result["per_set"][fname.trim_suffix(OWNED_CARDS_SUFFIX)] = {
						"owned": owned_in_set, "total": cards_in_set,
					}
		fname = dir.get_next()
	dir.list_dir_end()

	return result


# ─── Cosmetic collection counting ────────────────────────────────────────────

# ISSUE #136: the three universes below moved to GameState (get_coin_universe /
# get_costume_universe / get_sleeve_universe) so the CHT.All_* cheats grant exactly the set of
# cosmetics these counters measure. Two copies of the folder-listing rules would have drifted.
# Each universe is keyed EXACTLY the way that collection is stored in progress, so ownership is
# a straight lookup: coins "Pikachu Gold.png", costumes "1ash.png", sleeves bare "Ditto".


func _count_owned(universe: Dictionary, owned: Array) -> int:
	var count := 0
	for entry in owned:
		if universe.has(String(entry)):
			count += 1
	return count


# ─── Cheat notification ──────────────────────────────────────────────────────

# ISSUE #134 TWEAKABLES — the cheat popup's look and timing.
# HOLD_TIME is dead air at full opacity before the rise/fade starts; it is the "1 second longer"
# the popup now lives for (total on-screen time = HOLD_TIME + RISE_TIME).
# RISE_PX / RISE_TIME set the drift SPEED between them, exactly as in Pack_Opening_Manager's
# NEW! and Bonus! labels — scale both by the same factor to change duration without changing speed.
const CHEAT_HOLD_TIME    : float = 1.0
const CHEAT_RISE_PX      : float = 120.0
const CHEAT_RISE_TIME    : float = 4.0
const CHEAT_FADE_TIME    : float = 4.0
const CHEAT_FONT_SIZE    : int   = 64
const CHEAT_OUTLINE_SIZE : int   = 10
# Rainbow settings copied from the pack "Bonus!" label so the two read as the same effect.
const CHEAT_RAINBOW_FREQ : float = 1.0   # colour cycles per second
const CHEAT_RAINBOW_SAT  : float = 0.9   # 0 = white, 1 = fully saturated hues
const CHEAT_RAINBOW_VAL  : float = 1.0   # brightness
# RichTextLabel clips to its own rect (unlike Label), so the box needs real headroom or the
# outline and any descender get sliced off. Y_OFFSET re-centres the top-aligned text on screen.
const CHEAT_BOX_HEIGHT   : float = 120.0
const CHEAT_BOX_Y_OFFSET : float = -42.0


## ISSUE #321: shown when Save is pressed with a blank name.
const INVALID_NAME_TEXT := "Invalid name"


## `rainbow` false draws the message in the theme's danger colour instead - the same float-up
## popup, used for the invalid-name warning (ISSUE #321).
func _flash_cheat_message(message: String, rainbow: bool = true) -> void:
	# ISSUE #54 FIX: drive the cheat popup as a self-contained "float up + fade out" like the in-match
	# floating labels, animated by a Tween OWNED BY the CanvasLayer (a root child). Previously the
	# cleanup awaited a timer bound to THIS script; escaping the Info sub-menu freed the script and
	# cancelled the await, leaving the label stuck on screen forever. Now it always fades.
	# ISSUE #134: same mechanism, restyled — bold, rainbow-cycled text that holds before it fades.
	_cheat_label_token += 1
	var my_token := _cheat_label_token

	# Remove any existing popup so rapid re-triggers don't stack.
	if _cheat_label != null and is_instance_valid(_cheat_label) and _cheat_label.get_parent() != null:
		_cheat_label.get_parent().queue_free()
	_cheat_label = null

	var layer := CanvasLayer.new()
	layer.name = "CheatCanvasLayer"
	layer.layer = 128
	get_tree().root.add_child(layer)

	# ISSUE #134: RichTextLabel rather than Label purely for BBCode's built-in [rainbow], which
	# offsets the hue per character and advances it every frame — the same colour wave the "Bonus!"
	# label uses in Pack_Opening_Manager._show_bonus_label().
	var theme_kenney : Theme = UIKit.button_theme("secondary")
	var label := RichTextLabel.new()
	label.name                = "CheatNotificationLabel"
	label.bbcode_enabled      = true
	label.scroll_active       = false
	label.autowrap_mode       = TextServer.AUTOWRAP_OFF   # one line, never rewrapped
	label.add_theme_font_size_override("normal_font_size", CHEAT_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", CHEAT_OUTLINE_SIZE)
	if theme_kenney != null:
		label.theme = theme_kenney
	# 2026-12-05 (user): every floating label is Baloo 2 ExtraBold (UIKit.float_font).
	label.add_theme_font_override("normal_font", UIKit.float_font())
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rainbow:
		label.text = "[center][rainbow freq=%s sat=%s val=%s]%s[/rainbow][/center]" % [
				CHEAT_RAINBOW_FREQ, CHEAT_RAINBOW_SAT, CHEAT_RAINBOW_VAL, message]
	else:
		label.text = "[center][color=#%s]%s[/color][/center]" % [UITheme.col("danger").to_html(false), message]

	var vp_size := get_viewport().get_visible_rect().size
	label.size     = Vector2(vp_size.x, CHEAT_BOX_HEIGHT)
	label.position = Vector2(0, vp_size.y * 0.5 + CHEAT_BOX_Y_OFFSET)
	layer.add_child(label)
	_cheat_label = label


	# Hold at full opacity (set_delay), then float up while fading. The tween is owned by `layer`
	# (a root child), so it completes even after this Info scene is freed.
	var tween := layer.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - CHEAT_RISE_PX, CHEAT_RISE_TIME).set_ease(Tween.EASE_OUT).set_delay(CHEAT_HOLD_TIME)
	tween.tween_property(label, "modulate:a", 0.0, CHEAT_FADE_TIME).set_ease(Tween.EASE_IN).set_delay(CHEAT_HOLD_TIME)
	tween.chain().tween_callback(func():
		if is_instance_valid(layer):
			layer.queue_free()
		if my_token == _cheat_label_token:
			_cheat_label = null
	)

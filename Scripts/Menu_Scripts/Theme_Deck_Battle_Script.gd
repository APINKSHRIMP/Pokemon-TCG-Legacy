extends Control

## THEME DECK BATTLE - the Theme Deck Man's screen (Town Hall upstairs, 2026-12-02).
##
## Under the header: the match MUSIC (a drop-down of every track in Audio/BGM, listed by its
## source game - see SoundManagerScript.bgm_display_name - so games group together; the picked
## track plays here as a preview) and the PRIZE count (< 1-6 >, with that many prize cards
## drawn beside it). Below, the screen splits in half: YOUR deck on the left, the OPPONENT'S
## deck on the right. Each half shows the picked theme deck as its spinning 3D box
## (ThemeDeckBox3D); < > step through every theme deck in NPC_and_Opponent_Data/Theme_Decks
## (set order, like the deck builder's list) and the deck name is a drop-down to jump straight
## to any deck. OK starts a normal match with no stakes; Cancel walks back to the map.
##
## The match runs in test_match_mode + GameState.theme_battle_active: nothing is saved, nothing
## is won, the clock stands still, the player flips their own coin and the CPU the Zzz Pokeball
## Red. The outro comes straight back here, picks intact (GameState.theme_battle_*).
##
## Controls: arrows / D-pad move between the controls, A / Space / Enter presses (and opens a
## drop-down), the mouse wheel over a half steps its deck, B / Esc / Cancel leaves.

const THEME_DECKS_FOLDER := "res://NPC_and_Opponent_Data/Theme_Decks/"
const SET_DICT_PATH := "res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json"
const DEFAULT_MAP := "res://Scenes/Map_Scenes/TownHall_Upstairs.tscn"
const DEFAULT_MUSIC := "normal_battle (PTCG Normal Duel)"
const PRIZE_BACK := "res://Image_Assets/Sleeves/1_Default_English.png"
const MAX_PRIZES := 6

## TWEAKABLE - design (1920x1080) sizes; they grow with UIKit.item_scale().
const BOX_SIZE := Vector2(300.0, 470.0)
const STEP_BTN_W := 64.0
const TOP_BAND_H := 170.0       # the music + prize rows under the header
const MUSIC_DD_W := 820.0
const DECK_DD_W := 520.0
const CAPTION_W := 120.0        # "MUSIC" / "PRIZES" share a width so the rows line up
const PRIZE_NUM_W := 56.0
const PRIZE_CARD := Vector2(34.0, 48.0)
const PRIZE_GAP := 8.0
const PRIZE_POP_TIME := 0.16    # a newly drawn prize card pops in
const DIVIDER_ALPHA := 0.18

var _decks: Array = []          # [{name, path, set_id, set_name}]
var _tracks: Array = []         # bare BGM track names, in display-title order
var _sides: Array = []          # [{index, box, dd, set, half}] - 0 = player, 1 = CPU
var _prizes: int = 6
var _music_i: int = 0
var _music_dd: OptionButton
var _prize_label: Label
var _prize_cards: Array[TextureRect] = []
var _band: VBoxContainer
var _divider: ColorRect
var _ok: Button
var _launching := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.base_theme()
	# Back from a theme match (or a fresh visit): out of match mode until OK is pressed again.
	GameState.end_theme_battle()

	_decks = _list_theme_decks()
	_tracks = _list_tracks()

	UIKit.add_field(self)
	var header := UIKit.add_header(self)
	var footer := UIKit.add_footer(self)
	var title := Label.new()
	UIKit.set_label(title, "title", "Theme Deck Battle", "chrome_fg")
	header.centre.add_child(title)
	var cancel := UIKit.make_footer_button("Cancel", "negative")
	cancel.pressed.connect(_on_cancel_pressed)
	footer.centre.add_child(cancel)
	_ok = UIKit.make_footer_button("OK", "primary")
	_ok.pressed.connect(_on_ok_pressed)
	_ok.disabled = _decks.is_empty()
	footer.centre.add_child(_ok)

	_divider = ColorRect.new()
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var div_col: Color = UITheme.col("field_fg")
	div_col.a = DIVIDER_ALPHA
	_divider.color = div_col
	add_child(_divider)

	_build_band()
	_sides.append(_build_half("Your deck", _deck_index(GameState.theme_battle_player, 0)))
	_sides.append(_build_half("Opponent's deck", _deck_index(GameState.theme_battle_cpu, 1)))

	_prizes = clampi(GameState.theme_battle_prizes, 1, MAX_PRIZES)
	var want: String = GameState.theme_battle_music if GameState.theme_battle_music != "" else DEFAULT_MUSIC
	_music_i = maxi(_tracks.find(want), 0)

	_layout()
	UIKit.on_screen_resized(_layout)
	for i in range(_sides.size()):
		_show_side(i)
	_show_prizes(false)
	_show_music(true)


# ── Data ─────────────────────────────────────────────────────────────────────────────────────

## Every theme deck, grouped by set in the game's set order (the deck builder's order too).
func _list_theme_decks() -> Array:
	var rank := {}
	var ids := {}
	var f := FileAccess.open(SET_DICT_PATH, FileAccess.READ)
	if f != null:
		var data = JSON.parse_string(f.get_as_text())
		f.close()
		if data is Dictionary and data.has("set_list"):
			var sl: Array = data["set_list"]
			for i in range(sl.size()):
				rank[str(sl[i]["set_name"])] = i
				ids[str(sl[i]["set_name"])] = str(sl[i]["set_id"])
	var dir := DirAccess.open(THEME_DECKS_FOLDER)
	if dir == null:
		push_error("ThemeDeckBattle: cannot open " + THEME_DECKS_FOLDER)
		return []
	var sets: Array = Array(dir.get_directories())
	sets.sort_custom(func(a, b):
		var ra: int = rank.get(a, 9999)
		var rb: int = rank.get(b, 9999)
		return ra < rb if ra != rb else String(a) < String(b))
	var out: Array = []
	for set_name in sets:
		var folder: String = THEME_DECKS_FOLDER + set_name + "/"
		var names: Array = []
		var sub := DirAccess.open(folder)
		if sub == null:
			continue
		for fname in sub.get_files():
			if fname.ends_with(".json"):
				names.append(fname.trim_suffix(".json"))
		names.sort_custom(func(a, b): return String(a).naturalnocasecmp_to(String(b)) < 0)
		for n in names:
			out.append({"name": n, "path": folder + n + ".json",
					"set_id": ids.get(set_name, ""), "set_name": set_name})
	return out


## Every BGM track, ordered by its display title ("Pokemon <Game> - <Song>") so the games
## group together in the drop-down.
func _list_tracks() -> Array:
	var out: Array = Array(SoundManagerScript.list_bgm())
	out.sort_custom(func(a, b):
		var ta := SoundManagerScript.bgm_display_name(a)
		var tb := SoundManagerScript.bgm_display_name(b)
		var c := ta.nocasecmp_to(tb)   # plain, so "Black & White - " sorts before "Black & White 2 - "
		return c < 0 if c != 0 else String(a) < String(b))
	return out


## The remembered pick's place in the list, else `fallback`.
func _deck_index(pick: Dictionary, fallback: int) -> int:
	for i in range(_decks.size()):
		if _decks[i]["path"] == str(pick.get("path", "")):
			return i
	return clampi(fallback, 0, maxi(_decks.size() - 1, 0))


# ── Build ────────────────────────────────────────────────────────────────────────────────────

## The music + prize rows under the header.
func _build_band() -> void:
	# A centred column whose rows start at the same left edge, so the captions line up.
	_band = VBoxContainer.new()
	_band.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_band)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 16)
	_band.add_child(column)

	# MUSIC [ Pokemon <Game> - <Song>    v ]
	var music_row := _band_row("Music")
	_music_dd = UIKit.make_dropdown(MUSIC_DD_W)
	var seen := {}
	for i in range(_tracks.size()):
		var t := SoundManagerScript.bgm_display_name(_tracks[i])
		# Two different files can translate to the same title: number the later ones.
		seen[t] = int(seen.get(t, 0)) + 1
		if int(seen[t]) > 1:
			t += " (%d)" % int(seen[t])
		_music_dd.add_item(t, i)
	_music_dd.item_selected.connect(func(item: int) -> void:
		_music_i = _music_dd.get_item_id(item)
		_show_music(true))
	music_row.add_child(_music_dd)

	# PRIZES  <  4  >  [][][][]
	var prize_row := _band_row("Prizes")
	prize_row.add_child(_step_button("<", func() -> void: _step_prizes(-1)))
	_prize_label = Label.new()
	_prize_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prize_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prize_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prize_row.add_child(_prize_label)
	prize_row.add_child(_step_button(">", func() -> void: _step_prizes(1)))
	var cards := HBoxContainer.new()
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cards.set_meta("prize_cards", true)
	prize_row.add_child(cards)
	var back: Texture2D = load(PRIZE_BACK)
	for i in range(MAX_PRIZES):
		var c := TextureRect.new()
		c.texture = back
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards.add_child(c)
		_prize_cards.append(c)
	# The wheel over the prize row steps the count too.
	prize_row.mouse_filter = Control.MOUSE_FILTER_PASS
	prize_row.gui_input.connect(func(event: InputEvent) -> void:
		var d := _wheel_step(event)
		if d != 0:
			_step_prizes(d))


## A band row that starts with a fixed-width caption.
func _band_row(caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_band.get_child(0).add_child(row)
	var cap := Label.new()
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.set_meta("band_caption", true)
	UIKit.set_label(cap, "small_label", caption, "field_mute")
	row.add_child(cap)
	return row


func _build_half(caption: String, index: int) -> Dictionary:
	var half := VBoxContainer.new()
	half.alignment = BoxContainer.ALIGNMENT_CENTER
	half.add_theme_constant_override("separation", 12)
	half.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(half)

	var cap := Label.new()
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.set_label(cap, "subtitle", caption, "field_fg")
	half.add_child(cap)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	half.add_child(row)
	var side_i := _sides.size()
	row.add_child(_step_button("<", func() -> void: _step_deck(side_i, -1)))
	var box := ThemeDeckBox3D.new()
	row.add_child(box)
	row.add_child(_step_button(">", func() -> void: _step_deck(side_i, 1)))

	# The deck name is a drop-down: jump to any deck, grouped under set captions.
	var dd := UIKit.make_dropdown(DECK_DD_W)
	dd.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var last_set := ""
	for i in range(_decks.size()):
		var deck: Dictionary = _decks[i]
		if str(deck["set_name"]) != last_set:
			last_set = str(deck["set_name"])
			dd.add_separator(last_set)
		dd.add_item(str(deck["name"]), i)
	dd.item_selected.connect(func(item: int) -> void:
		_pick_deck(side_i, dd.get_item_id(item)))
	half.add_child(dd)

	var set_lbl := Label.new()
	set_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	half.add_child(set_lbl)

	# The mouse wheel anywhere over the half steps its deck.
	half.gui_input.connect(func(event: InputEvent) -> void:
		var d := _wheel_step(event)
		if d != 0:
			_step_deck(side_i, d))
	return {"index": index, "box": box, "dd": dd, "set": set_lbl, "half": half}


func _step_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UIKit.style_button(b, "secondary")
	b.custom_minimum_size = Vector2(STEP_BTN_W, 0.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	return b


func _wheel_step(event: InputEvent) -> int:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			return -1
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return 1
	return 0


# ── Layout ───────────────────────────────────────────────────────────────────────────────────

func _layout() -> void:
	if _band == null:
		return
	var s := UIKit.item_scale()
	var w := UIKit.screen_w()
	var top := UIKit.CONTENT_TOP
	var band_h := TOP_BAND_H * s
	var area_h := UIKit.content_h() - band_h

	_band.position = Vector2(0.0, top)
	_band.size = Vector2(w, band_h)
	_music_dd.custom_minimum_size.x = MUSIC_DD_W * s
	UIKit.fit_dropdown_width(_music_dd)
	_prize_label.custom_minimum_size.x = PRIZE_NUM_W * s
	UIKit.style_label(_prize_label, "title", "field_fg")
	for row in _band.get_child(0).get_children():
		for c in row.get_children():
			if c.has_meta("band_caption"):
				(c as Label).custom_minimum_size.x = CAPTION_W * s
			elif c.has_meta("prize_cards"):
				var hb := c as HBoxContainer
				hb.add_theme_constant_override("separation", int(PRIZE_GAP * s))
				# Room for all six, so the row never shifts as cards come and go.
				hb.custom_minimum_size = Vector2(
						(PRIZE_CARD.x * MAX_PRIZES + PRIZE_GAP * (MAX_PRIZES - 1)) * s, PRIZE_CARD.y * s)
	for card in _prize_cards:
		card.custom_minimum_size = PRIZE_CARD * s
		card.pivot_offset = PRIZE_CARD * s * 0.5

	for i in range(_sides.size()):
		var half: VBoxContainer = _sides[i]["half"]
		half.position = Vector2(w * 0.5 * i, top + band_h)
		half.size = Vector2(w * 0.5, area_h)
		(_sides[i]["box"] as Control).custom_minimum_size = BOX_SIZE * s
		(_sides[i]["dd"] as Control).custom_minimum_size.x = DECK_DD_W * s
		UIKit.fit_dropdown_width(_sides[i]["dd"])
		UIKit.style_label(_sides[i]["set"], "small_label", "field_mute")
	_divider.position = Vector2(w * 0.5 - 1.0, top + band_h + 30.0 * s)
	_divider.size = Vector2(2.0, area_h - 60.0 * s)


# ── Picking ──────────────────────────────────────────────────────────────────────────────────

func _step_deck(side_i: int, d: int) -> void:
	if _decks.is_empty():
		return
	_pick_deck(side_i, posmod(int(_sides[side_i]["index"]) + d, _decks.size()))


func _pick_deck(side_i: int, deck_i: int) -> void:
	if _decks.is_empty() or _launching:
		return
	_sides[side_i]["index"] = clampi(deck_i, 0, _decks.size() - 1)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_show_side(side_i)


func _show_side(side_i: int) -> void:
	var side: Dictionary = _sides[side_i]
	var dd: OptionButton = side["dd"]
	if _decks.is_empty():
		dd.disabled = true
		dd.text = "No theme decks found"
		return
	var deck_i := int(side["index"])
	var deck: Dictionary = _decks[deck_i]
	(side["box"] as ThemeDeckBox3D).show_deck(str(deck["set_id"]), str(deck["name"]))
	dd.select(dd.get_item_index(deck_i))
	UIKit.set_label(side["set"], "small_label", str(deck["set_name"]), "field_mute")


func _step_prizes(d: int) -> void:
	if _launching:
		return
	var was := _prizes
	_prizes = clampi(_prizes + d, 1, MAX_PRIZES)
	if _prizes == was:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select if d > 0 else SoundManagerScript.SFX_minus_select)
	_show_prizes(true)


## The count, and that many prize cards drawn beside it; a card that just arrived pops in.
func _show_prizes(animate: bool) -> void:
	_prize_label.text = str(_prizes)
	# Unused cards go transparent rather than hidden: visible=false would collapse their slot
	# and the row would shuffle.
	for i in range(_prize_cards.size()):
		var card := _prize_cards[i]
		var drawn := i < _prizes
		if animate and drawn and card.modulate.a < 0.5:
			card.scale = Vector2(0.4, 0.4)
			card.create_tween().tween_property(card, "scale", Vector2.ONE, PRIZE_POP_TIME) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		card.modulate.a = 1.0 if drawn else 0.0


func _show_music(play: bool) -> void:
	if _tracks.is_empty():
		_music_dd.disabled = true
		_music_dd.text = "-"
		return
	_music_dd.select(_music_dd.get_item_index(_music_i))
	_music_dd.tooltip_text = _tracks[_music_i]
	if play:
		SoundManagerScript.play_bgm(SoundManagerScript.bgm_path(_tracks[_music_i]), true)


# ── Leaving ──────────────────────────────────────────────────────────────────────────────────

func _remember_picks() -> void:
	if _decks.is_empty():
		return
	GameState.theme_battle_player = (_decks[int(_sides[0]["index"])] as Dictionary).duplicate()
	GameState.theme_battle_cpu = (_decks[int(_sides[1]["index"])] as Dictionary).duplicate()
	GameState.theme_battle_prizes = _prizes
	GameState.theme_battle_music = _tracks[_music_i] if not _tracks.is_empty() else ""


func _on_ok_pressed() -> void:
	if _launching or _decks.is_empty():
		return
	_launching = true
	_remember_picks()
	GameState.theme_battle_active = true
	GameState.test_match_mode = true   # no saves, records, rewards, medals or affection
	GameState.current_opponent_name = GameState.THEME_BATTLE_OPPONENT
	GameState.current_opponent_deck = str(GameState.theme_battle_cpu.get("name", ""))
	GameState.current_opponent_map = ""
	GameState.forced_opponent_overrides = {}
	GameState.returning_from_battle = false
	GameState.battle_result = ""
	GameState.return_map_scene_path = GameState.THEME_BATTLE_SCENE
	GameState.last_battled_opponent_entry = GameState.build_test_opponent_data()
	GameState.clear_match_series()
	SoundManagerScript.stop_bgm()
	# The same zoom-blur -> VS -> shuffle -> deal as an overworld battle, zooming out of this screen.
	await MatchTransition.start_from_overworld(null)


func _on_cancel_pressed() -> void:
	if _launching:
		return
	_remember_picks()
	GameState.end_theme_battle()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	SoundManagerScript.stop_bgm()
	var target: String = GameState.menu_return_scene_path if GameState.has_menu_return_state else DEFAULT_MAP
	SceneCache.change_scene(target)


## An open drop-down list owns Esc / B (it closes the list, not the screen).
func _list_open() -> bool:
	if _music_dd != null and _music_dd.get_popup().visible:
		return true
	for side in _sides:
		if (side["dd"] as OptionButton).get_popup().visible:
			return true
	return false


func _input(event: InputEvent) -> void:
	if _launching or MatchTransition.is_returning() or _list_open():
		return
	if UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()

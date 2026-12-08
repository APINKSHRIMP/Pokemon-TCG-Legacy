extends Control

## THEME DECK BATTLE - the Theme Deck Man's screen (Town Hall upstairs, 2026-12-02; restyled
## 2026-12-03 to sit with the battle intro).
##
## Under the header, centred: MUSIC (a drop-down of every music track in Audio/BGM, split by
## source game under a caption per game like the deck list's sets - ambience loops never
## listed, see SoundManagerScript.is_music_track; the picked track plays here as a preview)
## and PRIZE CARDS (< > with the card backs centred between the arrows; no number - the row
## is centred on the screen and never changes width). Below, YOUR DECK and OPPONENT'S DECK either side of a faint divider (the
## VS badge and gradient line come right after OK, on the VS screen): each side has the intro's
## name block (bold caption, a rule in that side's colour), its theme deck as the spinning 3D box
## (ThemeDeckBox3D) on a floor glow in the side's colour, < > to step through every theme deck
## in NPC_and_Opponent_Data/Theme_Decks (set order, as the deck builder lists them), and the
## deck name as a drop-down to jump straight to any deck. OK starts a normal match with no
## stakes; Cancel walks back to the map.
##
## Everything here is drawn to read over a busy backdrop (the overworld, blurred and zoomed,
## like the VS screen) - nothing relies on the plain field behind it.
##
## The match runs in test_match_mode + GameState.theme_battle_active: nothing is saved, nothing
## is won, the clock stands still, the player flips their own coin and the CPU the Zzz Pokeball
## Red. The outro comes straight back here, picks intact (GameState.theme_battle_*).
##
## Controls: arrows / D-pad move between the controls, A / Space / Enter presses (and opens a
## drop-down), the mouse wheel over a deck box (or the prize row) steps it, B / Esc / Cancel
## closes an open list, else leaves.

const THEME_DECKS_FOLDER := "res://NPC_and_Opponent_Data/Theme_Decks/"
const SET_DICT_PATH := "res://Player_Data/Player_Owned_Cards/Set_ID_Names_Dictionary.json"
const DEFAULT_MAP := "res://Scenes/Map_Scenes/TownHall_Upstairs.tscn"
const DEFAULT_MUSIC := "normal_battle (PTCG Normal Duel)"
const PRIZE_BACK := "res://Image_Assets/Sleeves/1_Default_English.png"
const GLOW_SHADER := "res://Scripts/Shaders/UI_Floor_Glow.gdshader"
const MAX_PRIZES := 6

## TWEAKABLE - design (1920x1080) sizes; they grow with UIKit.item_scale().
const BAND_TOP := 6.0            # header -> MUSIC caption
const CAPTION_GAP := 6.0         # caption -> its control
const ROW_GAP := 22.0            # music box -> PRIZE CARDS caption
const BAND_TO_DECKS := 26.0      # prize row -> the deck halves
const DECKS_LIFT := 40.0         # the halves sit this far above centre in their area: less gap on top, more below
const MUSIC_DD_W := 860.0
const DECK_DD_W := 460.0
const BOX_SIZE := Vector2(300.0, 450.0)
const STEP_BTN_W := 64.0
const PRIZE_CARD := Vector2(36.0, 50.0)
const PRIZE_GAP := 8.0
const PRIZE_POP_TIME := 0.16
const SIDE_FONT := 36            # "YOUR DECK" - the intro's trainer-name size
const SIDE_TRACK_EM := 0.09
const RULE_W := 300.0
const RULE_H := 3.0
const GLOW_SIZE := Vector2(330.0, 74.0)
const GLOW_ALPHA := 0.55
const GLOW_SOFTNESS := 0.62
const GLOW_FLOOR_Y := 0.86       # of the box rect's height: where the box's base sits
const DIVIDER_W := 2.0
const DIVIDER_ALPHA := 0.22      # at its brightest, mid-height; it fades out at both ends
const DIVIDER_INSET := 24.0      # short of the prize row / the footer
const INTRO_TIME := 0.42

var _decks: Array = []          # [{name, path, set_id, set_name}]
var _tracks: Array = []         # bare BGM track names, in display-title order
var _sides: Array = []          # [{index, box, dd, half, cap, rule, glow, stage}] - 0 = player, 1 = CPU
var _prizes: int = 4
var _music_i: int = 0
var _music_cap: Label
var _music_dd: UIDropdown
var _prize_cap: Label
var _prize_row: HBoxContainer
var _prize_step: Array[Control] = []   # the < and > buttons
var _prize_cards: Array[TextureRect] = []
var _divider: TextureRect
var _ok: Button
var _launching := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIKit.base_theme()
	# Back from a theme match (or a fresh visit): out of match mode until OK is pressed again.
	GameState.end_theme_battle()

	_decks = _list_theme_decks()
	_tracks = _list_tracks()

	MenuBackdrop.add_field(self)   # blurred overworld behind the menu (plain field with no capture)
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

	_build_divider()
	_build_band()
	_sides.append(_build_half(true, _deck_index(GameState.theme_battle_player, 0)))
	_sides.append(_build_half(false, _deck_index(GameState.theme_battle_cpu, 1)))

	_prizes = clampi(GameState.theme_battle_prizes, 1, MAX_PRIZES)
	var want: String = GameState.theme_battle_music if GameState.theme_battle_music != "" else DEFAULT_MUSIC
	_music_i = maxi(_tracks.find(want), 0)

	for i in range(_sides.size()):
		_show_side(i)
	_show_prizes(false)
	_show_music(true)
	# After the boxes have their text: an empty box measures a row shorter.
	_layout()
	UIKit.on_screen_resized(_layout)
	_play_intro.call_deferred()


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

## A faint vertical hairline between the two halves, fading out at both ends.
func _build_divider() -> void:
	var g := Gradient.new()
	var c := UITheme.col("field_fg")
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, DIVIDER_ALPHA), Color(c, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 1
	tex.height = 64
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0)
	_divider = TextureRect.new()
	_divider.texture = tex
	_divider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_divider.stretch_mode = TextureRect.STRETCH_SCALE
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_divider)


## MUSIC and PRIZE CARDS, centred under the header.
func _build_band() -> void:
	_music_cap = _caption("Music")
	_music_dd = UIKit.make_dropdown(MUSIC_DD_W)
	# Split by game like the deck list is by set: a caption per game, the rows just the song;
	# the closed box shows the whole "Pokemon <Game> - <Song>".
	var seen := {}
	var game := ""
	for i in range(_tracks.size()):
		var track: String = _tracks[i]
		var full := SoundManagerScript.bgm_display_name(track)
		var song := SoundManagerScript.bgm_song_name(track)
		# Two different files can translate to the same title: number the later ones.
		seen[full] = int(seen.get(full, 0)) + 1
		if int(seen[full]) > 1:
			song += " (%d)" % int(seen[full])
			full += " (%d)" % int(seen[full])
		var g := SoundManagerScript.bgm_game_name(track)
		if g != game:
			game = g
			_music_dd.add_separator(game)
		_music_dd.add_item(song, i, full)
	_music_dd.item_selected.connect(func(id: int) -> void:
		_music_i = id
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
		_show_music(true))
	add_child(_music_dd)

	_prize_cap = _caption("Prize cards")
	_prize_row = HBoxContainer.new()
	_prize_row.add_theme_constant_override("separation", 14)
	_prize_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_prize_row)
	# < [cards] > - no number; the cards sit centred in a box as wide as MAX_PRIZES cards, so
	# the arrows never move and the cards grow / shrink from the middle (user, 2026-12-03).
	var prev := _step_button("<", func() -> void: _step_prizes(-1))
	var next := _step_button(">", func() -> void: _step_prizes(1))
	var cards := HBoxContainer.new()
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_prize_row.add_child(prev)
	_prize_row.add_child(cards)
	_prize_row.add_child(next)
	_prize_step.append(prev)
	_prize_step.append(next)
	var back: Texture2D = load(PRIZE_BACK)
	for i in range(MAX_PRIZES):
		var c := TextureRect.new()
		c.texture = back
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cards.add_child(c)
		_prize_cards.append(c)
		UIKit.add_drop_shadow(c)
	_prize_row.gui_input.connect(func(event: InputEvent) -> void:
		var d := _wheel_step(event)
		if d != 0:
			_step_prizes(d))


## A small tracked caption, centred over the control under it.
func _caption(text: String) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.set_label(l, "small_label", text, "field_mute")
	add_child(l)
	return l


func _build_half(is_player: bool, index: int) -> Dictionary:
	var side_col: Color = UITheme.battle_col("side_player" if is_player else "side_opponent")
	var half := VBoxContainer.new()
	half.alignment = BoxContainer.ALIGNMENT_CENTER
	half.add_theme_constant_override("separation", 10)
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(half)

	# The intro's name block: bold caption, a rule in the side's colour.
	var cap := Label.new()
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.text = UITheme.cased("name", "Your deck" if is_player else "Opponent's deck")
	cap.add_theme_font_override("font", UITheme.font("name"))
	cap.add_theme_color_override("font_color", UITheme.col(UIKit.visible_colour("field_fg")))
	half.add_child(cap)
	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half.add_child(rule_wrap)
	var rule := ColorRect.new()
	rule.color = side_col
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(rule)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	half.add_child(row)
	var side_i := _sides.size()
	row.add_child(_step_button("<", func() -> void: _step_deck(side_i, -1)))
	# The box stands on a floor glow in its side's colour, like the trainers on the VS screen.
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(stage)
	var glow := ColorRect.new()
	glow.color = Color.WHITE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gmat := ShaderMaterial.new()
	gmat.shader = load(GLOW_SHADER)
	var gcol := side_col
	gcol.a = GLOW_ALPHA
	gmat.set_shader_parameter("glow_col", gcol)
	gmat.set_shader_parameter("softness", GLOW_SOFTNESS)
	glow.material = gmat
	stage.add_child(glow)
	var box := ThemeDeckBox3D.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.add_child(box)
	row.add_child(_step_button(">", func() -> void: _step_deck(side_i, 1)))
	# The mouse wheel over the box steps its deck.
	stage.gui_input.connect(func(event: InputEvent) -> void:
		var d := _wheel_step(event)
		if d != 0:
			_step_deck(side_i, d))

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
	dd.item_selected.connect(func(id: int) -> void: _pick_deck(side_i, id))
	half.add_child(dd)

	return {"index": index, "box": box, "dd": dd, "half": half, "cap": cap, "rule": rule,
			"glow": glow, "stage": stage}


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
	if _prize_row == null:
		return
	var s := UIKit.item_scale()
	var w := UIKit.screen_w()
	var cx := w * 0.5
	var y := UIKit.CONTENT_TOP + BAND_TOP * s

	# MUSIC
	_music_cap.position = Vector2(0.0, y)
	_music_cap.size = Vector2(w, 0.0)
	y += _music_cap.get_combined_minimum_size().y + CAPTION_GAP * s
	_music_dd.custom_minimum_size.x = MUSIC_DD_W * s
	_music_dd.fit_width()
	_music_dd.reset_size()
	_music_dd.position = Vector2(cx - _music_dd.get_combined_minimum_size().x * 0.5, y)
	y += _music_dd.get_combined_minimum_size().y + ROW_GAP * s

	# PRIZE CARDS
	_prize_cap.position = Vector2(0.0, y)
	_prize_cap.size = Vector2(w, 0.0)
	y += _prize_cap.get_combined_minimum_size().y + CAPTION_GAP * s
	var cards_box := _prize_cards[0].get_parent() as HBoxContainer
	cards_box.add_theme_constant_override("separation", int(PRIZE_GAP * s))
	cards_box.custom_minimum_size.x = PRIZE_CARD.x * s * MAX_PRIZES + PRIZE_GAP * s * (MAX_PRIZES - 1)
	for card in _prize_cards:
		card.custom_minimum_size = PRIZE_CARD * s
		card.pivot_offset = PRIZE_CARD * s * 0.5
	_prize_row.position.y = y
	_place_prize_row()
	y += maxf(PRIZE_CARD.y * s, _prize_step[0].get_combined_minimum_size().y) + BAND_TO_DECKS * s
	var band_bottom := y

	# The two halves.
	var area_h := UIKit.content_bottom() - band_bottom
	for i in range(_sides.size()):
		var side: Dictionary = _sides[i]
		var half: VBoxContainer = side["half"]
		half.position = Vector2(w * 0.5 * i, band_bottom - DECKS_LIFT * s)
		half.size = Vector2(w * 0.5, area_h)
		var cap: Label = side["cap"]
		cap.add_theme_font_size_override("font_size", int(round(SIDE_FONT * s)))
		cap.add_theme_constant_override("font_spacing_glyph", int(round(SIDE_TRACK_EM * SIDE_FONT * s)))
		(side["rule"] as ColorRect).custom_minimum_size = Vector2(RULE_W * s, maxf(2.0, RULE_H * s))
		var stage: Control = side["stage"]
		stage.custom_minimum_size = BOX_SIZE * s
		var glow: ColorRect = side["glow"]
		glow.size = GLOW_SIZE * s
		# Centred on where the box's base meets the floor (the 3D box stops short of its rect).
		glow.position = Vector2((BOX_SIZE.x - GLOW_SIZE.x) * 0.5 * s, (BOX_SIZE.y * GLOW_FLOOR_Y - GLOW_SIZE.y * 0.5) * s)
		var dd: UIDropdown = side["dd"]
		dd.custom_minimum_size.x = DECK_DD_W * s
		dd.fit_width()
	_divider.position = Vector2(cx - DIVIDER_W * s * 0.5, band_bottom + DIVIDER_INSET * s)
	_divider.size = Vector2(maxf(1.0, DIVIDER_W * s), maxf(0.0, area_h - 2.0 * DIVIDER_INSET * s))

## The prize row (< fixed-width card box >) is centred on the screen; its width never changes.
func _place_prize_row() -> void:
	_prize_row.reset_size()
	_prize_row.position.x = UIKit.screen_w() * 0.5 - _prize_row.get_combined_minimum_size().x * 0.5


func _ui_still() -> bool:
	return UITheme.motion_reduced()


## On arrival: the two sides slide in from their edges and the divider fades up between them.
func _play_intro() -> void:
	if _ui_still():
		return
	var s := UIKit.item_scale()
	var tw := create_tween().set_parallel()
	_divider.modulate.a = 0.0
	tw.tween_property(_divider, "modulate:a", 1.0, INTRO_TIME).set_delay(INTRO_TIME * 0.4)
	for i in range(_sides.size()):
		var half: Control = _sides[i]["half"]
		var rest := half.position
		half.position.x += (-1.0 if i == 0 else 1.0) * 120.0 * s
		half.modulate.a = 0.0
		tw.tween_property(half, "position:x", rest.x, INTRO_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(half, "modulate:a", 1.0, INTRO_TIME * 0.8)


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
	var dd: UIDropdown = side["dd"]
	if _decks.is_empty():
		dd.disabled = true
		dd.text = "No theme decks found"
		return
	var deck_i := int(side["index"])
	var deck: Dictionary = _decks[deck_i]
	(side["box"] as ThemeDeckBox3D).show_deck(str(deck["set_id"]), str(deck["name"]))
	dd.select_id(deck_i)


func _step_prizes(d: int) -> void:
	if _launching:
		return
	var was := _prizes
	_prizes = clampi(_prizes + d, 1, MAX_PRIZES)
	if _prizes == was:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select if d > 0 else SoundManagerScript.SFX_minus_select)
	_show_prizes(true)


## That many prize cards, centred between the arrows; a card that just arrived pops in.
func _show_prizes(animate: bool) -> void:
	for i in range(_prize_cards.size()):
		var card := _prize_cards[i]
		var drawn := i < _prizes
		if animate and drawn and not card.visible and not _ui_still():
			card.scale = Vector2(0.4, 0.4)
			card.create_tween().tween_property(card, "scale", Vector2.ONE, PRIZE_POP_TIME) \
					.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		card.visible = drawn
	_prize_row.reset_size.call_deferred()


func _show_music(play: bool) -> void:
	if _tracks.is_empty():
		_music_dd.disabled = true
		_music_dd.text = "-"
		return
	_music_dd.select_id(_music_i)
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
	_close_lists()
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
	_close_lists()
	_remember_picks()
	GameState.end_theme_battle()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	SoundManagerScript.stop_bgm()
	var target: String = GameState.menu_return_scene_path if GameState.has_menu_return_state else DEFAULT_MAP
	MenuTransition.return_to_scene(target)   # un-zooms back into the map


func _dropdowns() -> Array:
	var out: Array = [_music_dd]
	for side in _sides:
		out.append(side["dd"])
	return out


func _close_lists() -> void:
	for dd in _dropdowns():
		(dd as UIDropdown).close()


## An open list owns Esc / B (it closes the list, not the screen).
func _list_open() -> bool:
	for dd in _dropdowns():
		if (dd as UIDropdown).is_open():
			return true
	return false


func _input(event: InputEvent) -> void:
	if _launching or MatchTransition.is_returning() or _list_open():
		return
	if UIInput.is_cancel(event):
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()

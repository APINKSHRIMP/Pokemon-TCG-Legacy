class_name IntroDeckChoice
extends Control

# ============================================================
# A DECK CHOICE — three decks fanned out over the map
# ============================================================
# Each deck's box at the front of four of its headline cards spread like a hand, with the deck's name under
# them and a system box along the bottom ("Choose which deck you want to keep").
#
#   var choice := IntroDeckChoice.show_on(_ui_layer, IntroDeckChoice.olly_decks(" Starter Deck"))
#   var id: String = await choice.picked
#
# One deck is {"id", "title", "art": its box (Image_Assets/Packs/<art>.webp, or a whole path), "cards": four card ids}.

signal picked(id: String)

# Each pair's four showcase cards, for the Starter Decks and the full Decks.
const SHOWCASE := {
	" Starter Deck": {
		"Water Fight": ["base1-63", "base1-65", "base1-52", "base1-47"],
		"Grass Psy":   ["base1-44", "base1-55", "base1-49", "base1-43"],
		"Fire Shock":  ["base1-46", "base1-60", "base1-58", "base1-53"],
	},
	" Deck": {
		"Water Fight": ["base1-42", "base1-64", "base1-34", "base1-19"],
		"Grass Psy":   ["base1-30", "base1-37", "base1-49", "base1-32"],
		"Fire Shock":  ["base1-24", "base1-23", "base1-14", "base1-9"],
	},
}
const PROMPT_TEXT := "Choose which deck you want to keep"
# The boxed deck, the front card of each fan (Image_Assets/Packs/<id>.webp).
const DECK_ART := {"Fire Shock": "starterdeck1_a", "Grass Psy": "starterdeck1_b", "Water Fight": "starterdeck1_c"}

# ── TWEAKABLE layout (1920x1080 reference px) ─────────────────────────────
const CARD_SIZE      := Vector2(170.0, 237.0)   # one card in a fan
const FAN_STEP       := Vector2(78.0, 10.0)     # each card sits this far right/down of the last
const GROUP_CENTRES  := [320.0, 960.0, 1600.0]  # x centre of each deck group (box included)
const PAIR_CENTRES := [600.0, 1320.0]
const CARDS_MID_Y    := 540.0                   # the middle of the fan sits here (screen middle)
const NAME_GAP       := 34.0                    # fan bottom -> deck name
# The deck box is the front card of the fan (left, over the other four), centred on a
# card's height.
const BOX_HEIGHT     := 250.0
const NAME_SIZE      := 44
const PULSE_SCALE    := 1.07                    # hovered group grows to this...
const PULSE_TIME     := 0.45                    # ...and back, every PULSE_TIME * 2 seconds
const PROMPT_HEIGHT  := 138.0

# ── TWEAKABLE entrance ──────────────────────────────────────────────────────
# The screen dims and the prompt appears, then each deck flies up from below while
# fading in from transparent, one after another.
const DIM_ALPHA       := 0.8    # how dark the screen goes (the gift screen's darkness)
const DIM_FADE_TIME   := 0.4    # the dim and the prompt fade up FIRST; the decks follow
const DECK_FLY_TIME   := 1.0    # one deck's flight + fade
const DECK_FLY_STAGGER := 0.5   # from one deck setting off to the next
const DECK_FLY_FROM_Y := 520.0  # how far below its resting place a deck starts
const CARD_DEAL_TIME    := 0.45
const CARD_DEAL_STAGGER := 0.12

var _groups: Array[Control] = []
var _decks: Array = []
var _hovered: int = -1
var _pulse: Tween = null
var _armed: bool = false
var _dim: ColorRect = null
var _prompt: Control = null
var _rest_y: Array = []          # each group's resting y, for the entrance
var _cards: Array = []           # per group: its fan cards, front to back
var _entrance: Tween = null


## Olly's three, " Starter Deck" or " Deck".
static func olly_decks(suffix: String) -> Array:
	return GameState.STARTER_DECK_PAIRS.map(func(pair: String) -> Dictionary:
		return {"id": pair, "title": pair + suffix, "art": DECK_ART[pair], "cards": SHOWCASE[suffix][pair]})


static func show_on(parent: Node, decks: Array) -> IntroDeckChoice:
	var choice := IntroDeckChoice.new()
	choice._decks = decks
	parent.add_child(choice)
	return choice


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, DIM_ALPHA)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind the decks is clickable
	add_child(_dim)
	for i in _decks.size():
		_cards.append([])
		_groups.append(_build_group(_decks[i], GROUP_CENTRES[i] if _decks.size() > 2 else PAIR_CENTRES[i]))
		_rest_y.append(_groups[i].position.y)
	_build_prompt()
	_play_entrance()


## Dim + prompt fade up, then the decks fly in one by one.
func _play_entrance() -> void:
	_armed = false
	if _entrance != null and _entrance.is_valid():
		_entrance.kill()
	_dim.modulate.a = 0.0
	_prompt.modulate.a = 0.0
	for i in _groups.size():
		_groups[i].scale = Vector2.ONE
		_groups[i].position.y = _rest_y[i] + DECK_FLY_FROM_Y
		_groups[i].modulate.a = 0.0
	_entrance = create_tween().set_parallel(true)
	_entrance.tween_property(_dim, "modulate:a", 1.0, DIM_FADE_TIME)
	_entrance.tween_property(_prompt, "modulate:a", 1.0, DIM_FADE_TIME)
	for i in _groups.size():
		var start: float = DIM_FADE_TIME + DECK_FLY_STAGGER * i
		var g: Control = _groups[i]
		# Up from below, slowing, a few px past its spot and back down onto it.
		UIKit.fly_in(g, Vector2(g.position.x, _rest_y[i] + DECK_FLY_FROM_Y),
				Vector2(g.position.x, _rest_y[i]), DECK_FLY_TIME, start)
	# Then the cards: out from behind each box, left to right, fading in as they go.
	var armed_at: float = DIM_FADE_TIME
	for f in _cards.size():
		var fan: Array = _cards[f]
		var deal_start: float = DIM_FADE_TIME + DECK_FLY_STAGGER * f + DECK_FLY_TIME
		for c in fan.size():
			var card: Control = fan[c]
			var spot: Vector2 = FAN_STEP * (c + 1)
			UIKit.fly_in(card, Vector2(0.0, spot.y), spot, CARD_DEAL_TIME,
					deal_start + CARD_DEAL_STAGGER * c)
		armed_at = maxf(armed_at, deal_start + CARD_DEAL_STAGGER * maxi(0, fan.size() - 1) + CARD_DEAL_TIME)
	_entrance.tween_interval(armed_at)
	_entrance.chain().tween_callback(func() -> void: _armed = true)


func _build_group(deck: Dictionary, centre_x: float) -> Control:
	var ids: Array = deck["cards"]
	# The deck box is the front (left) slot of the fan; the four cards follow behind it.
	var slots: int = ids.size() + 1
	var fan_w: float = CARD_SIZE.x + FAN_STEP.x * (slots - 1)
	var fan_h: float = CARD_SIZE.y + FAN_STEP.y * (slots - 1)

	# The deck box: in front of every card, sitting where the first card would.
	var box_path := str(deck["art"])
	if not box_path.begins_with("res://"):
		box_path = "res://Image_Assets/Packs/%s.webp" % box_path
	var box_tex: Texture2D = load(box_path) if ResourceLoader.exists(box_path) else null
	var box_size := Vector2(BOX_HEIGHT * 0.623, BOX_HEIGHT)
	if box_tex != null and box_tex.get_height() > 0:
		box_size.x = BOX_HEIGHT * float(box_tex.get_width()) / float(box_tex.get_height())
	var box_pos := Vector2(0.0, (CARD_SIZE.y - box_size.y) * 0.5)
	# Everything the group draws spans x 0 .. content_w; that whole width is centred.
	var content_w: float = fan_w

	# The group is the hover target and the thing that pulses, so it is sized to cover
	# the fan and the name together and pivots on its middle.
	var group := Control.new()
	group.mouse_filter = Control.MOUSE_FILTER_STOP
	group.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(group)

	if box_tex != null:
		var box := TextureRect.new()
		box.texture = box_tex
		box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		box.stretch_mode = TextureRect.STRETCH_SCALE
		box.size = box_size
		box.position = box_pos
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.z_index = slots   # over every card
		group.add_child(box)

	for i in ids.size():
		var rect := TextureRect.new()
		rect.texture = load(_card_path(ids[i]))
		rect.material = CardFoil.material_for(rect.texture)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.size = CARD_SIZE
		rect.position = FAN_STEP * (i + 1)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Later cards UNDER earlier ones, as in a hand held up: the box is the hero.
		rect.z_index = ids.size() - i
		group.add_child(rect)
		_cards[_cards.size() - 1].append(rect)

	var label := Label.new()
	# The dialogue font, in sentence case -- the same face as every message box.
	UIKit.set_label(label, "body", str(deck["title"]), "field_fg", NAME_SIZE)
	label.add_theme_font_override("font", UITheme.font_card("body"))
	label.add_theme_color_override("font_color", Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size = Vector2(maxf(content_w, 440.0), NAME_SIZE * 2.6)
	label.position = Vector2((content_w - label.size.x) * 0.5, fan_h + NAME_GAP)
	group.add_child(label)

	group.size = Vector2(content_w, label.position.y + label.size.y)
	# The middle of the CARDS on the screen's middle -- not the middle of cards + name.
	group.position = Vector2(centre_x - content_w * 0.5, CARDS_MID_Y - fan_h * 0.5)
	group.pivot_offset = Vector2(content_w * 0.5, fan_h * 0.5)

	var index := _groups.size()
	group.mouse_entered.connect(_set_hovered.bind(index))
	group.mouse_exited.connect(func() -> void:
		if _hovered == index:
			_set_hovered(-1))
	group.gui_input.connect(_on_group_input.bind(index))
	return group


func _build_prompt() -> void:
	var built := MessageBoxHelper.build(PROMPT_HEIGHT, -1, false)
	var box: DynamicMessageBox = built["root"]
	_prompt = box
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.set_system_variant(true)
	box.show_advance_caret(false)
	box.set_body_text(PROMPT_TEXT)


func _card_path(card_id: String) -> String:
	var set_code: String = card_id.split("-")[0]
	return "res://Image_Assets/Card_Image_Library/" + set_code + "/Large/" + AssetLookup.card_image_name(card_id) + ".webp"


# ── Hover: the whole group breathes ─────────────────────────────────────────

func _set_hovered(index: int) -> void:
	if index == _hovered:
		return
	if not _armed and index >= 0:
		return   # still flying in
	if _pulse != null and _pulse.is_valid():
		_pulse.kill()
	if _hovered >= 0:
		var old := _groups[_hovered]
		var back := old.create_tween()
		back.tween_property(old, "scale", Vector2.ONE, PULSE_TIME * 0.5)
	_hovered = index
	if index < 0:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var g := _groups[index]
	_pulse = g.create_tween().set_loops()
	_pulse.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pulse.tween_property(g, "scale", Vector2(PULSE_SCALE, PULSE_SCALE), PULSE_TIME)
	_pulse.tween_property(g, "scale", Vector2.ONE, PULSE_TIME)


func _on_group_input(event: InputEvent, index: int) -> void:
	if _armed and UIInput.is_click(event):
		accept_event()
		_choose(index)


# Keys: Left/Right move the highlight, Enter/Space takes it.
func _input(event: InputEvent) -> void:
	if not _armed or not visible:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		return   # the groups' own mouse handlers
	var dir := UIInput.nav_direction(event)
	if dir == Vector2i.ZERO and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_A: dir = Vector2i.LEFT
		elif event.keycode == KEY_D: dir = Vector2i.RIGHT
	if dir.x != 0:
		_set_hovered(wrapi(_hovered + dir.x, 0, _groups.size()) if _hovered >= 0 else (0 if dir.x > 0 else _groups.size() - 1))
	elif UIInput.is_accept(event):
		if _hovered >= 0:
			_choose(_hovered)
		else:
			_set_hovered(0)   # first A with nothing highlighted just highlights the first deck
	get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	_armed = false
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	visible = false
	picked.emit(str(_decks[index]["id"]))


## The player answered No to "are you sure?": show the decks again.
func reoffer() -> void:
	_set_hovered(-1)
	visible = true
	_play_entrance()

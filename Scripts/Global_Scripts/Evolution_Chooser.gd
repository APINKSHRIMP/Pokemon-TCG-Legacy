class_name EvolutionChooser
extends Control

# ============================================================
# EVOLUTION CHOOSER (2026-12-01) - "which way will it evolve?"
# ============================================================
# Shown over the map, above the message box ("How do you want to try and evolve Eevee?"),
# when the EVOLVE row (or the bag's USE) finds more than one evolution possible RIGHT NOW.
# Only the possible ones are shown (Eevee with a Water and a Fire Stone = two cards).
#
#   +-----------+  +-----------+
#   |           |  |           |    frosted GLASS cards: the map behind is blurred through
#   |  (art)    |  |  (art)    |    them, tinted with the message box's own fill, with a soft
#   |           |  |           |    sheen and a hairline edge
#   | o Use ... |  | o Use ... |    the picked one lifts, its edge GLOWS (breathing) in the
#   +-----------+  +-----------+    speaker's colour and wears the theme's selection ring
#
# The art is the Field Guide portrait - a BLACK SILHOUETTE until that species is in your
# Field Guide (met). Under it: the item's icon + "Use Water Stone", or a heart + "Affection",
# or what else the rule asks for.
#
# INPUT, the MessageActionMenu way: it never reads keys itself; MapManager's message-box
# routing calls nav() / accept() / cancel(). Mouse: hover a card to pick it, click to choose.
# Emits chosen(String(index)) or cancelled, then frees itself.
#
# ALSO THE BAIT PICKER (2026-12-01): open_free() puts the same cards up with no message box
# (hold Space at a fishing spot - FishingZone). An option with "art" shows that picture (the
# bait) instead of a portrait; click_accepts = false makes a click just pick the card (the
# caller reads index() when Space is let go).
# ============================================================

signal chosen(id: String)
signal cancelled

# -- TWEAKABLES (px at 1920x1080) --
const CARD_W        : float = 290.0   # a card's widest (narrower when many must fit)
const CARD_H        : float = 270.0
const CARD_GAP      : float = 22.0
const SIDE_MARGIN   : float = 60.0    # screen edge -> outermost card, at the least
const DOCK_GAP      : float = 34.0    # cards' bottom -> the message box's top
const RADIUS        : float = 18.0
const PORTRAIT_PX   : float = 96.0    # the Field Guide portraits' size
const ART_MAX_SCALE : float = 2.0
const ART_TOP       : float = 14.0    # card top -> art
const LABEL_FONT    : int   = 21
const LABEL_BOTTOM  : float = 12.0    # card bottom -> the label row
const ICON_PX       : float = 40.0    # the item / heart icon beside the label (the 32px item art has a wide margin)
const ICON_GAP      : float = 8.0
const BLUR_LOD      : float = 3.2     # how blurred the map is through the glass (mip level)
const TINT_ALPHA    : float = 0.45    # how much of the message box's fill tints the glass
const SHEEN         : float = 0.10    # the lighter top of the glass
const GLOW_PX       : float = 16.0    # how far the picked card's glow spreads
const GLOW_PULSE    : float = 1.2     # seconds per breath of the glow
const PICK_LIFT     : float = 10.0    # the picked card rises this much
const PICK_SCALE    : float = 1.04
const PICK_TIME     : float = 0.12
const IN_TIME       : float = 0.16
const IN_STAGGER    : float = 0.05
const IN_RISE       : float = 14.0
const ART_ITEM_MAX_SCALE : float = 4.0   # an "art" option (bait): its picture up to this many times
const SILHOUETTE    := Color(0.0, 0.0, 0.0, 1.0)
const HEART_COLOUR  := Color(1.0, 0.33, 0.52)   # Affection_Hearts.FILL

const GLASS_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 rect_size = vec2(200.0, 200.0);
uniform float pad = 16.0;
uniform float radius = 18.0;
uniform vec4 tint : source_color = vec4(0.1, 0.08, 0.16, 0.4);
uniform vec4 edge_col : source_color = vec4(1.0, 1.0, 1.0, 0.35);
uniform vec4 glow_col : source_color = vec4(1.0, 0.4, 0.8, 1.0);
uniform float glow = 0.0;
uniform float glow_px = 16.0;
uniform float blur_lod = 3.2;
uniform float sheen = 0.1;

float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 full = rect_size + vec2(pad * 2.0);
	vec2 p = UV * full - full * 0.5;
	float d = sd_round(p, rect_size * 0.5, radius);
	float aa = max(fwidth(d), 0.75);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	// the map behind, frosted: a few soft taps from a blurred mip level
	vec2 o = SCREEN_PIXEL_SIZE * 7.0;
	vec3 bg = textureLod(screen_tex, SCREEN_UV, blur_lod).rgb * 0.36;
	bg += textureLod(screen_tex, SCREEN_UV + vec2(o.x, 0.0), blur_lod).rgb * 0.16;
	bg += textureLod(screen_tex, SCREEN_UV - vec2(o.x, 0.0), blur_lod).rgb * 0.16;
	bg += textureLod(screen_tex, SCREEN_UV + vec2(0.0, o.y), blur_lod).rgb * 0.16;
	bg += textureLod(screen_tex, SCREEN_UV - vec2(0.0, o.y), blur_lod).rgb * 0.16;
	vec3 col = mix(bg, tint.rgb, tint.a);
	// a lighter top, fading down
	float t = clamp((p.y + rect_size.y * 0.5) / rect_size.y, 0.0, 1.0);
	col += vec3(sheen) * (1.0 - t) * (1.0 - t);
	// two faint diagonal light bands across the glass
	float diag = fract((p.x + p.y * 0.6) / (rect_size.x * 0.9));
	col += vec3(0.035) * smoothstep(0.0, 0.08, diag) * (1.0 - smoothstep(0.18, 0.26, diag));
	// the hairline edge, brighter (and in the glow colour) when picked
	float edge = 1.0 - smoothstep(0.0, 1.6, abs(d + 1.0));
	vec3 edge_rgb = mix(edge_col.rgb, glow_col.rgb, glow);
	col = mix(col, edge_rgb, edge * mix(edge_col.a, 1.0, glow));
	// the glow outside the edge
	float g = glow * exp(-max(d, 0.0) / max(glow_px * 0.45, 0.001)) * (1.0 - inside);
	vec3 rgb = mix(glow_col.rgb, col, inside);
	COLOR = vec4(rgb, max(inside, g * 0.85) * COLOR.a);
}
"""

static var _shader: Shader = null

var _box: DynamicMessageBox = null
var _options: Array = []        ## [{"into": species, "item": id or "", "label": text, "kind": "item"/"heart"/""}]
var _poke_id: String = ""
var _cursor: int = 0
var _cards: Array = []          ## per option: {"root": Control, "glass": ColorRect, "rest": Vector2}
var _ring: Control = null
var _done: bool = false
var _t: float = 0.0
var _card_size: Vector2 = Vector2(CARD_W, CARD_H)
## open_free(): no box - the cards' bottom edge sits at this y, glowing in _glow.
var _dock_bottom: float = -1.0
var _glow: Color = Color(0, 0, 0, 0)
## false: a click only picks the card (the bait picker); true: a click chooses it.
var click_accepts: bool = true


## Opens over `box`. `options` are PokemonEvolution.ready_targets() entries; `poke_id` is the
## Pokémon (its shiny shows in the portraits it has met).
static func open(box: DynamicMessageBox, options: Array, poke_id: String, start_index: int = 0) -> EvolutionChooser:
	var c := EvolutionChooser.new()
	c.name = "EvolutionChooser"
	c._box = box
	c._options = options.duplicate(true)
	c._poke_id = poke_id
	c._cursor = clampi(start_index, 0, maxi(options.size() - 1, 0))
	var parent := box.get_parent()
	parent.add_child(c)
	parent.move_child(c, box.get_index() + 1)
	return c


## The cards with no message box under them (the bait picker): their bottom edge at
## `dock_bottom`, the picked one glowing `glow`. Choose with accept() / cancel() as usual,
## or read index().
static func open_free(parent: Node, options: Array, dock_bottom: float, glow: Color,
		start_index: int = 0) -> EvolutionChooser:
	var c := EvolutionChooser.new()
	c.name = "BaitChooser"
	c._options = options.duplicate(true)
	c._cursor = clampi(start_index, 0, maxi(options.size() - 1, 0))
	c._dock_bottom = dock_bottom
	c._glow = glow
	parent.add_child(c)
	return c


## The picked option's index.
func index() -> int:
	return _cursor


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = UIKit.screen_size()
	_build()
	_set_cursor(_cursor, false)


func _process(delta: float) -> void:
	if _box != null and is_instance_valid(_box):
		visible = _box.visible
	_t += delta
	# the picked card's glow breathes
	for i in _cards.size():
		var glass: ColorRect = _cards[i]["glass"]
		var target := 0.0
		if i == _cursor:
			target = 0.7 + 0.3 * (0.5 + 0.5 * sin(TAU * _t / GLOW_PULSE))
		var mat := glass.material as ShaderMaterial
		var now := float(mat.get_shader_parameter("glow"))
		mat.set_shader_parameter("glow", lerpf(now, target, clampf(delta * 14.0, 0.0, 1.0)))


# ---- public: the message-box routing ------------------------------------------

func nav(dir: Vector2i) -> void:
	var step := dir.x if dir.x != 0 else dir.y
	if step != 0:
		move(step)


func move(step: int) -> void:
	if _options.size() < 2 or step == 0 or _done:
		return
	_set_cursor(posmod(_cursor + (1 if step > 0 else -1), _options.size()))
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)


func accept() -> void:
	if _done or _options.is_empty():
		return
	_finish(true)


func cancel() -> void:
	if not _done:
		_finish(false)


func close() -> void:
	_done = true
	queue_free()


## No hearts gauge beside this one (Affection_Hearts asks the open menu).
func panel_left() -> float:
	return -INF


# ---- build ----------------------------------------------------------------------

static func _glass_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = GLASS_SHADER
	return _shader


func _ui() -> Node:
	return Engine.get_main_loop().get_root().get_node_or_null("/root/UITheme")


func _build() -> void:
	var n := _options.size()
	var screen := UIKit.screen_size()
	var w := minf(CARD_W, (screen.x - SIDE_MARGIN * 2.0 - CARD_GAP * (n - 1)) / float(maxi(n, 1)))
	_card_size = Vector2(floorf(w), CARD_H)
	var total := _card_size.x * n + CARD_GAP * (n - 1)
	var box_top: float = _box.panel_top_right().y if _box != null \
			else (_dock_bottom + DOCK_GAP if _dock_bottom >= 0.0 else screen.y * 0.7)
	var top := box_top - DOCK_GAP - _card_size.y
	var x := (screen.x - total) * 0.5
	for i in n:
		var rest := Vector2(roundf(x + i * (_card_size.x + CARD_GAP)), roundf(top))
		_cards.append(_make_card(i, rest))
	# fade and rise in, one after another
	if not _ui().motion_reduced():
		for i in _cards.size():
			var root: Control = _cards[i]["root"]
			var rest: Vector2 = _cards[i]["rest"]
			root.modulate.a = 0.0
			root.position = rest + Vector2(0.0, IN_RISE)
			var tw := root.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(root, "modulate:a", 1.0, IN_TIME).set_delay(IN_STAGGER * i)
			tw.tween_property(root, "position", rest - (Vector2(0, PICK_LIFT) if i == _cursor else Vector2.ZERO),
					IN_TIME).set_delay(IN_STAGGER * i)


func _make_card(i: int, rest: Vector2) -> Dictionary:
	var opt: Dictionary = _options[i]
	var root := Control.new()
	root.position = rest
	root.size = _card_size
	root.pivot_offset = _card_size * 0.5
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(root)

	# the glass (bigger than the card by GLOW_PX all round, for the glow)
	var glass := ColorRect.new()
	glass.color = Color.WHITE
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.position = -Vector2(GLOW_PX, GLOW_PX)
	glass.size = _card_size + Vector2(GLOW_PX, GLOW_PX) * 2.0
	var mat := ShaderMaterial.new()
	mat.shader = _glass_shader()
	var ui := _ui()
	var fill: Color = ui.msgbox_col("bg")
	mat.set_shader_parameter("rect_size", _card_size)
	mat.set_shader_parameter("pad", GLOW_PX)
	mat.set_shader_parameter("radius", RADIUS)
	mat.set_shader_parameter("tint", Color(fill.r, fill.g, fill.b, TINT_ALPHA))
	var edge: Color = ui.msgbox_col("border")
	mat.set_shader_parameter("edge_col", Color(edge.r, edge.g, edge.b, 0.55))
	var glow_col: Color = _box.speaker_colour() if _box != null else (_glow if _glow.a > 0.0 else ui.col("accent"))
	mat.set_shader_parameter("glow_col", glow_col)
	mat.set_shader_parameter("glow", 0.0)
	mat.set_shader_parameter("glow_px", GLOW_PX)
	mat.set_shader_parameter("blur_lod", BLUR_LOD)
	mat.set_shader_parameter("sheen", SHEEN)
	glass.material = mat
	root.add_child(glass)

	# the portrait: the species' Field Guide sprite, a silhouette until it has been met -
	# or an option's own "art" (the bait picker)
	var into := str(opt.get("into", ""))
	var met := true
	var path := str(opt.get("art", ""))
	var label_h := ICON_PX + LABEL_BOTTOM + 6.0
	if path != "":
		if ResourceLoader.exists(path):
			var item_tex: Texture2D = load(path)
			var item_room := minf(_card_size.x - 24.0, _card_size.y - ART_TOP - label_h)
			var item_sc := maxf(1.0, floorf(minf(ART_ITEM_MAX_SCALE,
					item_room / maxf(item_tex.get_size().x, item_tex.get_size().y))))
			var item_art := TextureRect.new()
			item_art.texture = item_tex
			item_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			item_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			item_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			item_art.size = item_tex.get_size() * item_sc
			item_art.position = Vector2((_card_size.x - item_art.size.x) * 0.5,
					ART_TOP + (item_room - item_art.size.y) * 0.5)
			item_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(item_art)
		path = ""
	else:
		met = GameState.get_met_pokemon().has(OverworldPokemonData.species_of(into))
		var shiny := met and PokemonHome.is_shiny(_poke_id)
		path = OverworldPokemonData.field_guide_path(into, shiny)
		if not ResourceLoader.exists(path):
			path = OverworldPokemonData.field_guide_path(into, false)
	if path != "" and ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		var room := minf(_card_size.x - 24.0, _card_size.y - ART_TOP - label_h)
		var sc := minf(ART_MAX_SCALE, room / PORTRAIT_PX)
		if sc >= 1.0:
			sc = maxf(1.0, floorf(sc * 4.0) / 4.0)
		var art := TextureRect.new()
		art.texture = tex
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.size = tex.get_size() * sc
		art.position = Vector2((_card_size.x - art.size.x) * 0.5,
				ART_TOP + (room - art.size.y) * 0.5)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not met:
			art.modulate = SILHOUETTE
		root.add_child(art)

	# the label row: icon + text, centred at the foot of the card
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(ICON_GAP))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(8.0, _card_size.y - LABEL_BOTTOM - ICON_PX)
	row.size = Vector2(_card_size.x - 16.0, ICON_PX)
	root.add_child(row)
	var kind := str(opt.get("kind", ""))
	if kind == "item" and str(opt.get("item", "")) != "":
		var icon_path := EvoItems.art_path(str(opt["item"]))
		if ResourceLoader.exists(icon_path):
			var icon := TextureRect.new()
			icon.texture = load(icon_path)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(icon)
	elif kind == "heart":
		row.add_child(_Heart.new())
	var text := Label.new()
	UIKit.set_label(text, "body", str(opt.get("label", "")), "field_fg", LABEL_FONT)
	text.add_theme_color_override("font_color", Color.WHITE)
	text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	text.add_theme_constant_override("shadow_offset_x", 1)
	text.add_theme_constant_override("shadow_offset_y", 1)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# Its own width (a clipped Label reports none), capped to what the card has left.
	var font: Font = text.get_theme_font("font")
	var want := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT).x + 2.0
	var room_x := _card_size.x - 20.0 - (ICON_PX + ICON_GAP if kind != "" else 0.0)
	if want > room_x:
		text.clip_text = true
	text.custom_minimum_size = Vector2(minf(want, room_x), ICON_PX)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)

	root.mouse_entered.connect(func() -> void:
		if not _done and _cursor != i:
			_set_cursor(i)
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select))
	root.gui_input.connect(func(e: InputEvent) -> void:
		if UIInput.is_click(e) and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if not _done:
				_set_cursor(i, false)
				if click_accepts:
					accept()
				else:
					SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select))
	return {"root": root, "glass": glass, "rest": rest}


## The small pink heart beside "Affection" (the hearts gauge's colour).
class _Heart extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(EvolutionChooser.ICON_PX, EvolutionChooser.ICON_PX)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := size.x
		var pts := PackedVector2Array()
		for k in 40:
			var t := TAU * k / 40.0
			var x := 16.0 * pow(sin(t), 3.0)
			var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			pts.append(Vector2(s * 0.5 + x * s / 36.0, s * 0.5 + y * s / 36.0))
		draw_colored_polygon(pts, EvolutionChooser.HEART_COLOUR)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.08, 0.06, 0.1, 0.9), 2.0, true)


# ---- the pick --------------------------------------------------------------------

func _set_cursor(i: int, animate: bool = true) -> void:
	if _cards.is_empty():
		return
	_cursor = i
	for j in _cards.size():
		var root: Control = _cards[j]["root"]
		var rest: Vector2 = _cards[j]["rest"]
		var to_pos := rest - (Vector2(0, PICK_LIFT) if j == i else Vector2.ZERO)
		var to_scale := Vector2.ONE * (PICK_SCALE if j == i else 1.0)
		if animate and not _ui().motion_reduced():
			var tw := root.create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(root, "position", to_pos, PICK_TIME)
			tw.tween_property(root, "scale", to_scale, PICK_TIME)
		else:
			root.position = to_pos
			root.scale = to_scale
	# the theme's selection ring, on the picked card (it moves and scales with it)
	if _ring != null and is_instance_valid(_ring):
		_ring.queue_free()
	var picked: Control = _cards[i]["root"]
	_ring = UIKit.add_selection_ring_rect(picked, Rect2(Vector2.ZERO, _card_size), RADIUS + 4.0)
	var inset: float = UITheme.SEL_RING_PX + 3.0
	_ring.position = -Vector2(inset, inset)
	_ring.size = _card_size + Vector2(inset, inset) * 2.0


func _finish(was_chosen: bool) -> void:
	_done = true
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select if was_chosen
			else SoundManagerScript.SFX_minus_select)
	queue_free()
	if was_chosen:
		chosen.emit(str(_cursor))
	else:
		cancelled.emit()

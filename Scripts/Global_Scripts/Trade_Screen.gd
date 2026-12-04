class_name TradeScreen
extends Control

# ============================================================
# CARD TRADE SCREEN (2026-12-04)
# ============================================================
# Shown behind an NPC's Yes/No box when they offer a card trade (MapManager._open_trade).
# Left = what the player GIVES, right = what they GET; a spinning swap icon between them.
#   open()       the cards float up and fade in, one every CARD_STAGGER seconds (not waiting),
#                then drift gently while the player decides
#   play_swap()  after YES: given cards go grey, received cards get their colour back (with a
#                shine sweep), the icon pops, then they swap sides on two arcs (given: down and
#                right, received: up and left). Each received card lands with a warm flash,
#                twinkles and a little bounce, then "Trade complete!" pops up
#   close()      fades the whole screen out and frees it
# A click (or Space / Enter) skips whatever is animating; reduce motion skips the motion.
# The cards cast the match board's soft shadows (CardShadow), lifted while they fly.
# The particle textures are Match_Flair's, so the look matches the match board.
#
# setup(give, receive): each an Array of {"id", "count", "name", "owned", "texture"},
# total copies 1-4 a side.

signal finished_swap

const MatchFlair := preload("res://Scripts/Main_Match_Gameplay_Scripts/Match_Flair.gd")

# ---- TWEAKABLE ---------------------------------------------------------------
## Card size by how many copies sit on one side (1-4), at 1920x1080.
const CARD_SIZES := {1: Vector2(310, 432), 2: Vector2(290, 404), 3: Vector2(270, 376), 4: Vector2(250, 348)}
## Horizontal centre of each side as a fraction of the screen width.
const SIDE_X := {"give": 0.255, "receive": 0.745}
## Vertical centre of the cards, and where the header / info rows sit (1080-high design px).
const CARDS_Y := 400.0
const HEADER_Y := 120.0
const INFO_Y := 640.0
## Fan layouts: [x offset as a fraction of card width, y offset as a fraction of card height, degrees].
const FAN := {
	1: [[0.0, 0.0, 0.0]],
	2: [[-0.30, 0.0, -6.0], [0.30, 0.0, 6.0]],
	3: [[-0.46, 0.05, -10.0], [0.46, 0.05, 10.0], [0.0, 0.0, 0.0]],   # the centre card drawn last, on top
	4: [[-0.54, 0.08, -14.0], [-0.18, 0.01, -4.5], [0.18, 0.01, 4.5], [0.54, 0.08, 14.0]],
}
const BACKDROP_ALPHA := 0.8
const OPEN_FADE_TIME := 0.25
## Each card floats up this far while it fades in, over CARD_IN_TIME, CARD_STAGGER after the last.
const CARD_RISE_PX := 70.0
const CARD_IN_TIME := 0.45
const CARD_STAGGER := 0.2
## While the player decides, every card drifts up and down this far, once per IDLE_FLOAT_TIME
## seconds, each a little out of step with its neighbour.
const IDLE_FLOAT_PX := 4.0
const IDLE_FLOAT_TIME := 2.6
## A soft pool of light under each side, in that side's colour (red give / green get).
const SIDE_GLOW_SIZE := Vector2(860, 640)
const SIDE_GLOW_ALPHA := 0.18
## YES: the recolour (with a shine across the cards you get), then the arc swap (per card,
## CARD_SWAP_STAGGER apart), the landings, then "Trade complete!" for DONE_HOLD seconds.
const RECOLOUR_TIME := 0.45
const SHINE_TIME := 0.5
const SHINE_ALPHA := 0.55
const SWAP_TIME := 0.95
const CARD_SWAP_STAGGER := 0.07
## The arc: how far it bows out (fraction of the distance travelled), where its two curve
## handles sit along the way (0.25 = round and even), how much a card grows at the top of its
## flight, how much it leans into the turn (fraction of the path angle), and how high its
## shadow lifts (1 = a normal match flight).
const ARC_BOW := 0.30
const ARC_HANDLE := 0.22
const ARC_LIFT_SCALE := 0.06
const ARC_BANK := 0.35
const ARC_SHADOW_LIFT := 1.4
## However far a card travels, its arc never takes it closer than this to the top/bottom edge.
const ARC_EDGE_MARGIN := 30.0
## A received card landing: a warm flash in its own shape, a few twinkles, a little bounce.
const LAND_FLASH_ALPHA := 0.5
const LAND_FLASH_TIME := 0.5
const LAND_FLASH_COLOUR := Color(1.0, 0.93, 0.75)
const LAND_STARS := 14
const LAND_BOUNCE := 0.045
const LAND_BOUNCE_TIME := 0.28
## The icon when the swap starts: how much it pops, and its ring pulse.
const ICON_POP := 0.16
const ICON_POP_TIME := 0.32
const ICON_RING_TIME := 0.6
const DONE_TEXT := "Trade complete!"
const DONE_GAP := 58.0              # from the icon's bottom edge to the chip's middle
const DONE_POP_TIME := 0.3
const DONE_HOLD := 0.85
const CLOSE_TIME := 0.35
## Swap icon: size and spin speed (degrees per second); spins faster during the swap.
const ICON_SIZE := 150.0
const ICON_SPIN := 70.0
const ICON_SPIN_SWAP := 420.0
## Looks. GREY_* = the card you would get; MISSING_* = a copy you'd give but don't own.
const GREY_BRIGHTNESS := 0.42
const GIVEN_BRIGHTNESS := 0.57      # your cards once they're handed over
const MISSING_BRIGHTNESS := 0.55
const MISSING_TINT_AMOUNT := 0.38
## Colours come from the live UI theme (UITheme.col), so the screen follows the colour theme:
## YOU GIVE / short counts = "danger" (the No button's red), YOU GET / enough = "good" (Yes green),
## the swap arrows = "accent" + "accent_2", plates = the chip colours, a missing copy = danger wash.
const HEADER_FONT_PX := 30
const NAME_FONT_PX := 24
const DETAIL_FONT_PX := 21
## The per-card info: up to this many blocks side by side, then a second row.
const INFO_COLUMNS := 2
# -----------------------------------------------------------------------------

const GREY_SHADER := """
shader_type canvas_item;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float brightness = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 c = COLOR;   // already the card art x modulate in Godot 4 - don't sample it again
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb = mix(c.rgb, vec3(l), grey) * brightness;
	rgb = mix(rgb, rgb * tint.rgb * 1.6, tint_amount);
	COLOR = vec4(rgb, c.a);
}
"""
static var _shader: Shader = null

var _give: Array = []
var _receive: Array = []
var _cards: Array = []          # {rect, side, slot}
var _info: Array = []           # headers, info rows, glows (faded out during the swap)
var _icon: SwapIcon = null
var _spin_speed := ICON_SPIN
var _tweens: Array = []
var _skip := false
var _busy := false
var _opening := false           # the fly-in (a click skips it but still reaches the buttons)
var _idle := false              # waiting for YES / NO: the cards drift
var _idle_t := 0.0
var _landed_sound := false


func setup(give: Array, receive: Array) -> void:
	_give = give
	_receive = receive
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = GREY_SHADER

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, BACKDROP_ALPHA)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	for side in ["give", "receive"]:
		_add_glow(side)

	_icon = SwapIcon.new()
	_icon.size = Vector2(ICON_SIZE, ICON_SIZE)
	_icon.pivot_offset = _icon.size / 2.0
	_icon.position = Vector2(_sw() / 2.0, _y(CARDS_Y)) - _icon.size / 2.0
	add_child(_icon)

	_build_side("give")
	_build_side("receive")


func _sw() -> float:
	return UIKit.screen_w()

## A 1080-high design y, centred into a taller canvas.
func _y(design_y: float) -> float:
	return design_y + UIKit.screen_extra().y / 2.0

func _side_x(side: String) -> float:
	return _sw() * float(SIDE_X[side])


func _reduce_motion() -> bool:
	return GameState.is_motion_reduced()


func _copies(list: Array) -> int:
	var n := 0
	for e in list:
		n += int(e.get("count", 1))
	return clampi(n, 1, 4)


## Where slot `i` of `n` cards sits on `side`: {pos (top-left), rot (degrees), size}.
func _slot(side: String, i: int, n: int) -> Dictionary:
	var card_size: Vector2 = CARD_SIZES[n]
	var fan: Array = FAN[n][i]
	var centre := Vector2(_side_x(side), _y(CARDS_Y))
	centre += Vector2(float(fan[0]) * card_size.x, float(fan[1]) * card_size.y)
	return {"pos": centre - card_size / 2.0, "rot": float(fan[2]), "size": card_size}


## The soft coloured light under one side's fan.
func _add_glow(side: String) -> void:
	var glow := TextureRect.new()
	glow.texture = MatchFlair._dot()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.size = SIDE_GLOW_SIZE
	glow.position = Vector2(_side_x(side), _y(CARDS_Y)) - SIDE_GLOW_SIZE / 2.0
	# self_modulate carries the colour, so modulate.a fades it 0..1 like the other info nodes.
	glow.self_modulate = UITheme.col_a("danger" if side == "give" else "good", SIDE_GLOW_ALPHA)
	add_child(glow)
	_info.append(glow)


func _build_side(side: String) -> void:
	var list: Array = _give if side == "give" else _receive
	var n := _copies(list)
	var i := 0
	for e in list:
		var owned := int(e.get("owned", 0))
		for copy in int(e.get("count", 1)):
			if i >= n:
				break
			var slot := _slot(side, i, n)
			var rect := TextureRect.new()
			rect.texture = e.get("texture")
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_SCALE
			rect.size = slot["size"]
			rect.pivot_offset = rect.size / 2.0
			rect.position = slot["pos"]
			rect.rotation_degrees = slot["rot"]
			rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mat := ShaderMaterial.new()
			mat.shader = _shader
			if side == "receive":
				_set_look(mat, 1.0, GREY_BRIGHTNESS, 0.0)
			elif copy >= owned:
				# A copy the player does not have: greyed with a pale red wash, unlike the
				# plain dark grey of the card they would get.
				_set_look(mat, 1.0, MISSING_BRIGHTNESS, MISSING_TINT_AMOUNT)
			else:
				_set_look(mat, 0.0, 1.0, 0.0)
			mat.set_shader_parameter("tint", UITheme.col("danger"))
			rect.material = mat
			add_child(rect)
			CardShadow.attach(rect)
			_cards.append({"rect": rect, "side": side, "slot": slot})
			i += 1

	var head := _chip(("You give" if side == "give" else "You get") + ("  ·  %d cards" % n if n > 1 else ""),
			"danger" if side == "give" else "good")
	_info.append(_place_centred(head, Vector2(_side_x(side), _y(HEADER_Y)), Vector2(700, 70)))

	# One block per card: friendly name, then Needed / Owned (give) or You get / Owned (receive).
	# Two to a row, so four long names never run into the swap icon.
	var grid := GridContainer.new()
	grid.columns = mini(list.size(), INFO_COLUMNS)
	grid.add_theme_constant_override("h_separation", 46)
	grid.add_theme_constant_override("v_separation", 12)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := UITheme.col("chip_fg")
	for e in list:
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation", 0)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var need := int(e.get("count", 1))
		var owned := int(e.get("owned", 0))
		block.add_child(_line(str(e.get("name", "")), UITheme.col("field_fg"), NAME_FONT_PX))
		if side == "give":
			block.add_child(_line("Needed %d" % need, dim, DETAIL_FONT_PX))
			block.add_child(_line("Owned %d" % owned, UITheme.col("good" if owned >= need else "danger"), DETAIL_FONT_PX))
		else:
			block.add_child(_line("You get %d" % need, dim, DETAIL_FONT_PX))
			block.add_child(_line("Owned %d" % owned, dim, DETAIL_FONT_PX))
		grid.add_child(block)
	# A centring row whose top sits on INFO_Y (a CenterContainer would centre it vertically too).
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size = Vector2(860, 0)
	row.position = Vector2(_side_x(side) - 430.0, _y(INFO_Y))
	row.add_child(grid)
	add_child(row)
	_info.append(row)


func _set_look(mat: ShaderMaterial, grey: float, brightness: float, tint_amount: float) -> void:
	mat.set_shader_parameter("grey", grey)
	mat.set_shader_parameter("brightness", brightness)
	mat.set_shader_parameter("tint_amount", tint_amount)


## The game's chip plate with a title in `colour_key`, bordered in the same colour.
func _chip(text: String, colour_key: String) -> PanelContainer:
	var chip := UIKit.make_chip(text, "on_field")
	var label: Label = chip.get_child(0)
	UIKit.set_label(label, "title", label.text, "field_fg", HEADER_FONT_PX)
	label.add_theme_color_override("font_color", UITheme.col(colour_key))
	var sb: StyleBoxFlat = chip.get_theme_stylebox("panel").duplicate()
	sb.border_color = UITheme.col_a(colour_key, 0.55)
	sb.content_margin_left += 14
	sb.content_margin_right += 14
	chip.add_theme_stylebox_override("panel", sb)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return chip


## `node` centred on `at` inside a box of `box_size`. Returns the box.
func _place_centred(node: Control, at: Vector2, box_size: Vector2) -> Control:
	var box := CenterContainer.new()
	box.size = box_size
	box.position = at - box_size / 2.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(node)
	add_child(box)
	return box


func _line(text: String, colour: Color, px: int) -> Label:
	var l := Label.new()
	UIKit.set_label(l, "body", text, "field_fg", px)
	l.add_theme_color_override("font_color", colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _process(delta: float) -> void:
	if _reduce_motion():
		return
	if _icon != null:
		_icon.rotation_degrees -= _spin_speed * delta
	if _idle:
		_idle_t += delta
		for i in _cards.size():
			var c: Dictionary = _cards[i]
			var phase: float = TAU * _idle_t / IDLE_FLOAT_TIME + float(i) * 0.9
			c["rect"].position = c["slot"]["pos"] + Vector2(0.0, sin(phase) * IDLE_FLOAT_PX)


# ---- open -------------------------------------------------------------------

func open() -> void:
	modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 1.0, 0.0 if _reduce_motion() else OPEN_FADE_TIME)
	if _reduce_motion():
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_card_draw_sound, 1.08)
	_busy = true
	_opening = true
	var last: Tween = null
	for i in _cards.size():
		var rect: TextureRect = _cards[i]["rect"]
		var home: Vector2 = rect.position
		rect.position = home + Vector2(0, CARD_RISE_PX)
		rect.modulate.a = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(rect, "position", home, CARD_IN_TIME).set_delay(i * CARD_STAGGER) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(rect, "modulate:a", 1.0, CARD_IN_TIME * 0.8).set_delay(i * CARD_STAGGER)
		_tweens.append(tw)
		last = tw
	for node in _info:
		node.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(node, "modulate:a", 1.0, CARD_IN_TIME).set_delay(0.1)
		_tweens.append(tw2)
	if last != null:
		await last.finished
	_tweens.clear()
	_busy = false
	_opening = false
	_skip = false
	_idle_t = 0.0
	_idle = true


# ---- swap -------------------------------------------------------------------

## After YES. Awaitable; also emits finished_swap.
func play_swap() -> void:
	_kill_tweens()
	_idle = false
	_opening = false
	# YES pressed before the cards finished floating in: put them straight in place first.
	modulate.a = 1.0
	for c in _cards:
		c["rect"].position = c["slot"]["pos"]
		c["rect"].modulate.a = 1.0
	for node in _info:
		node.modulate.a = 1.0
	_skip = false
	_busy = true
	_landed_sound = false
	_spin_speed = ICON_SPIN_SWAP
	var targets := _targets()

	if _reduce_motion():
		_snap_to(targets)
		_land_sound()
		_show_done()
		await get_tree().create_timer(DONE_HOLD).timeout
	else:
		# 1. Recolour: your cards go grey, theirs get their colour back with a shine across them.
		_icon_pop()
		var tw := create_tween().set_parallel(true)
		for c in _cards:
			var mat: ShaderMaterial = c["rect"].material
			var give := str(c["side"]) == "give"
			# set_shader_parameter, not tween_property: a runtime-built shader's uniforms are not
			# tweenable properties ("shader_parameter/x does not exist").
			var g0 := float(mat.get_shader_parameter("grey"))
			var b0 := float(mat.get_shader_parameter("brightness"))
			var t0 := float(mat.get_shader_parameter("tint_amount"))
			var g1 := 1.0 if give else 0.0
			var b1 := GIVEN_BRIGHTNESS if give else 1.0
			tw.tween_method(func(k: float): _set_look(mat, lerpf(g0, g1, k), lerpf(b0, b1, k), lerpf(t0, 0.0, k)),
				0.0, 1.0, RECOLOUR_TIME)
			if not give:
				_shine(c["rect"])
		for node in _info:
			tw.tween_property(node, "modulate:a", 0.0, RECOLOUR_TIME)
		_tweens.append(tw)
		await tw.finished
		# 2. The arcs. Given cards dip down on their way right, received ones rise up on their way left.
		if not _skip:
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_card_draw_sound, 0.92)
		var last: Tween = null
		for i in _cards.size():
			if _skip:
				break
			last = _fly(_cards[i], targets[i], i * CARD_SWAP_STAGGER)
		if last != null and not _skip:
			await last.finished
		if not _skip:   # the last card's flash and bounce play out
			await get_tree().create_timer(maxf(LAND_FLASH_TIME, LAND_BOUNCE_TIME)).timeout
		_snap_to(targets)
		_land_sound()
		# 3. Done.
		_show_done()
		if not _skip:
			await get_tree().create_timer(DONE_HOLD).timeout
	_spin_speed = ICON_SPIN
	_busy = false
	finished_swap.emit()


## Where every card ends: received cards in the left (your) fan, given ones in the right.
func _targets() -> Array:
	var n_give := _copies(_give)
	var n_get := _copies(_receive)
	var targets: Array = []
	var gi := 0
	var ri := 0
	for c in _cards:
		if c["side"] == "give":
			targets.append(_slot("receive", gi, n_give))
			gi += 1
		else:
			targets.append(_slot("give", ri, n_get))
			ri += 1
	return targets


## One card's arc to `to`, starting after `delay`. Returns its tween.
func _fly(c: Dictionary, to: Dictionary, delay: float) -> Tween:
	var rect: TextureRect = c["rect"]
	var receiving := str(c["side"]) == "receive"
	var shadow := CardShadow.on(rect)
	# Worked in card CENTRES so the size change between fans (1 card is bigger than 4)
	# grows/shrinks smoothly around the middle instead of jumping at the end.
	var size0: Vector2 = rect.size
	var size1: Vector2 = to["size"]
	var p0: Vector2 = rect.position + size0 / 2.0
	var p3: Vector2 = to["pos"] + size1 / 2.0
	var rot0: float = rect.rotation_degrees
	var rot1: float = float(to["rot"])
	# A cubic Bezier: both handles pushed off the straight line on the same side (given
	# cards swing low, received ones swing high), so the path leaves and lands at an angle
	# and is round in the middle - a proper arc, not a bounce.
	var dir: Vector2 = p3 - p0
	# A Bezier with both handles bowed by b peaks 0.75 b off the line: cap b so the card (grown
	# at the top of its flight) stays on screen.
	var half_h: float = maxf(size0.y, size1.y) * 0.5 * (1.0 + ARC_LIFT_SCALE)
	var room: float = (minf(p0.y, p3.y) - half_h - ARC_EDGE_MARGIN) if receiving 			else (size.y - maxf(p0.y, p3.y) - half_h - ARC_EDGE_MARGIN)
	var bow_px: float = clampf(minf(ARC_BOW * dir.length(), room / 0.75), 0.0, INF)
	var bow := Vector2(0, (-1.0 if receiving else 1.0) * bow_px)
	var p1: Vector2 = p0 + dir * ARC_HANDLE + bow
	var p2: Vector2 = p3 - dir * ARC_HANDLE + bow
	rect.z_index = 2 if receiving else 1
	var arc := create_tween()
	arc.tween_method(func(e: float):
		var u := 1.0 - e
		var centre: Vector2 = u * u * u * p0 + 3.0 * u * u * e * p1 + 3.0 * u * e * e * p2 + e * e * e * p3
		var tangent: Vector2 = 3.0 * u * u * (p1 - p0) + 6.0 * u * e * (p2 - p1) + 3.0 * e * e * (p3 - p2)
		var lift := sin(PI * e)
		rect.size = size0.lerp(size1, e)
		rect.pivot_offset = rect.size / 2.0
		rect.position = centre - rect.size / 2.0
		rect.scale = Vector2.ONE * (1.0 + ARC_LIFT_SCALE * lift)
		# Banks into the turn (leans along the path), then settles to its fan angle.
		var heading: Vector2 = tangent if tangent.x >= 0.0 else -tangent   # -90..90 either way
		rect.rotation_degrees = lerpf(rot0, rot1, e) + rad_to_deg(heading.angle()) * ARC_BANK * lift
		if shadow != null:
			shadow.lift = ARC_SHADOW_LIFT * lift,
		0.0, 1.0, SWAP_TIME).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if receiving:
		arc.tween_callback(_land.bind(rect))
	_tweens.append(arc)
	return arc


## A received card arriving in your fan: warm flash, twinkles, a little bounce, the gift sound.
func _land(rect: TextureRect) -> void:
	if _skip:
		return
	_land_sound()
	var flash := TextureRect.new()
	flash.texture = rect.texture
	flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flash.stretch_mode = TextureRect.STRETCH_SCALE
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.material = _additive()
	flash.modulate = Color(LAND_FLASH_COLOUR, LAND_FLASH_ALPHA)
	rect.add_child(flash)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(flash, "modulate:a", 0.0, LAND_FLASH_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(rect, "scale", Vector2.ONE * (1.0 + LAND_BOUNCE), LAND_BOUNCE_TIME * 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(rect, "scale", Vector2.ONE, LAND_BOUNCE_TIME * 0.65) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(flash.queue_free)
	_tweens.append(tw)

	var stars := CPUParticles2D.new()
	stars.one_shot = true
	stars.texture = MatchFlair._star()
	stars.material = _additive()
	stars.local_coords = false
	stars.amount = LAND_STARS
	stars.lifetime = 0.7
	stars.explosiveness = 0.75
	# Round the card's edge, bursting outwards, so they twinkle against the dark and not the art.
	stars.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	stars.emission_rect_extents = rect.size * 0.5
	stars.direction = Vector2(0, -1)
	stars.spread = 180.0
	stars.gravity = Vector2(0, -20.0)
	stars.initial_velocity_min = 60.0
	stars.initial_velocity_max = 140.0
	stars.damping_min = 90.0
	stars.damping_max = 160.0
	stars.angular_velocity_min = -120.0
	stars.angular_velocity_max = 120.0
	stars.scale_amount_min = 0.45
	stars.scale_amount_max = 0.95
	stars.scale_amount_curve = MatchFlair._curve_twinkle()
	stars.color_ramp = MatchFlair._ramp(Color.WHITE, LAND_FLASH_COLOUR, Color(LAND_FLASH_COLOUR, 0.0))
	stars.z_index = 3
	add_child(stars)
	stars.global_position = rect.get_global_rect().get_center()
	stars.emitting = true
	stars.finished.connect(stars.queue_free)


func _land_sound() -> void:
	if _landed_sound:
		return
	_landed_sound = true
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gift_received)


## A soft shine sweeping across a card face, clipped to the card.
func _shine(rect: TextureRect) -> void:
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.add_child(clip)
	var g := TextureRect.new()
	g.texture = MatchFlair._glint_tex()
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.material = _additive()
	var w: float = rect.size.x * 0.4
	var h: float = rect.size.y * 1.6
	g.size = Vector2(w, h)
	g.pivot_offset = g.size * 0.5
	g.rotation = deg_to_rad(22.0)
	g.modulate = Color(1, 1, 1, SHINE_ALPHA)
	g.position = Vector2(-w * 1.6, rect.size.y * 0.5 - h * 0.5)
	clip.add_child(g)
	var tw := create_tween()
	tw.tween_property(g, "position:x", rect.size.x + w * 0.6, SHINE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(clip.queue_free)
	_tweens.append(tw)


## The swap icon pops and sends out a ring as the swap starts.
func _icon_pop() -> void:
	var pop := create_tween()
	pop.tween_property(_icon, "scale", Vector2.ONE * (1.0 + ICON_POP), ICON_POP_TIME * 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	pop.tween_property(_icon, "scale", Vector2.ONE, ICON_POP_TIME * 0.6) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pulse := create_tween()
	pulse.tween_property(_icon, "ring", 1.0, ICON_RING_TIME).from(0.0) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tweens.append_array([pop, pulse])


## "Trade complete!" pops up under the icon.
func _show_done() -> void:
	var chip := _chip(DONE_TEXT, "good")
	var box := _place_centred(chip, Vector2(_sw() / 2.0, _y(CARDS_Y) + ICON_SIZE / 2.0 + DONE_GAP), Vector2(600, 80))
	if _reduce_motion() or _skip:
		return
	box.modulate.a = 0.0
	await get_tree().process_frame   # the chip's size settles first, so it pops from its middle
	if not is_instance_valid(chip):
		return
	chip.pivot_offset = chip.size / 2.0
	chip.scale = Vector2.ONE * 0.6
	box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(box, "modulate:a", 1.0, DONE_POP_TIME * 0.6)
	tw.tween_property(chip, "scale", Vector2.ONE, DONE_POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _snap_to(targets: Array) -> void:
	_kill_tweens()
	for i in _cards.size():
		var c: Dictionary = _cards[i]
		var rect: TextureRect = c["rect"]
		var to: Dictionary = targets[i]
		rect.size = to["size"]
		rect.scale = Vector2.ONE
		rect.pivot_offset = rect.size / 2.0
		rect.position = to["pos"]
		rect.rotation_degrees = float(to["rot"])
		var give := str(c["side"]) == "give"
		_set_look(rect.material, 1.0 if give else 0.0, GIVEN_BRIGHTNESS if give else 1.0, 0.0)
		var shadow := CardShadow.on(rect)
		if shadow != null:
			shadow.lift = 0.0
		# Any shine / landing flash still running.
		for child in rect.get_children():
			if not child is CardShadow:
				child.queue_free()
	for node in _info:
		node.modulate.a = 0.0
	if _icon != null:
		_icon.scale = Vector2.ONE
		_icon.ring = 0.0


static var _add_mat: CanvasItemMaterial = null
static func _additive() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


## Fades the screen out and frees it. Awaitable.
func close() -> void:
	_kill_tweens()
	_idle = false
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12 if _reduce_motion() or _skip else CLOSE_TIME)
	await tw.finished
	queue_free()


func _kill_tweens() -> void:
	for tw in _tweens:
		if tw is Tween and tw.is_valid():
			tw.kill()
	_tweens.clear()


## A click / Space / Enter while something animates skips to its end. During the fly-in a
## mouse click still reaches the Yes / No buttons (a key is kept, so Space can't trade by accident).
func _input(event: InputEvent) -> void:
	if not _busy:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var key: bool = event is InputEventKey and event.pressed and not event.is_echo() \
			and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	if not (click or key):
		return
	if key or not _opening:
		get_viewport().set_input_as_handled()
	_skip = true
	for tw in _tweens:
		if tw is Tween and tw.is_valid():
			tw.custom_step(60.0)


# ---- the swap icon ------------------------------------------------------------

## Two curved arrows chasing each other round a circle (drawn, so it stays crisp at any size).
## On the game's chip plate, in the theme's two accent colours. `ring` (0..1) is a pulse that
## grows out from the plate and fades.
class SwapIcon extends Control:
	var ring := 0.0:
		set(v):
			ring = v
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x * 0.33
		var w := size.x * 0.075
		if ring > 0.0 and ring < 1.0:
			var rr: float = size.x * (0.5 + 0.45 * ring)
			draw_arc(c, rr, 0.0, TAU, 64, UITheme.col_a("accent", 0.6 * (1.0 - ring)), 3.0 + 3.0 * (1.0 - ring), true)
		# plate: the chip fill with the chip's hairline edge
		draw_circle(c, size.x * 0.5, UITheme.col("chip_bg"))
		draw_arc(c, size.x * 0.5 - 1.0, 0.0, TAU, 64, UITheme.col("chip_line"), 2.0, true)
		for k in 2:
			var start := PI * k + 0.25
			var end := start + PI - 0.75
			var col := UITheme.col("accent" if k == 0 else "accent_2")
			draw_arc(c, r, start, end, 40, col, w, true)
			# arrowhead at the end of the arc, pointing along it
			var tip_ang := end + 0.32
			var tip := c + Vector2(cos(tip_ang), sin(tip_ang)) * r
			var base := c + Vector2(cos(end), sin(end)) * r
			var radial := Vector2(cos(end), sin(end))
			var head := PackedVector2Array([tip, base + radial * w * 1.5, base - radial * w * 1.5])
			draw_colored_polygon(head, col)

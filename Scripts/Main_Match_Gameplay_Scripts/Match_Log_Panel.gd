class_name MatchLogPanel
extends Control

# ============================================================
# MATCH LOG PANEL — the Caps Lock message history
# ============================================================
# Every message the match has shown this round, in one scrollable panel.
#
# The design idea is that the message box GROWS UPWARD into its own history:
# this panel uses the same shader, the same side margins and the same bottom
# edge as the in-match DynamicMessageBox, so the newest entry lands almost
# exactly where the box you were just reading sat.
#
#   ┌─────────────────────────────────────────────────────────┐  <- panel top
#   │  (MISTY)  (TURN 6)                    CAPS LOCK to close│  <- header pills
#   │ ─────────────────────────────────────────────────────── │
#   │   ── TURN 4 · YOU ────────────────────────────────────  │  <- turn divider
#   │     You attached Water Energy to Staryu.                │
#   │     Staryu used Slap! 20 damage.                        │
#   │   ── TURN 5 · MISTY ──────────────────────────────────  │
#   │   ▌ Misty played Bill.                                  │  <- stripe = their turn
#   │   ▌ Starmie used Star Freeze! 20 damage.                │
#   │   ── TURN 6 · YOU ────────────────────────────────────  │
#   │     You drew a card.                                    │  <- newest, at the bottom
#   └─────────────────────────────────────────────────────────┘  <- 1068, same as the box
#
# ── THE THREE DELIBERATE DEPARTURES FROM THE LIVE BOX ────────
# 1. Text is LEFT aligned. show_message() centres its one short line, which is
#    right for one line and wrong for forty — a column of ragged centred lines
#    is genuinely hard to scan.
# 2. The font drops from the match's 40 to MATCH_LOG_FONT_SIZE. Kenney is a
#    display face; a screen of it at 40 is unreadable.
# 3. Only the OPPONENT's turn gets a colour stripe. Striping both sides would
#    be decoration — when you scroll back you are looking for what THEY did.
#
# ── WHY THERE IS NO CHIP ROW ─────────────────────────────────
# DynamicMessageBox's chips are laid out by a private _rebuild_chips() pinned to
# its own panel geometry, and chips are designed to perch on top of a SHORT box
# at the screen bottom — floating them above a full-height panel looks wrong.
#
# ── SCROLLING IS DRIVEN BY HAND, NOT BY THE ScrollContainer ──
# The match's _input() swallows everything while the log is open, and _input()
# runs BEFORE GUI input — so a consumed wheel event never reaches the
# ScrollContainer. handle_scroll_input() therefore moves scroll_vertical
# itself.
# ============================================================

const SHADER_PATH := "res://Scripts/Shaders/Rounded_Message_Panel.gdshader"
const FONT_PATH   := "res://UI_Themes/Baloo2-Medium.ttf"

# Reference screen, same space every offset below is written in.
const SCREEN_W : float = 1920.0
const SCREEN_H : float = 1080.0


# Panel geometry.
const PANEL_MARGIN_X : float = 46.0
const TUTORIAL_ROW_ALPHA : float = 0.22
const TUTORIAL_STRIPE_W  : int   = 8
const PANEL_BOTTOM_Y : float = 1034.0
# DERIVED, not a free number: the panel is inset from the top of the screen by
# exactly as much as it is from the bottom, so the gap reads the same above and
# below. Move the bottom edge and the top follows on its own — do not replace this
# with a literal.
const PANEL_TOP_Y    : float = SCREEN_H - PANEL_BOTTOM_Y
const PANEL_CORNER_R : float = 18.0
const PANEL_EDGE_SOLID : Vector2 = Vector2(26.0, 2.0)
const PANEL_EDGE_FADE  : Vector2 = Vector2(12.0, 4.0)

# Inside the panel: how far the content sits in from the panel edge.
const CONTENT_PAD_X : float = 48.0
const CONTENT_PAD_T : float = 18.0
const CONTENT_PAD_B : float = 22.0

# Backdrop dim over the board.
const BACKDROP_ALPHA : float = 0.55

# Header
const HEADER_H          : float = 54.0
const HEADER_PILL_H     : float = 44.0
const HEADER_PILL_PAD_X : float = 20.0
const HEADER_PILL_GAP   : float = 10.0
const HEADER_FONT_SIZE  : int   = 24
const HEADER_HINT_SIZE  : int   = 19
const HEADER_RULE_H     : float = 2.0
const HEADER_ICON_H     : float = 38.0
const HEADER_ICON_GAP   : float = 10.0
const HEADER_RULE_GAP   : float = 12.0
# Pill labels are black like the message box's chips, but the dark themes would
# swallow them — same threshold and same flip to white.
const PILL_TEXT_LIGHT_THRESHOLD : float = 0.55

# Entries
const ROW_FONT_SIZE   : int   = 22
const ROW_LINE_SPACING: int   = 6
const ROW_PAD_X       : float = 14.0
const ROW_PAD_Y       : float = 5.0
const ROW_SEPARATION  : int   = 2
const ROW_STRIPE_W    : int   = 5      # left border on opponent-turn rows
const ROW_TINT_ALPHA  : float = 0.045  # alternating row wash, helps track wrapped lines

# Turn dividers
const DIVIDER_FONT_SIZE : int   = 19
const DIVIDER_RULE_H    : float = 2.0
const DIVIDER_TOP_GAP   : int   = 16   # space above a divider
const DIVIDER_BOTTOM_GAP: int   = 6    # space below it

# Scrolling.
const SCROLL_STEP     : int   = 90
const PAGE_FRACTION   : float = 0.85
const PAD_SCROLL_SPEED : float = 1400.0
const PAD_STICK_DEADZONE : float = 0.35
var _pad_scroll_carry: float = 0.0
var _pad_scroll_logged: bool = false

# ══════════════════════════════════════════════════════════════════════════

var _theme_key: String = MessageBoxTheme.DEFAULT_THEME
var _opponent_label: String = "Opponent"

var _panel: ColorRect = null
var _header: Control = null
var _scroller: ScrollContainer = null
var _rows: VBoxContainer = null

var _font: Font = null
var _font_bold: FontVariation = null


# ============================================================
# CONSTRUCTION
# ============================================================
# theme_key       — the opponent's `message_colour`, so the log wears the same
#                   colour as the message box and the outro screen.
# opponent_label  — shown on a header pill and on every one of their turn
#                   dividers. Falls back to "OPPONENT" when empty.
func configure(theme_key: String, opponent_label: String) -> void:
	_theme_key = theme_key if MessageBoxTheme.has_theme(theme_key) else MessageBoxTheme.DEFAULT_THEME
	_opponent_label = opponent_label.strip_edges()
	if _opponent_label == "":
		_opponent_label = "Opponent"

	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter  = Control.MOUSE_FILTER_IGNORE

	_font = load(FONT_PATH)
	_font_bold = FontVariation.new()
	_font_bold.base_font = _font
	_font_bold.variation_embolden = 1.0

	# ── Backdrop ─────────────────────────────────────────────
	var backdrop := ColorRect.new()
	backdrop.color = Color(0, 0, 0, BACKDROP_ALPHA)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# ── Panel ────────────────────────────────────────────────
	_panel = _make_shader_rect()
	_panel.anchor_right  = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left   = PANEL_MARGIN_X
	_panel.offset_top    = PANEL_TOP_Y
	_panel.offset_right  = -PANEL_MARGIN_X
	_panel.offset_bottom = -PANEL_TOP_Y
	var edge := MessageBoxTheme.panel_edge_color(_theme_key)
	add_child(_panel)
	_apply_shader(_panel, edge, edge, _panel_fill(),
				  PANEL_CORNER_R, PANEL_EDGE_SOLID, PANEL_EDGE_FADE)
	# Before the first layout pass the anchored size is not known yet.
	(_panel.material as ShaderMaterial).set_shader_parameter("rect_size",
		UIKit.screen_size() - Vector2(PANEL_MARGIN_X, PANEL_TOP_Y) * 2.0)
	# The shader draws its rounded edge from rect_size - keep it in step with the anchored size.
	_panel.resized.connect(func() -> void:
		if _panel.material is ShaderMaterial:
			(_panel.material as ShaderMaterial).set_shader_parameter("rect_size", _panel.size))

	var content_l := PANEL_MARGIN_X + CONTENT_PAD_X
	var content_r := UIKit.screen_w() - PANEL_MARGIN_X - CONTENT_PAD_X

	# ── Header ───────────────────────────────────────────────
	_header = Control.new()
	_header.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	_header.anchor_right  = 1.0
	_header.offset_left   = content_l
	_header.offset_top    = PANEL_TOP_Y + CONTENT_PAD_T
	_header.offset_right  = -content_l
	_header.offset_bottom = PANEL_TOP_Y + CONTENT_PAD_T + HEADER_H
	add_child(_header)
	_build_header(content_r - content_l)

	# ── Scrolling list ───────────────────────────────────────
	var list_top := PANEL_TOP_Y + CONTENT_PAD_T + HEADER_H + HEADER_RULE_GAP

	_scroller = ScrollContainer.new()
	_scroller.anchor_right  = 1.0
	_scroller.anchor_bottom = 1.0
	_scroller.offset_left   = content_l
	_scroller.offset_top    = list_top
	_scroller.offset_right  = -content_l
	_scroller.offset_bottom = -(PANEL_TOP_Y + CONTENT_PAD_B)
	_scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The wheel is driven by hand (see the header note), so the container never
	# needs to be hovered — and it must not eat clicks meant for the match.
	_scroller.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scroller)

	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", ROW_SEPARATION)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroller.add_child(_rows)


# The two header pills plus the hint text and the rule under them.
func _build_header(header_w: float) -> void:
	var x := 0.0
	# The sprite name is carried in GameState.last_battled_opponent_entry, written
	# when the battle starts.
	x = _add_header_pill(_opponent_label, 0, x, _opponent_sprite_name())
	_add_header_pill("MATCH LOG", 1, x)

	# Right-aligned hint.
	var hint := Label.new()
	# The pad's own name for its log button (View / Create) when the player is on a pad.
	hint.text = "CAPS LOCK to close"
	if InputDevice.using_pad():
		var diagram: GDScript = load("res://Scripts/Menu_Scripts/Controller_Diagram.gd")
		hint.text = "%s to close" % String(diagram.button_name("view", InputDevice.pad_family())).to_upper()
	hint.add_theme_font_override("font", _font)
	hint.add_theme_font_size_override("font_size", HEADER_HINT_SIZE)
	hint.add_theme_color_override("font_color", _muted_ink())
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.anchor_left   = 1.0
	hint.anchor_right  = 1.0
	hint.offset_left   = -420.0
	hint.offset_right  = 0.0
	hint.offset_top    = 0.0
	hint.offset_bottom = HEADER_PILL_H
	_header.add_child(hint)

	var rule := ColorRect.new()
	rule.color = MessageBoxTheme.chip_color(_theme_key, 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.anchor_right  = 1.0
	rule.offset_left   = 0.0
	rule.offset_right  = 0.0
	rule.offset_top    = HEADER_H - HEADER_RULE_H
	rule.offset_bottom = HEADER_H
	_header.add_child(rule)


# Draws one pill at `x` and returns the x the next pill should start at.
func _opponent_sprite_name() -> String:
	var entry = GameState.last_battled_opponent_entry
	if not (entry is Dictionary):
		return ""
	return String(entry.get("sprite", ""))


func _add_header_pill(text: String, ramp_index: int, x: float,
		sprite_name: String = "") -> float:
	var col := MessageBoxTheme.chip_color(_theme_key, ramp_index)
	var text_w := _font.get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADER_FONT_SIZE).x

	var icon_tex: Texture2D = null
	var icon_size := Vector2.ZERO
	if sprite_name != "":
		icon_tex = DynamicMessageBox.sprite_icon(sprite_name)
		if icon_tex != null:
			var t := icon_tex.get_size()
			var fit: float = HEADER_ICON_H / maxf(t.y, 1.0)
			icon_size = Vector2(t.x * fit, t.y * fit)

	var icon_slot: float = (icon_size.x + HEADER_ICON_GAP) if icon_tex != null else 0.0
	var pill_w: float = text_w + icon_slot + HEADER_PILL_PAD_X * 2.0

	var pill := _make_shader_rect()
	pill.position = Vector2(x, 0.0)
	pill.size     = Vector2(pill_w, HEADER_PILL_H)
	_apply_shader(pill, col, col, col, HEADER_PILL_H * 0.5,
				  Vector2(9999.0, 9999.0), Vector2(1.0, 1.0))
	_header.add_child(pill)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", HEADER_FONT_SIZE)
	lbl.add_theme_color_override("font_color", _pill_text_color(col))
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon_tex != null:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lbl.offset_left = x + HEADER_PILL_PAD_X + icon_slot
	else:
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.offset_left = x
	lbl.offset_right  = x + pill_w
	lbl.offset_top    = 0.0
	lbl.offset_bottom = HEADER_PILL_H
	_header.add_child(lbl)

	if icon_tex != null:
		var icon := TextureRect.new()
		icon.texture        = icon_tex
		icon.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode   = TextureRect.STRETCH_SCALE
		# NEAREST: these are pixel-art sheets and bilinear turns them to mush.
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter   = Control.MOUSE_FILTER_IGNORE
		icon.size     = icon_size
		icon.position = Vector2(x + HEADER_PILL_PAD_X,
			(HEADER_PILL_H - icon_size.y) * 0.5)
		_header.add_child(icon)

	return x + pill_w + HEADER_PILL_GAP


func _pill_text_color(col: Color) -> Color:
	# Same perceived-brightness test DynamicMessageBox uses on its chip labels.
	var brightness := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	return Color.WHITE if brightness < PILL_TEXT_LIGHT_THRESHOLD else Color.BLACK


# ============================================================
# CONTENT
# ============================================================
# entries — the match's own log array, oldest first.
#
# Rebuilt wholesale on every open rather than appended to live: a match can fire
# thousands of messages and none of that work is worth doing while the board is
# running.
# rules — this match's special rules and deck restrictions, pinned above the first turn.
func set_entries(entries: Array, rules: Array = []) -> void:
	for child in _rows.get_children():
		child.queue_free()

	if not rules.is_empty():
		_rows.add_child(_make_heading("MATCH RULES", true))
		for line in rules:
			_rows.add_child(_make_row(str(line), false, 0, "rule"))

	if entries.is_empty():
		if rules.is_empty():
			_rows.add_child(_make_empty_state())
		return

	var last_turn: int = -1
	var last_opp: bool = false
	var have_last: bool = not rules.is_empty()
	var stripe_index: int = 0

	for entry in entries:
		var turn: int = int(entry.get("turn", 0))
		var opp: bool = bool(entry.get("opp", false))

		if last_turn == -1 or turn != last_turn or opp != last_opp:
			_rows.add_child(_make_divider(turn, opp, not have_last))
			last_turn = turn
			last_opp = opp
			have_last = true
			stripe_index = 0

		_rows.add_child(_make_row(str(entry.get("text", "")), opp, stripe_index,
				str(entry.get("kind", ""))))
		stripe_index += 1


func _make_empty_state() -> Control:
	var lbl := Label.new()
	lbl.text = "No messages yet this match."
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", ROW_FONT_SIZE)
	lbl.add_theme_color_override("font_color", _muted_ink())
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


# "── TURN 4 · YOU ─────────" — the label sits left, a hairline rule fills the
# rest of the width.
func _make_divider(turn: int, opp: bool, first: bool) -> Control:
	var who: String = _opponent_label if opp else "You"
	# turn_number only increments at the PLAYER's turn start, so both sides of a round share it.
	return _make_heading("TURN %d  ·  %s" % [turn, who], first, _divider_color(opp))


func _make_heading(text: String, first: bool, colour: Color = Color(0, 0, 0, 0)) -> Control:
	if colour.a == 0.0:
		colour = UIKit.selection_colour()
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	if not first:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, DIVIDER_TOP_GAP)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(gap)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font_bold)
	lbl.add_theme_font_size_override("font_size", DIVIDER_FONT_SIZE)
	lbl.add_theme_color_override("font_color", colour)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)

	var rule_col := colour
	rule_col.a = 0.35
	var rule := ColorRect.new()
	rule.color = rule_col
	rule.custom_minimum_size = Vector2(0, DIVIDER_RULE_H)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical   = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)

	var gap_b := Control.new()
	gap_b.custom_minimum_size = Vector2(0, DIVIDER_BOTTOM_GAP)
	gap_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(gap_b)

	return wrap


# The opponent's turns are drawn in their own colour; yours in a neutral grey.
func _divider_color(opp: bool) -> Color:
	if opp:
		var own := MessageBoxTheme.chip_color(_theme_key, 0)
		return own.lightened(0.25) if _dark() else own.darkened(0.15)
	return Color(0.72, 0.72, 0.78, 1.0) if _dark() else Color(0.38, 0.38, 0.43, 1.0)


# One message.
func _make_row(text: String, opp: bool, index: int, kind: String = "") -> Control:
	var box := StyleBoxFlat.new()
	var wash := Color(1, 1, 1, ROW_TINT_ALPHA * 1.4) if _dark() else Color(0, 0, 0, ROW_TINT_ALPHA)
	box.bg_color = wash if index % 2 == 1 else Color(0, 0, 0, 0)
	# A tutorial help message: a tinted row with a thick accent stripe and a bold TUTORIAL tag,
	# so the hints stand out from the play-by-play at a glance.
	if kind == "tutorial" or kind == "rule":
		var accent: Color = UIKit.selection_colour()
		box.bg_color = Color(accent.r, accent.g, accent.b, TUTORIAL_ROW_ALPHA)
		box.border_width_left = TUTORIAL_STRIPE_W
		box.border_color = accent
		if kind == "tutorial":
			text = "[b]TUTORIAL[/b]   " + text
	box.content_margin_left   = ROW_PAD_X
	box.content_margin_right  = ROW_PAD_X
	box.content_margin_top    = ROW_PAD_Y
	box.content_margin_bottom = ROW_PAD_Y
	if kind == "tutorial" or kind == "rule":
		pass
	elif opp:
		box.border_width_left = ROW_STRIPE_W
		box.border_color = MessageBoxTheme.chip_color(_theme_key, 0)
	else:
		# Keep the same left inset on your own rows so the text column doesn't
		# jog left and right as the turn changes.
		box.content_margin_left = ROW_PAD_X + float(ROW_STRIPE_W)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := RichTextLabel.new()
	lbl.bbcode_enabled = true
	lbl.fit_content    = true
	lbl.scroll_active  = false
	lbl.autowrap_mode  = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter   = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_constant_override("line_separation", ROW_LINE_SPACING)
	lbl.add_theme_font_override("normal_font", _font)
	lbl.add_theme_font_override("bold_font",   _font_bold)
	lbl.add_theme_font_size_override("normal_font_size", ROW_FONT_SIZE)
	lbl.add_theme_font_size_override("bold_font_size",   ROW_FONT_SIZE)
	lbl.add_theme_color_override("default_color", _ink())
	lbl.text = text
	panel.add_child(lbl)

	return panel


# ============================================================
# SCROLLING
# ============================================================
# Opens on the newest entry.
func scroll_to_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_scroller):
		return
	_scroll_to_max()


# Returns true if the event was a scroll gesture and has been acted on, so the
# caller knows to consume it.
func handle_scroll_input(event: InputEvent) -> bool:
	if not is_instance_valid(_scroller):
		return false

	var page: int = int(float(_scroller.size.y) * PAGE_FRACTION)

	if event is InputEventMouseButton and event.pressed:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP:   _scroll_by(-SCROLL_STEP); return true
			MOUSE_BUTTON_WHEEL_DOWN: _scroll_by(SCROLL_STEP);  return true

	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_UP:       _scroll_by(-SCROLL_STEP); return true
			KEY_DOWN:     _scroll_by(SCROLL_STEP);  return true
			KEY_PAGEUP:   _scroll_by(-page);        return true
			KEY_PAGEDOWN: _scroll_by(page);         return true
			KEY_HOME:     _scroller.scroll_vertical = 0; return true
			KEY_END:      _scroll_to_max();         return true

	# D-pad / stick are read every frame in _process (held = keeps scrolling), so their events are only
	# claimed here; LT / RT page.
	if UIInput.page_step(event) != 0:
		_scroll_by(page * UIInput.page_step(event))
		return true
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and UIInput.is_nav_event(event):
		return true

	return false


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(_scroller):
		_pad_scroll_carry = 0.0
		return
	var v: float = 0.0
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP): v = -1.0
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN): v = 1.0
		else:
			var ax: float = Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
			if absf(ax) > PAD_STICK_DEADZONE:
				v = ax
		if v != 0.0:
			break
	if v == 0.0:
		_pad_scroll_carry = 0.0
		_pad_scroll_logged = false
		return
	_pad_scroll_carry += v * PAD_SCROLL_SPEED * delta
	var whole := int(_pad_scroll_carry)
	if whole != 0:
		_pad_scroll_carry -= whole
		_scroll_by(whole)


func _scroll_by(delta: int) -> void:
	_scroller.scroll_vertical = clampi(_scroller.scroll_vertical + delta, 0, _scroll_max())


func _scroll_to_max() -> void:
	_scroller.scroll_vertical = _scroll_max()


# A VScrollBar's max_value is the TOTAL content height, not the furthest the view
# can travel — the furthest is that minus one visible page.
func _scroll_max() -> int:
	var bar := _scroller.get_v_scroll_bar()
	if bar == null:
		return 0
	return maxi(0, int(bar.max_value - bar.page))


# ============================================================
# ============================================================
# The log follows the Options "Message box" row like the live box does: Dark = the box's deep
# fill with its light ink, Light = the white sheet with black text it always was.
const DARK_PANEL_ALPHA : float = 0.97   # a long read; nearly solid so the board does not fight the text

func _dark() -> bool:
	return not UITheme.msgbox_light()

func _panel_fill() -> Color:
	if not _dark():
		return Color.WHITE
	var c: Color = UITheme.msgbox_col("fill")
	c.a = DARK_PANEL_ALPHA
	return c

func _ink() -> Color:
	return UITheme.msgbox_col("ink") if _dark() else Color(0, 0, 0, 1)

func _muted_ink() -> Color:
	if _dark():
		var c := _ink()
		c.a = 0.62
		return c
	return Color(0.42, 0.42, 0.46, 1.0)


# ============================================================
# SHADER HELPERS
# ============================================================
# Same two helpers DynamicMessageBox uses.
func _make_shader_rect() -> ColorRect:
	var rect := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _apply_shader(rect: ColorRect, col_l: Color, col_r: Color, fill: Color,
				   corner: float, solid: Vector2, fade: Vector2) -> void:
	var mat: ShaderMaterial = rect.material
	if mat == null:
		return
	mat.set_shader_parameter("color_left",    col_l)
	mat.set_shader_parameter("color_right",   col_r)
	mat.set_shader_parameter("fill_color",    fill)
	mat.set_shader_parameter("rect_size",     rect.size)
	mat.set_shader_parameter("corner_radius", corner)
	mat.set_shader_parameter("edge_solid",    solid)
	mat.set_shader_parameter("edge_fade",     fade)

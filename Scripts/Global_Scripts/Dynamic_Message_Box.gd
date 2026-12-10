class_name DynamicMessageBox
extends Control

# ============================================================
# DYNAMIC MESSAGE BOX
# ============================================================
# Every message box in the game - overworld dialogue, in-match messages, the
# outro's closing line and gift notices. Built entirely in code so it can
# resize, recolour and grow extra info chips at runtime.
#
# -- TWO VARIANTS, ONE COMPONENT ------------------------------
# set_system_variant() is the speaker flag. Everything else - insets, fill,
# radius, shadow, padding, the caret, the buttons - is shared.
#
#   CHARACTER (the default) - someone is speaking.
#       A rounded frame ALL THE WAY ROUND in the speaker's colour - thick down
#       both sides, thin along the top and bottom (2026-12-04, back towards the
#       original concept art; the old left-only spine read as generic AI UI), a
#       name pill straddling the top edge with their portrait in it, the deck and
#       prize chips to its right, and a very faint outer glow in the same colour.
#
#   SYSTEM - the game is speaking. Every in-match message uses this.
#       No pill, no portrait, no chips. The same frame shape, in the theme
#       gradient, and the text is centred and larger.
#
# The box's FILL follows the Options "Message box" row: dark (standard) or a pale
# see-through light box with dark ink - UITheme.msgbox_col("fill") / ("ink").
#
# Structure (bottom of a 1920x1080 reference screen):
#
#     [portrait NAME] [deck]DECK  [cup]6            [$ 1200]    <- pill row
#   +----------------------------------------------------------+
#   |  body text                                               |  <- 8px spine
#   |                    [ YES ]   [ NO ]                    v |
#   +----------------------------------------------------------+
#
# -- ADDING A NEW CHIP ----------------------------------------
# Nothing here is hardcoded to a chip count. Call set_chips() with as many
# entries as you like and the row lays itself out, auto-sizing each chip to its
# own icon + text and stepping the colour ramp one notch per chip:
#
#     box.set_chips([
#         { "text": "RAIN DANCE", "icon_path": ICON_DIR + "deck.png" },
#         { "text": "6",          "icon_path": ICON_DIR + "prizes.png" },
#     ])
#
# Each entry accepts:
#   "text"        String  - label drawn to the right of the icon (may be "")
#   "icon"        Texture2D - pre-loaded icon, wins over icon_path
#   "icon_path"   String  - res:// path, loaded on demand
#   "sprite"      String  - overworld sprite-sheet NAME; the idle-down frame is
#                           cropped to its opaque pixels and used as the icon
#
# THE NAME IS NOT A CHIP any more. set_name_pill() owns it - it carries the
# portrait and the speaker's own colour, and the chips step the ramp from index
# 1 so their colouring is exactly what it always was.
# ============================================================

const PANEL_SHADER  := "res://Scripts/Shaders/UI_Dialogue_Panel.gdshader"
const CHIP_SHADER   := "res://Scripts/Shaders/Rounded_Message_Panel.gdshader"
const ICON_DIR      := "res://Image_Assets/Icons/Message_Icons/"
const SPRITE_DIR    := "res://Image_Assets/Character_Sprites/Overworld_Sprites/"

# Reference screen. Every offset below is an absolute pixel in this space.
const SCREEN_W : float = 1920.0
const SCREEN_H : float = 1080.0

# -- TWEAKABLE LAYOUT -----------------------------------------
# The box
const PANEL_MARGIN_X   : float = 46.0    # gap to the screen edge, both sides
const PANEL_BOTTOM_INSET : float = 46.0  # gap from the box's bottom to the screen's
const PANEL_BOTTOM_Y   : float = SCREEN_H - PANEL_BOTTOM_INSET
# Kept for the callers that still read them (Match_Log_Panel lines itself up with
# the box). Both positions are the same now - the buttons moved INSIDE the box, so
# there is nothing below it to make room for.
const PANEL_BOTTOM_NO_BUTTONS : float = PANEL_BOTTOM_Y
const PANEL_CORNER_R   : float = 24.0
# TWEAKABLE: the coloured frame round the box. Thick at both sides, thin top and
# bottom; the inner edge is rounded too so the sides swell out of the corners.
const FRAME_SIDE_W     : float = 16.0
const FRAME_TB_W       : float = 3.0
# TWEAKABLE: the frame's barely-there diagonal - top-left darker and more saturated,
# bottom-right lighter and less saturated. 0 = a flat frame.
const FRAME_DIAG       : float = 0.24
# Border weight, per variant. The system variant's gradient is the SAME weight on
# all four edges - a heavier top with hairline sides read as a mistake rather than
# as emphasis.
const PANEL_BORDER_W   : float = 1.0     # the hairline under the frame, white at 15%
# The shader draws the shadow and glow OUTSIDE the panel, so its ColorRect is
# inflated by this on all four sides. Must clear shadow_dy + shadow_blur/2.
const PANEL_SHADOW_PAD : float = 60.0
const PANEL_SHADOW_DY  : float = 11.0
const PANEL_SHADOW_BLUR: float = 36.0
# Outer glow in the speaker's colour. GLOW_SPREAD shrinks the glow shape before
# blurring, which is what keeps it from reading as a halo. Raise GLOW_ALPHA if it
# is invisible on your screen; if you can see a distinct ring, it is too strong.
const PANEL_GLOW_BLUR  : float = 42.0
const PANEL_GLOW_SPREAD: float = 13.0
const PANEL_GLOW_ALPHA : float = 0.45

# Text padding, per variant
const PAD_TOP          : float = 29.0
const PAD_X            : float = 38.0
const PAD_BOTTOM       : float = 27.0
const SYS_PAD_Y        : float = 40.0
const SYS_PAD_X        : float = 46.0

# Body text
const BODY_FONT_SIZE   : int   = 22      # character variant
const SYS_FONT_SIZE    : int   = 31      # system variant
const BODY_LINE_HEIGHT : float = 1.50    # character variant
const SYS_LINE_HEIGHT  : float = 1.42    # system variant
# The longest lines in the data (the Gym receptionist's 333-character spiel) would
# make an unreasonably tall box, so the panel grows only this far and then the font
# steps down instead.
const BODY_MIN_FONT    : int   = 17
const PANEL_MAX_H      : float = 430.0

# Buttons - horizontally centred, STRADDLING the box's bottom edge exactly as the
# name pill straddles its top. That symmetry is the point: the buttons take no
# height inside the box, so a Yes/No box and a plain one have the same text area,
# the same font size and the same amount of screen under them.
const BUTTON_SEPARATION: int   = 19
const BUTTON_MIN_W     : float = 150.0
const BUTTON_H         : float = 48.0

# The pill row - straddles the box's top edge. NAME, DECK and PRIZE COUNT are all
# the SAME pill: a dark circular well holding an icon, then a label. One height,
# one font, one colour, one padding; only the fill steps along the speaker's ramp.
const PILL_RISE        : float = 28.0    # pill's top, above the box's top edge
const PILL_INSET_L     : float = 23.0    # first pill's left, in from the box's left
const PILL_INSET_R     : float = 23.0    # cash pill's right, in from the box's right
const PILL_GAP         : float = 8.0     # between pills
const PILL_PAD         : float = 5.0
const PILL_PAD_R       : float = 19.0
const PORTRAIT_D       : float = 38.0    # the round well every icon sits in
const PORTRAIT_WELL_BG : Color = Color(0.0, 0.0, 0.0, 0.42)
# Size of an icon relative to the well, fitted as a SQUARE. Over 1.0 on purpose
# (2026-12-04): the icon is bigger than its circle and peeks out of it, top and
# sides, rather than sitting shut inside. Its bottom stays on the well's bottom.
const ICON_FIT         : float = 1.18
const PILL_FONT_SIZE   : int   = 22
const PILL_MIN_FONT    : int   = 16      # shrink floor when a row would overflow
const PILL_TRACK_EM    : float = 0.02   # normal case now, so barely any tracking

# Cash pill - top right, same row as the name pill
const CASH_FONT_SIZE   : int   = 17
const CASH_PAD_H       : float = 20.0
# A right-hand pill whose entry has an icon (the Fish Shop's Fish Coins) draws it at
# this height before the figure, CASH_ICON_GAP short of it.
const CASH_ICON_H      : float = 28.0
const CASH_ICON_GAP    : float = 5.0

# How far each pill shades toward its neighbours, so the row reads as one
# continuous ramp rather than three unrelated blocks.
const CHIP_NEIGHBOUR_MIX: float = 0.18

# A chip is the chip shader with the falloff pushed past the far edge, so the
# whole pill stays solid colour.
const CHIP_EDGE_SOLID : Vector2 = Vector2(9999.0, 9999.0)
const CHIP_EDGE_FADE  : Vector2 = Vector2(1.0, 1.0)

# Advance caret - bottom right, "press to continue"
const CARET_W          : float = 18.0
const CARET_H          : float = 12.0
const CARET_INSET      : float = 22.0    # from the box's right and bottom edges
const CARET_BOB_PX     : float = 5.0
const CARET_BOB_TIME   : float = 0.55    # one full up-and-down

# -- Public nodes ---------------------------------------------
var label: RichTextLabel = null
var yes_button: Button = null
var no_button:  Button = null
var ok_button:  Button = null

# -- Internal nodes -------------------------------------------
var _panel: ColorRect = null
var _text_box: Control = null
var _chip_row: Control = null
var _button_row: HBoxContainer = null
# A small notice chip sitting where the Yes/No buttons would be ("No rematches on Hard
# Mode"). See set_button_notice(); set_mode() clears it.
var _button_notice: Control = null
var _caret: Control = null
var _caret_tween: Tween = null

var _theme_key: String = MessageBoxTheme.DEFAULT_THEME
var _chips: Array = []
# Chips pinned to the RIGHT end of the same row - the vendor cash readout. Same
# entry format; it is drawn as the gold pill rather than from the colour ramp.
var _right_chips: Array = []
var _name_text: String = ""
var _name_sprite: String = ""
var _system_variant: bool = false
# The panel fill's opacity; -1 = the theme's (UITheme.msgbox_col("bg"), 94%). See set_fill_alpha().
var _fill_alpha: float = -1.0

var _panel_min_height: float = 138.0   # the height configure() asked for
var _panel_height: float = 138.0       # what it actually came out as, after fitting
var _panel_bottom: float = PANEL_BOTTOM_Y
## True until a caller places the box with set_panel_bottom(): the box then follows
## the bottom of the screen when the window changes size.
var _bottom_from_screen: bool = true


# ── ANY SCREEN SHAPE ─────────────────────────────────────────
# The canvas can be wider or taller than 1920x1080 (UIKit.screen_size()). The box
# spans the screen less PANEL_MARGIN_X each side, capped at PANEL_MAX_W and centred.
## TWEAKABLE: the widest the box gets on a wide screen; 0 = no cap, it always spans
## the screen. Long lines on a 32:9 monitor are the price of no cap.
const PANEL_MAX_W : float = 1920.0 - PANEL_MARGIN_X * 2.0

func _box_w() -> float:
	var w: float = UIKit.screen_w() - PANEL_MARGIN_X * 2.0
	return minf(w, PANEL_MAX_W) if PANEL_MAX_W > 0.0 else w

func _box_l() -> float:
	return (UIKit.screen_w() - _box_w()) * 0.5

func _box_r() -> float:
	return _box_l() + _box_w()

## The box's top-right corner on screen, for anything that sits against it.
func panel_top_right() -> Vector2:
	return Vector2(_box_r(), _panel_bottom - _panel_height)


func _on_screen_resized() -> void:
	offset_right = UIKit.screen_w()
	offset_bottom = UIKit.screen_h()
	if _bottom_from_screen:
		_panel_bottom = UIKit.screen_h() - PANEL_BOTTOM_INSET
	if _body_text != "":
		set_body_text(_body_text, _body_ceiling, false)
	else:
		_layout_panel()
# -1 means "the variant decides" (22 for character, 31 for system). A caller that
# passes a real size to configure() keeps it in BOTH variants - the outro's gift
# notice is the system variant at 45pt, which is not the system default.
var _body_font_size: int = -1

# Extra text padding handed in by configure(), kept so the panel can be re-laid out.
var _pad_l: float = 0.0
var _pad_t: float = 0.0
var _pad_r: float = 0.0

# Last body text + ceiling, so a re-layout can re-fit it without the caller re-sending it.
var _body_text: String = ""
var _body_ceiling: int = -1

# Which kind of box this currently is - "ok" (dismiss only), "choices" (Yes/No)
# or "none". THERE IS NO OK BUTTON: a plain message is dismissed by clicking
# anywhere or by Space/Enter/Escape, so callers ask is_ok_mode() rather than
# testing a button's visibility.
var _mode: String = "none"
# For OK boxes that must ignore a dismiss for a while (the gift reveal animates first).
var ok_armed: bool = true

# ── TYPEWRITER ────────────────────────────────────
# Every message types itself out one letter at a time. The text is set in FULL and the reveal is
# done with RichTextLabel.visible_characters, which means nothing about layout changes: the panel
# is still sized, the font still fitted and the label still centred against the WHOLE line, so the
# box does not grow or reflow as the letters land.
#
# The pace is GameState.text_letter_delay (seconds per letter), which the Options "Text speed" row
# drives and reduce motion collapses to 0.0 = instant.
#
# _type_progress counts LETTERS, not seconds, so a mid-message change of speed takes effect on the
# next frame without losing what is already on screen.
var _typing: bool = false
var _type_progress: float = 0.0
var _type_total: int = 0

# Punctuation pauses (speech only -- see _build_pauses). A mid-line "." "!" or "?" (followed by a space and more text) holds the reveal
# for GameState.text_punctuation_pause seconds, so "Hey! Nice to see you." beats after "Hey!". Line-
# final punctuation never pauses — the message is done. The positions are visible_characters values
# worked out once per line in _build_pauses(); a click still finishes the whole line at once.
# TWEAKABLE — which characters end a sentence (a run like "..." or "?!" pauses once, after the run).
const PAUSE_PUNCTUATION := ".!?…"
# TWEAKABLE — a mid-line comma holds for this fraction of the full beat (0.5 = half a second on slow).
const COMMA_PAUSE_FRACTION := 0.5
# TWEAKABLE — a run of two or more sentence marks ("...", "?!", "!!") or a "…" holds this many beats
# (2.0 = two seconds on slow).
const MULTI_MARK_PAUSE_FRACTION := 2.0
# Closing marks that may trail the punctuation before the space: `"Hey!" she said` pauses after the quote.
const PAUSE_CLOSERS := "\"')]"
var _pause_at: Array[int] = []
# Parallel to _pause_at: 1.0 for a sentence break, COMMA_PAUSE_FRACTION for a comma.
var _pause_scale: Array[float] = []
var _pause_cursor: int = 0
var _pause_left: float = 0.0

# TWEAKABLE — letters between blips at rate 1.0. 3 is roughly a syllable; 2 is
# chattier, 4 is sparse and deliberate. A speaker's "rate" divides this, so a
# rate of 1.5 blips every 2 letters and a rate of 0.75 every 4.
const BLIP_EVERY_LETTERS : float = 3.0
# TWEAKABLE — the shortest gap in seconds between two blips, whatever the letter
# count says. Stops the fastest text speed from fusing the ticks into a tone.
const BLIP_MIN_GAP : float = 0.045

# -- THE SPEECH BLIP ------------------------------------------
# The Animal Crossing / Mystery Dungeon dialogue tick: a short sample retriggered
# as the letters land, pitched and paced to the person speaking.
#
# It is OPT-IN and it is per-speaker: set_voice() arms it with a sprite name and
# NOTHING plays until something does. That is deliberate — it means a system box
# is silent without every caller in the game having to remember to mute it. The
# system variant is the game talking rather than a person, so set_system_variant()
# and show_as_plain() disarm the voice on the way past, which covers every in-match
# message, the sign, the TV, the bed and the gift notice for free.
#
# Cadence is counted in LETTERS, not seconds, so the blip follows the player's
# Animation-speed option automatically: faster text ticks faster, exactly as it
# should. BLIP_MIN_GAP is the one concession to time — at the fastest text speed a
# per-letter count alone would fuse into a buzz.
var _voice_sprite: String = ""
var _voice_pitch: float = 1.0
var _voice_rate: float = 1.0
var _blip_countdown: float = 0.0
var _blip_last_time: float = 0.0

# sprite name -> cropped idle-down AtlasTexture. Built once per sprite sheet;
# the opaque-bounds scan is cheap but there is no reason to redo it every time
# the player talks to the same person.
static var _sprite_icon_cache: Dictionary = {}


# ============================================================
# THE ADVANCE CARET
# ============================================================
# Drawn rather than typed: Baloo 2 (like Chakra Petch before it) carries no U+25BC,
# the same class of missing glyph as the seven the card text needs a system
# fallback for. A triangle is three points; a font fallback is a dependency.
class AdvanceCaret extends Control:
	var colour: Color = Color.WHITE:
		set(value):
			colour = value
			queue_redraw()

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(size.x, 0.0),
			Vector2(size.x * 0.5, size.y),
		]), colour)


# ============================================================
# THE PORTRAIT WELL
# ============================================================
# A filled circle behind the speaker's overworld sprite. A plain dark disc rather
# than a cut-out: the sprites are already trimmed to their opaque pixels and vary
# wildly in shape, so a mask would clip some of them and float others.
class PortraitWell extends Control:
	var fill: Color = Color(0.0, 0.0, 0.0, 0.42)

	func _draw() -> void:
		var r: float = min(size.x, size.y) * 0.5
		draw_circle(size * 0.5, r, fill)


# ============================================================
# CONSTRUCTION
# ============================================================
# box_height      - the panel's MINIMUM height in reference px. The box grows past
#                   it to fit the text, up to PANEL_MAX_H.
# font_size       - body text ceiling. -1 takes the variant's default.
# include_buttons - false for click-to-advance screens (the outro, the match).
# pad_l/t/r       - extra inset on top of the standard text padding, so the
#                   existing call sites keep their hand-tuned spacing.
func configure(box_height: float = 138.0,
			   font_size: int = -1,
			   include_buttons: bool = true,
			   pad_l: float = 0.0,
			   pad_t: float = 0.0,
			   pad_r: float = 0.0) -> void:

	_panel_min_height = box_height
	_panel_height = box_height
	_body_font_size = font_size
	_pad_l = pad_l
	_pad_t = pad_t
	_pad_r = pad_r
	_panel_bottom = UIKit.screen_h() - PANEL_BOTTOM_INSET
	_bottom_from_screen = true

	offset_left   = 0.0
	offset_top    = 0.0
	offset_right  = UIKit.screen_w()
	offset_bottom = UIKit.screen_h()
	UIKit.on_screen_resized(_on_screen_resized)
	mouse_filter  = Control.MOUSE_FILTER_IGNORE
	visible       = false

	# -- Main panel -------------------------------------------
	# First child, so nothing added later can end up behind it.
	_panel = ColorRect.new()
	_panel.color = Color.WHITE          # the shader replaces this entirely
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(PANEL_SHADER)
	_panel.material = mat
	add_child(_panel)
	# 2026-12-09 (user): frosted glass - the screen under the box, blurred, behind its fill.
	FrostGlass.add_to(_panel, PANEL_CORNER_R, PANEL_SHADOW_PAD, true)

	# -- Body text --------------------------------------------
	# A plain Control marking out the usable text area. The label inside it is given
	# an explicit rect by _place_body_label() on every set_body_text() - see the note
	# there for why this is not a fit_content label in a centred VBox.
	_text_box = Control.new()
	_text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_text_box)

	label = RichTextLabel.new()
	label.bbcode_enabled = true
	label.scroll_active  = false
	label.fit_content    = false
	label.mouse_filter   = Control.MOUSE_FILTER_IGNORE
	# AFTER_SHAPING, not the default BEFORE_SHAPING: the line breaks are worked out from the full
	# text and the reveal only trims what is drawn. With the default, each new letter re-wraps the
	# paragraph and the words jump about as the message types itself.
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_text_box.add_child(label)
	# The typewriter is the only thing this node processes, and it arms itself in _start_typing().
	set_process(false)

	# -- Advance caret ----------------------------------------
	_caret = AdvanceCaret.new()
	_caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caret.size = Vector2(CARET_W, CARET_H)
	_caret.visible = false
	add_child(_caret)

	# -- Buttons, inside the panel ----------------------------
	if include_buttons:
		_button_row = HBoxContainer.new()
		_button_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_button_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_button_row.add_theme_constant_override("separation", BUTTON_SEPARATION)
		add_child(_button_row)

		yes_button = _make_button("Yes", "primary")
		no_button  = _make_button("No",  "negative")   # ISSUE #292: was translucent, read as disabled
		# The OK button is gone as a control but kept as a node, so the handful of
		# callers that still connect to it do not have to guard. Never made visible.
		ok_button  = _make_button("OK",  "primary")   # ISSUE #292: OK is a positive answer

	# -- Pill / chip row --------------------------------------
	# Added LAST so it draws over the panel's top edge, hiding the seam where the
	# name pill straddles it.
	_chip_row = Control.new()
	_chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip_row)

	apply_theme()
	_layout_panel()


## The speaker flag. False (the default) is the character variant - spine, name
## pill, left-aligned. True is the system variant - gradient border all round,
## no pill, centred and larger. See the header.
func set_system_variant(is_system: bool) -> void:
	if _system_variant == is_system:
		return
	_system_variant = is_system
	if is_system:
		_chips = []
		_right_chips = []
		_name_text = ""
		_name_sprite = ""
		# The system box is the GAME talking, and the game has no voice. Clearing it
		# here rather than at each call site is what keeps every in-match message,
		# sign, TV and gift notice silent without any of them knowing the blip exists.
		set_voice("")
	apply_theme(_theme_key)
	if _body_text != "":
		set_body_text(_body_text, _body_ceiling, false)
	else:
		_layout_panel()


# ============================================================
# LAYOUT
# ============================================================

func _pad_top() -> float:
	return (SYS_PAD_Y if _system_variant else PAD_TOP) + _pad_t


func _pad_bottom() -> float:
	return SYS_PAD_Y if _system_variant else PAD_BOTTOM


func _pad_side() -> float:
	return SYS_PAD_X if _system_variant else PAD_X


# The vertical space the Yes/No row takes INSIDE the box. Always zero: the buttons
# straddle the bottom edge, half in and half out, so a Yes/No box has exactly the
# same text area as a plain one and neither has to shrink its type to fit.
#
# Kept as a function rather than deleted because the text area, the panel height
# and the fitting loop all read it, and a box that DOES want to reserve room would
# only have to change this one line.
func _button_block_h() -> float:
	return 0.0


# Positions the panel, the text area, the buttons and the caret from the CURRENT
# _panel_bottom / _panel_height. Run whenever any of those change.
func _layout_panel() -> void:
	if _panel == null:
		return

	var panel_top := _panel_bottom - _panel_height
	var panel_w := (_box_r() - _box_l())

	# The rect is inflated so the shader can draw the shadow and glow outside the box.
	_panel.position = Vector2(_box_l() - PANEL_SHADOW_PAD, panel_top - PANEL_SHADOW_PAD)
	_panel.size     = Vector2(panel_w + PANEL_SHADOW_PAD * 2.0,
							  _panel_height + PANEL_SHADOW_PAD * 2.0)
	_apply_panel_shader()

	if _text_box != null:
		var side := _pad_side()
		_text_box.offset_left   = _box_l() + side + _pad_l
		_text_box.offset_top    = panel_top + _pad_top()
		_text_box.offset_right  = _box_r() - side - _pad_r
		_text_box.offset_bottom = _panel_bottom - _pad_bottom() - _button_block_h()

	if _button_row != null:
		_button_row.offset_left   = _box_l()
		_button_row.offset_right  = _box_r()
		# Centred ON the bottom edge, mirroring the name pill on the top edge.
		_button_row.offset_top    = _panel_bottom - BUTTON_H * 0.5
		_button_row.offset_bottom = _button_row.offset_top + BUTTON_H

	if _caret != null:
		_caret.position = Vector2(
			_box_r() - CARET_INSET - CARET_W,
			_panel_bottom - CARET_INSET - CARET_H)
		_caret.set("colour", _caret_colour())

	_rebuild_chips()


func _apply_panel_shader() -> void:
	_paint_panel(_panel)


# ── SIDE PANELS ──────────────────────────────────────────────
# Anything docked against the box (the Pokémon action menu) is built from the SAME
# panel - same fill, hairline, spine, glow and shadow, in the current speaker's colour -
# so it reads as part of the box rather than a second widget. The rect is inflated by
# PANEL_SHADOW_PAD on every side, exactly like the box's own: place it with that in mind.

## A blank panel rect; size it, add it, then paint_side_panel() it.
func make_side_panel() -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color.WHITE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(PANEL_SHADER)
	rect.material = mat
	FrostGlass.add_to(rect, PANEL_CORNER_R, PANEL_SHADOW_PAD, true)   # 2026-12-09 (user): frosted, like the box
	return rect

## Paints `rect` (already sized, including the shadow pad) to match the box right now.
func paint_side_panel(rect: ColorRect) -> void:
	_paint_panel(rect)

## The body text colour for the current Dark / Light message box, for anything
## drawn ON the box (the action menu's rows, the rank stars' empty slots).
func ink_colour() -> Color:
	return _ui().msgbox_col("ink")

## True when the box is the pale Light style.
func is_light() -> bool:
	return _ui().msgbox_light()

## The speaker's own colour (the name pill's, the frame's).
func speaker_colour() -> Color:
	return MessageBoxTheme.chip_color(_theme_key, 0)

## A capsule in the speaker's colour - the name pill's look - for a highlighted row.
func make_speaker_pill(pill_size: Vector2) -> ColorRect:
	var pill := _make_chip_rect()
	pill.size = pill_size
	var own := speaker_colour()
	var next := MessageBoxTheme.chip_color(_theme_key, 1)
	_apply_chip_shader(pill, own, own.lerp(next, CHIP_NEIGHBOUR_MIX), own, pill_size.y * 0.5)
	return pill

const SIDE_PANEL_PAD := PANEL_SHADOW_PAD


func _paint_panel(rect: ColorRect) -> void:
	if rect == null:
		return
	var mat: ShaderMaterial = rect.material as ShaderMaterial
	if mat == null:
		return
	var ui := _ui()
	var speaker := MessageBoxTheme.chip_color(_theme_key, 0)

	mat.set_shader_parameter("rect_size", rect.size)
	mat.set_shader_parameter("pad", PANEL_SHADOW_PAD)
	mat.set_shader_parameter("corner_radius", PANEL_CORNER_R)
	var fill: Color = ui.msgbox_col("fill")
	if _fill_alpha >= 0.0:
		# The light box stays see-through whatever a caller asks; a solid white slab
		# over the board was never the brief.
		fill.a = minf(_fill_alpha, fill.a) if ui.msgbox_light() else _fill_alpha
	mat.set_shader_parameter("fill", fill)
	mat.set_shader_parameter("border_col", ui.msgbox_col("border"))
	mat.set_shader_parameter("spine_w", 0.0)
	mat.set_shader_parameter("top_strip_w", 0.0)
	mat.set_shader_parameter("frame_side_w", FRAME_SIDE_W)
	mat.set_shader_parameter("frame_tb_w", FRAME_TB_W)
	mat.set_shader_parameter("frame_diag", FRAME_DIAG)
	mat.set_shader_parameter("grad_a", ui.col("chrome_grad_a"))
	mat.set_shader_parameter("grad_b", ui.col("chrome_grad_b"))
	mat.set_shader_parameter("grad_c", ui.col("chrome_grad_c"))
	mat.set_shader_parameter("grad_b_pos", 0.52)
	mat.set_shader_parameter("shadow_col", ui.msgbox_col("shadow"))
	mat.set_shader_parameter("shadow_dy", PANEL_SHADOW_DY)
	mat.set_shader_parameter("shadow_blur", PANEL_SHADOW_BLUR)
	mat.set_shader_parameter("glow_blur", PANEL_GLOW_BLUR)
	mat.set_shader_parameter("glow_spread", PANEL_GLOW_SPREAD)

	mat.set_shader_parameter("border_grad", 0.0)
	mat.set_shader_parameter("border_w", PANEL_BORDER_W)
	if _system_variant:
		# The game talking: the same frame, in the theme gradient.
		mat.set_shader_parameter("frame_grad", 1.0)
		mat.set_shader_parameter("glow_col", Color(0.0, 0.0, 0.0, 0.0))
	else:
		# The speaker's colour: the frame, the name pill's fill, and this glow.
		mat.set_shader_parameter("frame_grad", 0.0)
		mat.set_shader_parameter("frame_col", speaker)
		var glow := speaker
		glow.a = PANEL_GLOW_ALPHA
		mat.set_shader_parameter("glow_col", glow)


## Overrides how see-through the panel is (0..1). The match uses a more solid box so
## the board does not show through the text.
func set_fill_alpha(alpha: float) -> void:
	_fill_alpha = alpha
	_apply_panel_shader()


# Moves the whole box up or down and re-flows everything that depends on where it sits.
func set_panel_bottom(new_bottom: float) -> void:
	_bottom_from_screen = false
	if is_equal_approx(_panel_bottom, new_bottom):
		return
	_panel_bottom = new_bottom
	if _body_text != "":
		set_body_text(_body_text, _body_ceiling, false)
	else:
		_layout_panel()


# ============================================================
# MODE
# ============================================================
# "choices" - Yes/No buttons inside the box, which therefore grows to hold them,
#             and NO caret: the caret means "press to continue" and would
#             contradict a question.
# "ok"      - no button at all. Dismissed by a click anywhere or by
#             Space / Enter / Escape, and the caret says so.
func set_mode(mode: String) -> void:
	_mode = mode
	ok_armed = true
	set_button_notice("")
	var wants_buttons := mode == "choices"
	if yes_button != null: yes_button.visible = wants_buttons
	if no_button  != null: no_button.visible  = wants_buttons
	if ok_button  != null: ok_button.visible  = false
	_set_caret_visible(not wants_buttons)
	# ISSUE #460: a question always opens with YES highlighted, so A / Space answers it as before;
	# Left / Right move the highlight (set_choice_cursor) and A then answers whichever is ringed.
	set_choice_cursor(0 if wants_buttons else -1)


## ISSUE #460: which Yes/No button the keyboard / pad answer goes to - 0 = Yes, 1 = No, -1 = none
## (not a question). The chosen one wears the selection ring.
var choice_cursor: int = -1

func set_choice_cursor(index: int) -> void:
	choice_cursor = index
	for i in 2:
		var btn: Button = yes_button if i == 0 else no_button
		if btn == null:
			continue
		var old := btn.get_node_or_null("ChoiceRing")
		if old != null:
			btn.remove_child(old)
			old.queue_free()
		if i != index:
			continue
		var ring := UIKit.add_selection_ring(btn, btn)
		ring.name = "ChoiceRing"
		var inset: float = UITheme.SEL_RING_PX + 2.0
		ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		ring.offset_left = -inset
		ring.offset_top = -inset
		ring.offset_right = inset
		ring.offset_bottom = inset


## A small chip in the Yes/No buttons' place, for a question the player is NOT being
## asked -- Hard Mode's beaten opponent shows "No rematches on Hard Mode" there. Call it
## after set_mode("ok"); "" removes it.
func set_button_notice(text: String) -> void:
	if _button_notice != null and is_instance_valid(_button_notice):
		_button_notice.queue_free()
	_button_notice = null
	if text == "" or _button_row == null:
		return
	_button_notice = UIKit.make_chip(text)
	_button_notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button_row.add_child(_button_notice)


## Shows or hides the advance caret WITHOUT changing the mode. set_mode() decides it for every
## ordinary box; this is for the handful that are dismissed by something other than the player -
## a timed phone call advances itself, so the caret would be promising an input that does nothing.
## Call it AFTER set_mode(), which re-derives the caret from the mode.
func show_advance_caret(shown: bool) -> void:
	_set_caret_visible(shown)


func is_ok_mode() -> bool:
	return _mode == "ok"


func is_choice_mode() -> bool:
	return _mode == "choices"


func _set_caret_visible(shown: bool) -> void:
	if _caret == null:
		return
	_caret.visible = shown
	if _caret_tween != null and _caret_tween.is_valid():
		_caret_tween.kill()
		_caret_tween = null
	if not shown:
		return
	# A Tween needs the node in the tree. The box is often configured before it is
	# added to a scene, so the bob is armed again by _enter_tree() below.
	if not is_inside_tree():
		return
	# The one loop in this component, and it is an affordance rather than
	# decoration - reduce motion leaves the caret in place and stops it moving.
	if _ui().motion_reduced():
		return
	var rest := _caret.position.y
	_caret_tween = create_tween()
	_caret_tween.set_loops()
	_caret_tween.set_trans(Tween.TRANS_SINE)
	_caret_tween.tween_property(_caret, "position:y", rest + CARET_BOB_PX, CARET_BOB_TIME * 0.5)
	_caret_tween.tween_property(_caret, "position:y", rest, CARET_BOB_TIME * 0.5)


func _make_button(text: String, variant: String) -> Button:
	var btn := Button.new()
	# style_button applies the button role's CASING and clears custom_minimum_size,
	# so the text goes on BEFORE and the width AFTER.
	btn.text = text
	UIKit.style_button(btn, variant)
	# Normal case on the box's own buttons ("Yes" / "No", 2026-12-04), to match the
	# pills - style_button upper-cases every button, so the text goes back on after.
	# restyle_buttons() keeps whatever text a button already has, so it stays.
	btn.text = text
	btn.custom_minimum_size = Vector2(BUTTON_MIN_W, BUTTON_H)
	btn.visible = false
	_button_row.add_child(btn)
	return btn


# A ColorRect carrying its own chip-shader instance. Every rect needs its own
# material - the uniforms are per-rect (size, colours, falloff).
func _make_chip_rect() -> ColorRect:
	var rect := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = load(CHIP_SHADER)
	rect.material = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _apply_chip_shader(rect: ColorRect, col_l: Color, col_r: Color, fill: Color,
						corner: float, vertical: bool = false) -> void:
	var mat: ShaderMaterial = rect.material
	if mat == null:
		return
	mat.set_shader_parameter("color_left",    col_l)
	mat.set_shader_parameter("color_right",   col_r)
	mat.set_shader_parameter("fill_color",    fill)
	mat.set_shader_parameter("rect_size",     rect.size)
	mat.set_shader_parameter("corner_radius", corner)
	mat.set_shader_parameter("edge_solid",    CHIP_EDGE_SOLID)
	mat.set_shader_parameter("edge_fade",     CHIP_EDGE_FADE)
	mat.set_shader_parameter("grad_vertical", 1.0 if vertical else 0.0)


# ============================================================
# THEMING
# ============================================================
# Called on every show() with the CURRENT speaker's colour, so one box can be
# recoloured for each actor in turn without being rebuilt. Pass the actor's
# message_colour; "" (nobody is speaking - an interactable) falls back to the
# default theme rather than leaving the last speaker's colour on screen.
func apply_theme(theme_key: String = "") -> void:
	if not MessageBoxTheme.has_theme(theme_key):
		# "" is the legitimate no-speaker case. Anything else is a typo in the
		# data - same visual fallback, but say so rather than swallowing it.
		if theme_key != "":
			push_warning("DynamicMessageBox: unknown message_colour '%s'" % theme_key)
		theme_key = MessageBoxTheme.DEFAULT_THEME
	_theme_key = theme_key

	if _panel != null:
		_apply_panel_shader()
	if _caret != null:
		_caret.set("colour", _caret_colour())
	_rebuild_chips()


# The no-speaker look. Used by any box that is the GAME talking rather than a
# person: the "You received X" gift notice, signs, the TV, the bed.
#
# That is the SYSTEM variant - the same box every in-match message uses. It used to
# be a grey character box, which said "somebody colourless is speaking" rather than
# "nobody is".
func show_as_plain() -> void:
	_chips = []
	_right_chips = []
	_name_text = ""
	_name_sprite = ""
	# Explicit as well as via set_system_variant() below: that setter early-returns
	# when the variant is unchanged, so a box that was ALREADY system would keep the
	# last speaker's voice if this were left to it.
	set_voice("")
	set_system_variant(true)
	apply_theme()


# ============================================================
# NAME PILL AND CHIPS
# ============================================================

## The speaker's name and portrait. `sprite` is an overworld sprite-sheet name;
## its idle-down frame is cropped to its opaque pixels and dropped in the well.
## Pass "" for both to remove the pill.
func set_name_pill(display_name: String, sprite: String = "") -> void:
	# "Ellie 3" reads "Ellie": the number only tells repeat encounters apart.
	_name_text = GameState.battle_display_name(display_name) if display_name != "" else ""
	_name_sprite = sprite
	_rebuild_chips()


## Arms the dialogue blip for one speaker. `sprite` is the same overworld sprite-sheet
## name set_name_pill() takes, and "" disarms it — the box is then silent.
##
## Call it wherever a PERSON is speaking: an overworld NPC or opponent, a cutscene
## actor, a phone caller, the beaten opponent's closing line. Do NOT call it for the
## game's own voice; the system variant disarms it for you, which is why signs, the
## TV, gift notices and every in-match message tick along in silence.
##
## The pitch and cadence come from Speech_Voice.gd, which reads them out of
## speech_voices.json. Resolved once, here, rather than per letter.
func set_voice(sprite: String) -> void:
	_voice_sprite = sprite
	if sprite == "":
		return
	var voice := SpeechVoice.for_sprite(sprite)
	_voice_pitch = float(voice.get("pitch", 1.0))
	_voice_rate = float(voice.get("rate", 1.0))


func set_chips(chips: Array) -> void:
	_chips = chips
	_rebuild_chips()


## The right-hand end of the same row. Same entry format as set_chips(); the last
## entry ends flush with the box's right inset. Currently one chip - the vendor's
## cash readout - which is drawn as the gold pill rather than from the colour ramp.
func set_right_chips(chips: Array) -> void:
	_right_chips = chips
	_rebuild_chips()


func clear_chips() -> void:
	_right_chips = []
	_name_text = ""
	_name_sprite = ""
	# Losing the name pill means losing the speaker, and the voice belongs to them.
	set_voice("")
	set_chips([])


func _rebuild_chips() -> void:
	if _chip_row == null:
		return
	# remove_child as well as queue_free - queue_free is deferred, and two rebuilds
	# in one frame would otherwise draw the old pills over the new.
	for child in _chip_row.get_children():
		_chip_row.remove_child(child)
		child.queue_free()
	# The system variant has no pill row at all.
	if _system_variant:
		return
	if _name_text == "" and _chips.is_empty() and _right_chips.is_empty():
		return

	var panel_top := _panel_bottom - _panel_height
	var pill_top := panel_top - PILL_RISE
	var pill_h := PORTRAIT_D + PILL_PAD * 2.0

	# Everything on this row is the SAME PILL: a dark circular well holding an
	# icon, then a label. The name pill's icon is the speaker's overworld portrait,
	# the deck pill's is a card and the prize pill's is a trophy - but the shape,
	# the well, the type and the padding are identical, so the row reads as one
	# object rather than three unrelated widgets at three sizes.
	var entries: Array = []
	if _name_text != "":
		# Normal case (2026-12-04) - the pills used to shout in capitals.
		entries.append({ "text": _name_text, "sprite": _name_sprite })
	for c in _chips:
		entries.append(c)

	var cash_w := _measure_cash_pill()
	var right_limit := _box_r() - PILL_INSET_R - cash_w
	if cash_w > 0.0:
		right_limit -= PILL_GAP

	# Shrink the shared font if the row would run into the cash pill. One size for
	# the whole row - a name that has to shrink takes its chips with it.
	var font_size := PILL_FONT_SIZE
	var measured: Array = []
	var x := _box_l() + PILL_INSET_L
	while true:
		measured = _measure_pills(entries, font_size)
		var total := 0.0
		for m in measured:
			total += float(m["width"]) + PILL_GAP
		if x + total - PILL_GAP <= right_limit or font_size <= PILL_MIN_FONT:
			break
		font_size -= 1

	for i in measured.size():
		_build_pill(measured[i], i, measured.size(), x, pill_top, pill_h, font_size)
		x += float(measured[i]["width"]) + PILL_GAP

	# -- The cash pill, flush with the box's right inset --
	if cash_w > 0.0:
		_build_cash_pill(_box_r() - PILL_INSET_R - cash_w, pill_top, pill_h)


# One pill: the coloured capsule, the dark well, the icon inside it and the label.
# `ramp_i` is its position along the speaker's colour ramp - 0 is the name, which
# is the speaker's own colour, and every chip after it steps one notch, exactly as
# the chips have always been coloured.
func _build_pill(m: Dictionary, ramp_i: int, ramp_len: int, x: float,
				 top: float, h: float, font_size: int) -> void:
	var own := MessageBoxTheme.chip_color(_theme_key, ramp_i)
	# Shade a touch toward whoever sits either side, so the row reads as one
	# continuous ramp rather than unrelated blocks.
	var left_neighbour  := MessageBoxTheme.chip_color(_theme_key, maxi(ramp_i - 1, 0))
	var right_neighbour := MessageBoxTheme.chip_color(_theme_key, mini(ramp_i + 1, ramp_len - 1))
	var col_l := own.lerp(left_neighbour,  CHIP_NEIGHBOUR_MIX)
	var col_r := own.lerp(right_neighbour, CHIP_NEIGHBOUR_MIX)

	var pill := _make_chip_rect()
	pill.position = Vector2(x, top)
	pill.size     = Vector2(m["width"], h)
	_chip_row.add_child(pill)
	_apply_chip_shader(pill, col_l, col_r, col_l, h * 0.5)

	# The well. A plain dark disc rather than a mask: the icons are trimmed to
	# their opaque pixels and vary wildly in shape, so a mask would clip some of
	# them and leave others floating.
	var well := PortraitWell.new()
	well.fill = PORTRAIT_WELL_BG
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.position = Vector2(x + PILL_PAD, top + PILL_PAD)
	well.size = Vector2(PORTRAIT_D, PORTRAIT_D)
	_chip_row.add_child(well)

	var tex: Texture2D = m["icon"]
	if tex != null:
		var tex_size := tex.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			# Fitted to a square inside the circle, so a tall card icon and a
			# square trophy both sit clear of the well's edge.
			var fit: float = PORTRAIT_D * ICON_FIT
			var s: float = minf(fit / tex_size.x, fit / tex_size.y)
			var icon := TextureRect.new()
			icon.texture = tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_SCALE
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon.size = Vector2(tex_size.x * s, tex_size.y * s)
			# Centred across, sat on the well's floor: anything over the circle
			# pokes out of the top, which is the look.
			icon.position = well.position + Vector2(
					(PORTRAIT_D - icon.size.x) * 0.5,
					PORTRAIT_D - icon.size.y - 1.0)
			_chip_row.add_child(icon)

	if String(m["text"]) != "":
		var lbl := Label.new()
		lbl.text = String(m["text"])
		lbl.add_theme_font_override("font", _ui().font("name"))
		lbl.add_theme_font_size_override("font_size", font_size)
		lbl.add_theme_constant_override("font_spacing_glyph",
				int(round(PILL_TRACK_EM * float(font_size))))
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
		lbl.add_theme_constant_override("shadow_offset_x", 1)
		lbl.add_theme_constant_override("shadow_offset_y", 1)
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.position = Vector2(x + PILL_PAD + PORTRAIT_D + PILL_PAD, top)
		lbl.size = Vector2(m["text_width"], h)
		_chip_row.add_child(lbl)


# Every pill's width at a given font size, without building any nodes - the
# shrink-to-fit loop above calls this repeatedly.
func _measure_pills(entries: Array, font_size: int) -> Array:
	var font: Font = _ui().font("name")
	var track: int = int(round(PILL_TRACK_EM * float(font_size)))
	var out: Array = []
	for entry in entries:
		var text := String(entry.get("text", ""))
		var text_width := 0.0
		if text != "":
			text_width = font.get_string_size(
					text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
					+ float(track * text.length())

		var width := PILL_PAD + PORTRAIT_D + PILL_PAD
		if text != "":
			width += text_width + PILL_PAD_R

		out.append({
			"text": text,
			"icon": _resolve_icon(entry),
			"text_width": text_width,
			"width": width,
		})
	return out


# The right-hand pills: normally just the vendor's cash, plus the Fish Coin pill to
# its LEFT at the Fish Shop. Entries are laid out left to right in array order, the
# last one flush with the box's right inset; an entry with no text is skipped.
func _right_entries() -> Array:
	var out: Array = []
	for entry in _right_chips:
		if entry is Dictionary and String(entry.get("text", "")) != "":
			out.append(entry)
	return out


# Only an entry flagged "inline_icon" draws its icon: the vendor cash entry has always
# carried an icon_path the pill never drew, and every other shop keeps its plain "$N".
func _right_icon_width(entry: Dictionary) -> float:
	if not bool(entry.get("inline_icon", false)):
		return 0.0
	var icon := _resolve_icon(entry)
	if icon == null or icon.get_height() <= 0:
		return 0.0
	return CASH_ICON_H * icon.get_width() / float(icon.get_height())


func _measure_right_pill(entry: Dictionary) -> float:
	var font: Font = _ui().font("name")
	var w := font.get_string_size(String(entry.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT,
			-1, CASH_FONT_SIZE).x + CASH_PAD_H * 2.0
	var icon_w := _right_icon_width(entry)
	if icon_w > 0.0:
		# The icon sits in the left padding's place, so the pill keeps a pad on the right.
		w += icon_w + CASH_ICON_GAP - CASH_PAD_H * 0.5
	return w


# Measured separately from the build so the pill row knows where it has to stop.
# The whole right-hand group, gaps included.
func _measure_cash_pill() -> float:
	var entries := _right_entries()
	var total := 0.0
	for entry in entries:
		total += _measure_right_pill(entry)
	if entries.size() > 1:
		total += PILL_GAP * (entries.size() - 1)
	return total


# The shop's money readout. Gold rather than a ramp colour on purpose - money is
# neither the speaker nor the UI, and it is the one figure on the box the player
# is looking for rather than reading.
func _build_cash_pill(x: float, top: float, h: float) -> void:
	for entry in _right_entries():
		var w := _measure_right_pill(entry)
		_build_right_pill(entry, x, top, w, h)
		x += w + PILL_GAP


func _build_right_pill(entry: Dictionary, x: float, top: float, w: float, h: float) -> void:
	var ui := _ui()
	var pill := _make_chip_rect()
	pill.position = Vector2(x, top)
	pill.size     = Vector2(w, h)
	_chip_row.add_child(pill)
	_apply_chip_shader(pill, ui.cash_pill_col("top"), ui.cash_pill_col("bot"),
			ui.cash_pill_col("top"), h * 0.5, true)

	var text_x := x
	var text_w := w
	var icon_w := _right_icon_width(entry)
	if icon_w > 0.0:
		var icon := TextureRect.new()
		icon.texture        = _resolve_icon(entry)
		icon.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode   = TextureRect.STRETCH_SCALE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter   = Control.MOUSE_FILTER_IGNORE
		icon.size     = Vector2(icon_w, CASH_ICON_H)
		icon.position = Vector2(x + CASH_PAD_H * 0.5, top + (h - CASH_ICON_H) * 0.5)
		_chip_row.add_child(icon)
		text_x = x + CASH_PAD_H * 0.5 + icon_w + CASH_ICON_GAP
		text_w = w - (text_x - x) - CASH_PAD_H

	var lbl := Label.new()
	lbl.text = String(entry.get("text", ""))
	lbl.add_theme_font_override("font", ui.font("name"))
	lbl.add_theme_font_size_override("font_size", CASH_FONT_SIZE)
	lbl.add_theme_color_override("font_color", ui.cash_pill_col("fg"))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.position = Vector2(text_x, top)
	lbl.size = Vector2(text_w, h)
	_chip_row.add_child(lbl)


func _resolve_icon(entry: Dictionary) -> Texture2D:
	if entry.has("icon") and entry["icon"] is Texture2D:
		return entry["icon"]
	var sprite_name := String(entry.get("sprite", ""))
	if sprite_name != "":
		return sprite_icon(sprite_name)
	var path := String(entry.get("icon_path", ""))
	if path != "" and ResourceLoader.exists(path):
		return load(path)
	return null


# ============================================================
# OVERWORLD SPRITE -> PORTRAIT / CHIP ICON
# ============================================================
# Takes the idle-down frame (grid cell 0,0 of the 4x4 sheet - see
# SpriteSheetLoader.FRAME_MAP) and trims it to its opaque pixels, so a portrait is
# the character and not the transparent padding around them. Without the trim
# every icon would render small and off-centre inside its 64x64 cell.
static func sprite_icon(sprite_name: String) -> Texture2D:
	if _sprite_icon_cache.has(sprite_name):
		return _sprite_icon_cache[sprite_name]

	# A full res:// path is taken as-is: an owned Pokémon's portrait is its overworld sheet
	# (OverworldPokemonData.sheet_path), which is the same 4x4 layout with down-idle at 0,0.
	var path := sprite_name if sprite_name.begins_with("res://") else SPRITE_DIR + sprite_name + ".png"
	if not ResourceLoader.exists(path):
		_sprite_icon_cache[sprite_name] = null
		return null

	var sheet: Texture2D = load(path)
	if sheet == null:
		_sprite_icon_cache[sprite_name] = null
		return null

	var frame_w := sheet.get_width() / 4.0
	var frame_h := sheet.get_height() / 4.0
	var region := Rect2(0, 0, frame_w, frame_h)

	# Trim to the opaque bounds of that frame. get_image() can fail on some import
	# settings, in which case the untrimmed frame is a fine fallback.
	var img := sheet.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var min_x := int(frame_w)
		var max_x := -1
		var min_y := int(frame_h)
		var max_y := -1
		for y in int(frame_h):
			for x in int(frame_w):
				if img.get_pixel(x, y).a > 0.03:
					min_x = mini(min_x, x)
					max_x = maxi(max_x, x)
					min_y = mini(min_y, y)
					max_y = maxi(max_y, y)
		if max_x >= min_x and max_y >= min_y:
			region = Rect2(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)

	var atlas := AtlasTexture.new()
	atlas.atlas  = sheet
	atlas.region = region
	_sprite_icon_cache[sprite_name] = atlas
	return atlas


# ============================================================
# BODY TEXT
# ============================================================
# Always set body text through here rather than touching label.text - this is what
# grows the box to fit a long line, and steps the font down when even the tallest
# box would not hold it.
#
# Body text is SENTENCE CASE. Do not to_upper() it: uppercase is for labels,
# buttons, titles and names, and dialogue is the thing the player actually reads.
# ============================================================
# DIALOGUE TOKENS
# ============================================================
# Authored dialogue may carry tokens that only resolve at the moment the line is
# shown. They are substituted HERE, in the one funnel every message in the game
# passes through, so no caller and no map script has to know they exist:
#
#     "Good [TIME]! How's it going [NAME]?"  ->  "Good Morning! How's it going Olly?"
#
# Write them in the `says` blocks of NPC_and_Opponent_Data/Characters/*.json.
#
#   [TIME]  the time of day, capitalised   -> Morning / Afternoon / Evening / Night
#           (Bedtime reads as Night: "Good Night", never "Good Bedtime")
#   [time]  the same, lowercase, for mid-sentence use ("see you in the [time]")
#   [NAME]  the player's trainer name
#
# TWO RULES THIS MUST KEEP:
#
#   1. Substitute BEFORE the RichTextLabel sees the string. A token is
#      syntactically a bbcode tag, so anything left unresolved is swallowed by
#      the parser and takes the rest of the line with it.
#   2. An UNKNOWN token is left exactly as written. A typo must show up as a
#      visible "[TIEM]" in game, never as a blanked-out line of dialogue.
#
# Adding a token is one entry in _resolve_tokens(). Keep the list short - every
# token is another thing the writer has to remember.
const TOKEN_TIME_UPPER := "[TIME]"
const TOKEN_TIME_LOWER := "[time]"
const TOKEN_NAME       := "[NAME]"

## Replaces every known dialogue token in `text`. Unknown tokens pass through
## untouched. Each lookup is skipped entirely unless its token is present, so a
## line with no tokens costs one `contains()` per token and no file I/O.
func _resolve_tokens(text: String) -> String:
	if not text.contains("["):
		return text

	var out := text
	if out.contains(TOKEN_TIME_UPPER) or out.contains(TOKEN_TIME_LOWER):
		# GameState.get_time() already returns "Morning"/"Afternoon"/"Evening"/"Night".
		var tod := GameState.get_time()
		if tod == "Bedtime":
			tod = "Night"
		out = out.replace(TOKEN_TIME_UPPER, tod)
		out = out.replace(TOKEN_TIME_LOWER, tod.to_lower())

	if out.contains(TOKEN_NAME):
		var pname := GameState.get_player_name()
		# A save with no name yet must not leave a hole mid-sentence.
		if pname == "":
			pname = "Trainer"
		out = out.replace(TOKEN_NAME, pname)

	return out


## `retype` is false only for the internal re-layout paths (a variant switch, a panel move), which
## re-run this with the text that is already on screen. Restarting the typewriter there would rewind
## a message the player is half-way through reading.
func set_body_text(text: String, max_font_size: int = -1, retype: bool = true) -> void:
	# Dialogue tokens ([TIME], [NAME]) resolve here, before anything measures or
	# parses the string - see _resolve_tokens() above. The RESOLVED text is what
	# gets cached, so a relayout never re-substitutes.
	text = _resolve_tokens(text)
	# ISSUE #553: card names are upper-cased into messages ("VULPIX δ" -> "VULPIX Δ"), and the
	# capital Δ is a plain triangle in Chakra Petch. No card text uses a capital delta, so put the
	# Delta Species δ back (the system font fallback draws it).
	if text.contains("Δ"):
		text = text.replace("Δ", "δ")
	_body_text = text
	_body_ceiling = max_font_size

	var measured := _measure_for(text, max_font_size)
	var plain: String = measured["plain"]
	var size: int = measured["size"]

	_panel_height = float(measured["height"])
	_apply_body_font(size)

	# The system variant centres its text. Doing it here rather than asking the
	# callers keeps "which variant centres" in one place; an existing [center] tag
	# from a caller is harmless inside it.
	label.text = ("[center]%s[/center]" % text) if _system_variant else text

	_layout_panel()
	_place_body_label(plain, size)

	if retype:
		_start_typing()
	else:
		_preserve_typing()


## How tall the panel would be for this text, and at what font size, worked out without touching
## anything on screen. set_body_text() lays out from this, and PhoneCall asks it AHEAD of the call
## so it can park the phone a fixed distance above the tallest box the call will ever show. One
## copy of the sizing rule, so the two can never disagree.
##
## `text` must already have had its tokens resolved - set_body_text() does that before it calls in.
func _measure_for(text: String, max_font_size: int) -> Dictionary:
	var ceiling: int = max_font_size
	if ceiling <= 0:
		ceiling = _body_font_size
	if ceiling <= 0:
		ceiling = SYS_FONT_SIZE if _system_variant else BODY_FONT_SIZE
	var plain := _strip_bbcode(text)

	# Wrap width does not depend on the panel's height, so it can be worked out
	# before anything is laid out.
	var wrap_w := (_box_r() - _box_l()) - _pad_side() * 2.0 - _pad_l - _pad_r
	var chrome_h := _pad_top() + _pad_bottom() + _button_block_h()

	# Grow the box to the text; if even PANEL_MAX_H will not hold it, shrink the font.
	var size := ceiling
	var text_h := _measured_text_height(plain, wrap_w, size)
	while size > BODY_MIN_FONT and chrome_h + text_h > PANEL_MAX_H:
		size -= 1
		text_h = _measured_text_height(plain, wrap_w, size)

	return {
		"plain": plain,
		"size": size,
		"height": clampf(chrome_h + text_h, _panel_min_height, PANEL_MAX_H),
	}


## The height this text WOULD make the panel, without showing it. The box's top edge is
## PANEL_BOTTOM_Y minus this, which is what anything positioning itself above the box needs.
func measure_panel_height(text: String, max_font_size: int = -1) -> float:
	return float(_measure_for(_resolve_tokens(text), max_font_size)["height"])


# ============================================================
# TYPEWRITER
# ============================================================

## Begins revealing the current body text one letter at a time. Called by every set_body_text(),
## which is the single funnel every message in the game goes through - overworld, NPC, opponent,
## system and in-match alike.
func _start_typing() -> void:
	if label == null:
		return
	_type_total = label.get_total_character_count()
	_type_progress = 0.0
	# The blip counter restarts with the line rather than carrying over, so the first
	# letter of every message ticks. A message that opens on silence reads as a
	# dropped sound, not as a pause.
	_blip_countdown = 0.0
	_blip_last_time = 0.0
	_build_pauses()
	_pause_cursor = 0
	_pause_left = 0.0
	# 0.0 is reduce motion (and any future "instant" preset): show the line whole.
	if _letter_delay() <= 0.0 or _type_total <= 0:
		finish_typing()
		return
	_typing = true
	label.visible_characters = 0
	set_process(true)


## A re-layout with the same text. The character COUNT can change (a variant switch re-wraps the
## bbcode), so the cap is re-read, but the progress is kept exactly where it was.
func _preserve_typing() -> void:
	if label == null:
		return
	_type_total = label.get_total_character_count()
	_build_pauses()
	_pause_cursor = 0
	while _pause_cursor < _pause_at.size() and _pause_at[_pause_cursor] <= int(_type_progress):
		_pause_cursor += 1
	if not _typing:
		label.visible_characters = -1
		return
	label.visible_characters = mini(int(_type_progress), _type_total)


## Finds every mid-line sentence break in the label's parsed text and records the visible_characters
## count at which the reveal should hold: just after the punctuation (and any closing quote/bracket),
## and only when whitespace and then more text follow - so the last sentence never pauses.
func _build_pauses() -> void:
	_pause_at.clear()
	_pause_scale.clear()
	# Only SPEECH pauses for breath: a box with a speaker's name pill (NPCs, opponents,
	# shopkeepers, cutscene characters, phone callers, the outro's closing line). The game's
	# own voice -- system boxes, signs, gift notices, every in-match message -- types straight
	# through.
	if _system_variant or _name_text == "":
		return
	var parsed := label.get_parsed_text()
	# visible_characters indexes the parsed text; if this build does not count newlines, drop them
	# so the positions still line up.
	if parsed.length() != _type_total:
		parsed = parsed.replace("\n", "")
	var n := parsed.length()
	var i := 0
	while i < n:
		if PAUSE_PUNCTUATION.contains(parsed[i]) or parsed[i] == ",":
			# Count the sentence marks in the run: none = a comma's short beat, one = a full beat,
			# two or more (or a "…") = the long beat.
			var marks := 0
			if PAUSE_PUNCTUATION.contains(parsed[i]):
				marks = 2 if parsed[i] == "…" else 1
			var j := i
			while j + 1 < n and (PAUSE_PUNCTUATION.contains(parsed[j + 1]) or parsed[j + 1] == "," \
					or PAUSE_CLOSERS.contains(parsed[j + 1])):
				j += 1
				if PAUSE_PUNCTUATION.contains(parsed[j]):
					marks += 2 if parsed[j] == "…" else 1
			if j + 1 < n and (parsed[j + 1] == " " or parsed[j + 1] == "\n") \
					and not parsed.substr(j + 1).strip_edges().is_empty():
				_pause_at.append(j + 1)
				if marks >= 2:
					_pause_scale.append(MULTI_MARK_PAUSE_FRACTION)
				elif marks == 1:
					_pause_scale.append(1.0)
				else:
					_pause_scale.append(COMMA_PAUSE_FRACTION)
			i = j
		i += 1


func _process(delta: float) -> void:
	if not _typing:
		set_process(false)
		return
	var delay := _letter_delay()
	if delay <= 0.0:
		finish_typing()
		return
	# Holding on a punctuation beat. Any time left over from the frame that ends it carries straight
	# into the letters, so the pause costs exactly its length.
	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left > 0.0:
			return
		delta = -_pause_left
		_pause_left = 0.0
	var before := int(_type_progress)
	_type_progress += delta / delay
	if _pause_cursor < _pause_at.size() and int(_type_progress) >= _pause_at[_pause_cursor]:
		_type_progress = float(_pause_at[_pause_cursor])
		_pause_left = _punctuation_pause() * _pause_scale[_pause_cursor]
		_pause_cursor += 1
	if int(_type_progress) >= _type_total:
		# The blip for the last few letters still owes itself; play it before the line
		# snaps whole, so a short message is never revealed in total silence.
		_tick_blip(_type_total - before)
		finish_typing()
	else:
		label.visible_characters = int(_type_progress)
		_tick_blip(int(_type_progress) - before)


## Counts `letters` off the blip cadence and plays the sample each time it runs out.
## Counting letters rather than seconds is what makes the tick follow the player's
## Animation-speed option for free — faster text, faster blips.
##
## Silent unless set_voice() has armed a speaker, which is how every system box,
## in-match message, sign and TV stays quiet without its caller doing anything.
func _tick_blip(letters: int) -> void:
	if _voice_sprite == "" or letters <= 0:
		return
	_blip_countdown -= float(letters)
	if _blip_countdown > 0.0:
		return
	# Reset from zero rather than adding the interval back on: a frame that revealed
	# a whole clause at once owes ONE blip, not eight queued up to fire in a burst.
	_blip_countdown = maxf(BLIP_EVERY_LETTERS / _voice_rate, 1.0)
	# The floor is in real time, so it holds regardless of how many letters a single
	# frame happened to turn over.
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - _blip_last_time < BLIP_MIN_GAP:
		return
	_blip_last_time = now
	var loop := Engine.get_main_loop()
	if loop == null:
		return
	var sound = loop.get_root().get_node_or_null("/root/SoundManagerScript")
	if sound != null:
		sound.play_speech_blip(_voice_pitch)


## True while letters are still landing. The advance handlers ask this so the first click or key
## press finishes the line instead of dismissing a message that has not been read yet.
func is_typing() -> bool:
	return _typing


## True while the reveal is holding on a punctuation beat. Still is_typing() (a click finishes the
## line), but nothing is being said - the phone call closes the caller's mouth on this.
func is_pausing() -> bool:
	return _typing and _pause_left > 0.0


## Reveals the rest of the line immediately.
func finish_typing() -> void:
	_typing = false
	_pause_left = 0.0
	set_process(false)
	if label != null:
		label.visible_characters = -1


## The one call an advance handler needs: if the box is still typing, finish the line and report
## that the input was spent on that. Returns false when there was nothing to skip, in which case the
## caller carries on and dismisses the box as it always did.
func advance_consumed() -> bool:
	if visible and _typing:
		finish_typing()
		return true
	return false


## Seconds per letter. Read fresh every frame so a change in Options applies to a live box, and
## reached through the main loop rather than the GameState identifier for the same reason _ui() is -
## a box is routinely configured before it is in the tree.
func _letter_delay() -> float:
	var loop := Engine.get_main_loop()
	if loop == null:
		return 0.0
	var gs = loop.get_root().get_node_or_null("/root/GameState")
	if gs == null:
		return 0.0
	return float(gs.text_letter_delay)


## Seconds a mid-line punctuation beat holds for, already scaled to the player's text speed.
func _punctuation_pause() -> float:
	var loop := Engine.get_main_loop()
	if loop == null:
		return 0.0
	var gs = loop.get_root().get_node_or_null("/root/GameState")
	if gs == null:
		return 0.0
	return float(gs.text_punctuation_pause)


func _apply_body_font(size: int) -> void:
	if label == null:
		return
	var ui := _ui()
	var font: Font = ui.font_card("body")
	label.add_theme_font_override("normal_font",  font)
	label.add_theme_font_override("bold_font",    font)
	label.add_theme_font_override("italics_font", font)
	label.add_theme_font_size_override("normal_font_size",  size)
	label.add_theme_font_size_override("bold_font_size",    size)
	label.add_theme_font_size_override("italics_font_size", size)
	label.add_theme_color_override("default_color", ui.msgbox_col("ink"))
	label.add_theme_constant_override("line_separation", _line_gap(size))


# Extra leading needed to hit the variant's line-height ratio. Baloo 2 (trimmed to 1.25em) packs
# its lines tighter than 1.5, so this is the DIFFERENCE rather than the whole
# value - and _measured_text_height() adds the same figure per gap, which is what
# keeps the vertical centring honest.
func _line_gap(size: int) -> int:
	var ratio: float = SYS_LINE_HEIGHT if _system_variant else BODY_LINE_HEIGHT
	var natural: float = _ui().font_card("body").get_height(size)
	return maxi(0, int(round(float(size) * ratio - natural)))


# BBCode tags are markup, not glyphs - measuring them would over-estimate the width
# and shrink text that would actually have fitted.
func _strip_bbcode(text: String) -> String:
	return RegEx.create_from_string("\\[[^\\]]*\\]").sub(text, "", true)


# Centre the body text vertically by MEASURING it and placing the label, rather
# than leaving it to RichTextLabel.fit_content inside a centred VBox. fit_content's
# content height is recomputed lazily, so on the frame a box is shown it still
# reads ~0: a VBox then centres a zero-height label and the text hangs DOWN from
# the middle of the panel. One deterministic measurement avoids that.
func _place_body_label(plain: String, size: int) -> void:
	if _text_box == null or label == null:
		return
	var wrap_w  := _text_box.offset_right  - _text_box.offset_left
	var avail_h := _text_box.offset_bottom - _text_box.offset_top
	var h := _measured_text_height(plain, wrap_w, size)
	label.position = Vector2(0.0, maxf(0.0, (avail_h - h) * 0.5))
	label.size     = Vector2(wrap_w, minf(h, avail_h))


# Height of `plain` once wrapped to `wrap_w` at `size`, INCLUDING the line spacing.
# get_multiline_string_size() knows nothing about the line_separation theme
# constant, so a two-line message would otherwise measure short and centre high.
func _measured_text_height(plain: String, wrap_w: float, size: int) -> float:
	var font: Font = _ui().font_card("body")
	if font == null or plain == "":
		return 0.0
	var block: float = font.get_multiline_string_size(
		plain, HORIZONTAL_ALIGNMENT_LEFT, wrap_w, size).y
	var line_h: float = font.get_height(size)
	var lines: int = 1 if line_h <= 0.0 else maxi(1, int(round(block / line_h)))
	return block + float(_line_gap(size) * (lines - 1))


# ============================================================
# SHOWING
# ============================================================



# NOT get_node("/root/UITheme"): configure() runs BEFORE the box is added to a
# scene, and a node outside the tree cannot resolve an absolute path. Reached
# through the main loop instead, exactly as UIKit does.
func _ui() -> Node:
	return Engine.get_main_loop().get_root().get_node_or_null("/root/UITheme")


# The caret's bob is a Tween, and a Tween needs the node in the tree. Boxes are
# routinely configured and put into "ok" mode before being added to a scene, so
# the bob is armed here rather than only at set_mode() time.
func _enter_tree() -> void:
	if _caret != null and _caret.visible:
		_set_caret_visible(true)


# The advance caret is the speaker's colour on a character box. On a system box
# there is no speaker, so it takes the UI accent - which is also exactly what the
# in-match "match" theme's base colour already is, so nothing in a match changes.
func _caret_colour() -> Color:
	if _system_variant:
		return _ui().col("accent")
	return MessageBoxTheme.chip_color(_theme_key, 0)

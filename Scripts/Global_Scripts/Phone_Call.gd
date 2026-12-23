class_name PhoneCall
extends CanvasLayer

# ============================================================
# PHONE CALL — the video-call cutscene
# ============================================================
# A phone rises from the bottom of the screen, connects, and somebody talks to the player through
# it.
#
#   PHONE        the handset art. Expected to stay the same, but it is a config field so a
#                character can call from a different model later.
#   CHARACTER    the caller: ONE picture, Talking_Sprites/Characters/<Character>/<Character>_<Clothes>.png
#                (their full sprite), with talking mouths laid over it from Talking_Sprites/Mouths/ -
#                see THE CALLER.
#   BACKGROUND   whatever is behind them, from Talking_Sprites/Backgrounds/. Also one name.
#
# Every call is a Dictionary (or an entry in Phone_Calls.json), so a new call is data, not code:
#
#     var call := PhoneCall.play_from_data(self, "intro_call_new")
#     await call.finished
#
# ── THE SCREEN IS A HOLE IN THE PHONE ────────────────────────
# The phone art has a TRANSPARENT rectangle where its screen is, and the caller and background are
# drawn BEHIND it through that hole.
#
# Layering, back to front: background, caller, phone, the connecting cover (inside the screen only),
# and the message box over everything.
#
# ── THE MOUTH ────────────────────────────────────────────────
# Three frames - shut, half open, open - played as a ping-pong, 1-2-3-2-1-2-3-2..., so the mouth just opens and
# closes, the same as the old talking heads.
#
# ── AUTO-ADVANCING CALLS ─────────────────────────────────────
# `auto_advance` is for a call that plays over a cutscene the player is not driving — the taxi
# intro.
# ============================================================

signal finished

const SPRITE_DIR     := "res://Image_Assets/Character_Sprites/Talking_Sprites/"
const CHARACTER_DIR  := SPRITE_DIR + "Characters/"   # <Character>/<Character>_<Clothes>.png
const MOUTH_DIR      := SPRITE_DIR + "Mouths/"       # <Character>_<Clothes>_Mouth_1.png, _2, _3
const PHONE_DIR      := SPRITE_DIR + "Phones/"
const BACKGROUND_DIR := SPRITE_DIR + "Backgrounds/"
const DATA_PATH      := "res://NPC_and_Opponent_Data/Phone_Calls.json"

# ─── TWEAKABLE: how much of the caller the screen shows ────────────────────────
# From the top of their visible pixels down. 0.36 crops off the bottom 64%, leaving the head and
# shoulders a video call frames.
const SHOW_FRACTION : float = 0.36

# Reference screen.
const SCREEN_W : float = 1920.0
const SCREEN_H : float = 1080.0

# ─── TWEAKABLE: the phone on screen ──────────────────────────────────────────
# The art is 39x62 pixel art, so this is a big multiplier.
const PHONE_SCALE    : float = 7.0
const PHONE_CENTRE_X : float = 290.0    # left of centre, clear of the road the taxi drives down
# Where the phone rests is MEASURED, not fixed: its bottom edge sits PHONE_BOTTOM_GAP above the
# message box's top edge.
const PHONE_BOTTOM_GAP : float = 5.0
const PHONE_TOP_Y_MIN  : float = 20.0
# How far below the bottom of the screen it starts and returns to.
const PHONE_OFFSCREEN_PAD : float = 60.0

# What counts as "the head" when there is no mouth to centre on - the top of the shown slice, as a
# fraction of its height.
const SPRITE_HEAD_BAND  : float = 0.333

# ─── TWEAKABLE: the mouth ────────────────────────────────────────────────────
const MOUTH_FRAME_TIME : float = 0.06  # seconds per frame while talking

# ─── TWEAKABLE: the sequence ─────────────────────────────────────────────────
# The phone FLIES in and out: short, and with an overshoot at each end - it sails a little past its
# resting place and settles back, and it dips upward before dropping away.
#
# The overshoot is an explicit PIXEL figure rather than Tween.TRANS_BACK, whose overshoot is a
# fraction of the DISTANCE TRAVELLED - and this phone travels 830px, which came out as an 83px
# bounce: a pogo stick rather than a flourish.
const PHONE_OVERSHOOT   : float = 18.0   # px past the resting place at each end of the flight
const SLIDE_IN_TIME     : float = 0.45   # phone flies in from the bottom
const CONNECT_HOLD      : float = 0.21   # spinner sits on the screen before it connects
const SPINNER_FADE      : float = 0.30   # spinner + word fade out, then the screen drops
const SCREEN_DROP_TIME  : float = 0.70   # the cover slides DOWN out of the screen, revealing them
const FIRST_FRAME_HOLD  : float = 0.40   # the caller sits there before the first line
# Hanging up mirrors the two above: the cover slides back up at the phone's own arrival speed and
# "Disconnecting…" holds for as long as "Connecting…" did.
const HANGUP_RISE_TIME  : float = 0.43   # the cover slides back UP over them at the end
const HANGUP_HOLD       : float = 0.25   # "Disconnecting…" sits there
const SLIDE_OUT_TIME    : float = 0.38   # phone flies off the bottom

# Auto-advance pacing.
#
# PER_CHAR is the reading rate: 0.036 is about 28 characters a second, brisk but comfortable for
# conversational dialogue.
## A mid-call item reveal (_play_reveal): the phone's brightness while the item is up
## (1.0 = untouched, 0.0 = black) and how long it takes to dim and come back.
const REVEAL_PHONE_DIM : float = 0.45
const REVEAL_DIM_TIME  : float = 0.25

const AUTO_HOLD_PER_CHAR : float = 0.036
const AUTO_HOLD_MIN      : float = 1.60
const AUTO_HOLD_MAX      : float = 9.00

# ─── TWEAKABLE: the connecting cover ─────────────────────────────────────────
# A slight vertical gradient rather than flat black, so a switched-off screen still reads as glass.
const COVER_TOP_COLOUR : Color = Color(0.16, 0.16, 0.18, 1.0)
const COVER_BOT_COLOUR : Color = Color(0.04, 0.04, 0.05, 1.0)
const SPINNER_SIZE     : float = 0.20    # fraction of the screen's WIDTH
const SPINNER_SPIN_TIME: float = 1.0     # one full turn, matching MenuLoadingOverlay
const COVER_LABEL_SIZE : int   = 16
const COVER_LABEL_GAP  : float = 0.055   # fraction of the screen's height, spinner to word
const CONNECT_WORD     : String = "Connecting…"
const HANGUP_WORD      : String = "Disconnecting…"
# How long the connecting/disconnecting screen takes to appear over the black, and how long the
# screen sits BLACK - switched off - before the phone flies away at the end.
const CONNECT_FADE_IN  : float = 0.22
const SCREEN_BLACK_HOLD: float = 0.30

# ─── TWEAKABLE: the caller's name pill, in the corner of the screen ─────────────────────
# The translucent chip a video-call app puts over the picture.
const NAME_PILL_ALPHA  : float = 0.72
const NAME_PILL_SIZE   : int   = 12
const NAME_PILL_PAD_X  : float = 10.0
const NAME_PILL_PAD_Y  : float = 4.0
const NAME_PILL_INSET  : float = 8.0     # from the screen's bottom-right corner
const NAME_PILL_RADIUS : int   = 8

# The four steps the screen-finding flood fill walks.
const FILL_NEIGHBOURS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

# The call's layer.
const CALL_LAYER : int = 180

# ─── Config, with the defaults every call inherits ───────────────────────────
var _speaker: String = ""
var _speaker_sprite: String = ""     # overworld sprite name for the name pill's portrait, optional
var _colour: String = ""             # message-box theme key
var _phone_name: String = "iPhone4"
var _character: String = ""         # the folder under Characters/
var _clothes: String = ""            # the outfit, e.g. "Dress" for Ellie/Ellie_Dress.png
var _background_name: String = ""
var _lines: Array = []
var _auto_advance: bool = false
var _screen_name: String = ""        # the pill over the picture; "" hides it
var _sprite_name: String = ""        # the caller's file name, no extension: "Ellie_Dress"
var _still: bool = false             # a caller with no talking picture (see _load_caller_sprite)
var _flip: bool = true               # most sprites face LEFT; flipped, they face into the call

# ─── Nodes ───────────────────────────────────────────────────────────────────
var _blocker: Control = null
var _rig: Control = null             # the phone assembly; this is what slides
var _screen: Control = null          # clipped to the hole in the phone
var _bg: TextureRect = null
var _mouth: TextureRect = null       # the mouth frames, laid exactly over the caller
var _picture: Control = null         # the caller + their background, faded in as one
var _cover: Control = null           # the phone's own screen, a child of _screen so it clips too
var _connect_ui: Control = null      # the gradient + spinner + word, faded in over the black
var _spinner: ColorRect = null
var _cover_label: Label = null
var _name_pill: PanelContainer = null
var _spinner_tween: Tween = null
var _box: DynamicMessageBox = null

# ─── State ───────────────────────────────────────────────────────────────────
var _frames: Array[Texture2D] = []          # the MOUTH frames currently being cycled
var _neutral_frames: Array[Texture2D] = []  # the caller's ordinary mouth set
var _emotion_looks: Dictionary = {}         # emotion -> its mouth set (the neutral one if none drawn)
var _show: Rect2 = Rect2()                  # the slice of the caller's canvas the screen shows
var _sprite_size: Vector2 = Vector2.ZERO    # the caller's canvas; every mouth frame must match it
var _screen_size: Vector2 = Vector2.ZERO    # the hole
var _frame_order: PackedInt32Array = PackedInt32Array()
var _frame_step: int = 0
var _mouth_timer: float = 0.0
var _screen_rect: Rect2 = Rect2()    # the hole, in RIG-LOCAL pixels
var _phone_size: Vector2 = Vector2.ZERO
var _rest_y: float = 0.0             # where the rig comes to rest, measured off the message box
var _advance_pressed: bool = false   # set by _input, consumed by the line loop
var _playing: bool = false
var _finished: bool = false


## True once the call is over. A caller that means to `await call.finished` MUST check this first:
## the call frees itself the moment it emits, so awaiting a call that has already ended would wait
## for a signal that never comes again.
func is_finished() -> bool:
	return _finished


# ============================================================
# ENTRY POINTS
# ============================================================

## Plays a call defined inline.
static func play_call(host: Node, config: Dictionary) -> PhoneCall:
	var call := PhoneCall.new()
	call.configure(config)
	host.add_child(call)
	call.play()
	return call


## Plays a call by its id in Phone_Calls.json.
static func play_from_data(host: Node, call_id: String) -> PhoneCall:
	var config := load_call_data(call_id)
	if config.is_empty():
		push_warning("PhoneCall: no call '%s' in %s" % [call_id, DATA_PATH])
		return null
	PhoneLog.note_call(config)
	return play_call(host, config)


## One entry out of Phone_Calls.json.
static func load_call_data(call_id: String) -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("PhoneCall: %s is missing" % DATA_PATH)
		return {}
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("PhoneCall: %s is not a JSON object" % DATA_PATH)
		return {}
	var entry = parsed.get(call_id, null)
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


## Every field is optional except `lines` and `caller`.
##
##   speaker      name on the message box's pill. "" gives the system box instead.
##   character    the caller's folder under Talking_Sprites/Characters/, e.g. "Ellie"
##   clothes      the outfit: "Dress" loads Characters/Ellie/Ellie_Dress.png ("Ellie_Dress" works too)
##   sprite       name the caller's file outright instead (no extension), if it breaks the pattern
##   flip         false for a sprite that already faces right. Default true.
##   background   what is behind them, from Talking_Sprites/Backgrounds/
##   phone        the handset art from Talking_Sprites/Phones/, default iPhone4
##   colour       message_colour key, as an NPC carries
##   pill_sprite  overworld sprite name for the pill's portrait, if they have one yet
##   auto_advance true = timed, input-proof. Default false = an ordinary click-to-advance box.
##   screen_rect  [x, y, w, h] in the PHONE ART's own pixels, for a phone with an opaque screen
func configure(config: Dictionary) -> void:
	_speaker         = String(config.get("speaker", ""))
	_speaker_sprite  = String(config.get("pill_sprite", ""))
	_colour          = String(config.get("colour", ""))
	_phone_name      = String(config.get("phone", "iPhone4"))
	_character       = String(config.get("character", ""))
	_clothes         = String(config.get("clothes", ""))
	# Forgiving of the full file name, since that is what sits in the character's folder.
	if _character != "" and _clothes.begins_with(_character + "_"):
		_clothes = _clothes.substr(_character.length() + 1)
	_background_name = String(config.get("background", ""))
	_lines           = config.get("lines", [])
	_auto_advance    = bool(config.get("auto_advance", false))
	# Defaults to the speaker's name: the pill in the corner of the picture is how a video call says
	# who is on it, so a call that names a speaker gets one without asking.
	_screen_name     = String(config.get("screen_name", _speaker))
	if config.has("screen_rect"):
		var r: Array = config["screen_rect"]
		if r.size() == 4:
			_screen_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	_sprite_name = String(config.get("sprite", "%s_%s" % [_character, _clothes]))
	_flip        = bool(config.get("flip", true))

# ============================================================
# BUILD
# ============================================================

func _ready() -> void:
	layer = CALL_LAYER
	_build()


func _build() -> void:
	# The blocker only eats input on an auto-advancing call; a normal call wants its clicks.
	_blocker = Control.new()
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP if _auto_advance else Control.MOUSE_FILTER_IGNORE
	add_child(_blocker)

	var phone_tex: Texture2D = _load_art(PHONE_DIR, _phone_name)
	if phone_tex == null:
		push_warning("PhoneCall: phone art '%s' not found" % _phone_name)
		return
	_phone_size = Vector2(phone_tex.get_width(), phone_tex.get_height()) * PHONE_SCALE

	# The hole in the handset, in the art's own pixels, scaled up to rig-local pixels.
	if _screen_rect.size == Vector2.ZERO:
		_screen_rect = _find_screen_rect(phone_tex)
	var hole := Rect2(_screen_rect.position * PHONE_SCALE, _screen_rect.size * PHONE_SCALE)

	_rig = Control.new()
	_rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.size = _phone_size
	# Whole pixels: the handset is 39px wide, so half of it is a fraction, and a phone on a half pixel
	# rasterises its hole one pixel off from the screen drawn behind it.
	_rig.position = Vector2(round(PHONE_CENTRE_X + UIKit.screen_extra().x * 0.5 - _phone_size.x * 0.5), _offscreen_y())
	add_child(_rig)

	# BLACK ALL THE WAY DOWN, behind everything and never moved.
	var backdrop := ColorRect.new()
	backdrop.color = Color.BLACK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.position = hole.position - Vector2.ONE * PHONE_SCALE
	backdrop.size = hole.size + Vector2.ONE * PHONE_SCALE * 2.0
	_rig.add_child(backdrop)

	# ── The screen: everything inside it is clipped to the hole ──
	_screen = Control.new()
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.clip_contents = true
	_screen.position = hole.position
	_screen.size = hole.size
	_rig.add_child(_screen)

	# One wrapper for the caller, their background and their name pill, so a single alpha fades the
	# whole picture up from that black as the screen slides away - rather than three nodes to keep
	# in step, and rather than the picture snapping on the instant it is uncovered.
	_picture = Control.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.position = Vector2.ZERO
	_picture.size = hole.size
	_picture.modulate.a = 0.0
	_screen.add_child(_picture)

	_build_background(hole.size)
	_build_caller(hole.size)
	_build_name_pill(hole.size)
	_build_cover(hole.size)

	# ── The handset itself, over the screen ──
	var phone_rect := TextureRect.new()
	phone_rect.texture = phone_tex
	phone_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	phone_rect.stretch_mode = TextureRect.STRETCH_SCALE
	phone_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone_rect.position = Vector2.ZERO
	phone_rect.size = _phone_size
	_rig.add_child(phone_rect)

	_build_message_box()
	_compute_rest_y()


## Where the phone comes to rest: its bottom edge PHONE_BOTTOM_GAP above the top of the message box.
##
## The box's height is not fixed - it grows with the text and is recomputed on every line - so a
## single resting place has to be measured against the TALLEST box the call will ever put up, or a
## long line would grow up behind the phone. measure_panel_height() answers that without showing
## anything, and the emotion tag is stripped first so what is measured is what will be typed.
func _compute_rest_y() -> void:
	if _box == null or _rig == null:
		return
	var tallest: float = 0.0
	for line in _lines:
		if line is Dictionary:
			continue  # a reveal step puts up MapManager's box, not this one
		var spoken := _split_emotion(String(line))
		tallest = maxf(tallest, _box.measure_panel_height(String(spoken["text"])))
	var box_top: float = (UIKit.screen_h() - DynamicMessageBox.PANEL_BOTTOM_INSET) - tallest
	_rest_y = maxf(PHONE_TOP_Y_MIN, box_top - PHONE_BOTTOM_GAP - _phone_size.y)


## Cover-fits the background into the screen: scaled until it fills both axes, then centred.
func _build_background(screen_size: Vector2) -> void:
	var tex: Texture2D = _load_art(BACKGROUND_DIR, _background_name)
	if tex == null:
		return
	_bg = TextureRect.new()
	_bg.texture = tex
	# EXPAND_IGNORE_SIZE or the layout clamps the rect back up to the texture's own size - see the
	# note on _build_caller(), where that bug was visible.
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var src := Vector2(tex.get_width(), tex.get_height())
	var scale: float = maxf(screen_size.x / src.x, screen_size.y / src.y)
	_bg.size = src * scale
	_bg.position = (screen_size - _bg.size) * 0.5
	_picture.add_child(_bg)


## The caller's name, over the bottom-right of the picture.
func _build_name_pill(screen_size: Vector2) -> void:
	if _screen_name == "":
		return
	_name_pill = PanelContainer.new()
	_name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var sb := StyleBoxFlat.new()
	sb.bg_color = _pill_colour()
	sb.set_corner_radius_all(NAME_PILL_RADIUS)
	sb.content_margin_left   = NAME_PILL_PAD_X
	sb.content_margin_right  = NAME_PILL_PAD_X
	sb.content_margin_top    = NAME_PILL_PAD_Y
	sb.content_margin_bottom = NAME_PILL_PAD_Y
	_name_pill.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	# The "name" role, not "small_label": it is the project's BOLD uppercase face, which is what a
	# name plate wants.
	UIKit.set_label(lbl, "name", _screen_name, "field_fg", NAME_PILL_SIZE)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_pill.add_child(lbl)
	_picture.add_child(_name_pill)

	# Sized from the TEXT rather than by waiting for the container to lay itself out: this runs during
	# _ready(), before the first frame, and a PanelContainer reports a zero minimum size until it has
	# been through one.
	var font: Font = lbl.get_theme_font("font")
	var text_w: float = float(NAME_PILL_SIZE)
	var text_h: float = float(NAME_PILL_SIZE)
	if font != null:
		var m := font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PILL_SIZE)
		text_w = m.x
		text_h = font.get_height(NAME_PILL_SIZE)
	var pill_size := Vector2(text_w + NAME_PILL_PAD_X * 2.0, text_h + NAME_PILL_PAD_Y * 2.0)
	_name_pill.size = pill_size
	_name_pill.position = screen_size - pill_size - Vector2(NAME_PILL_INSET, NAME_PILL_INSET)


## The caller's colour at pill strength.
func _pill_colour() -> Color:
	var col := MessageBoxTheme.chip_color(_colour if MessageBoxTheme.has_theme(_colour) else
		MessageBoxTheme.DEFAULT_THEME, 0)
	col.a = NAME_PILL_ALPHA
	return col


## The connecting screen.
func _build_cover(screen_size: Vector2) -> void:
	_cover = Control.new()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.position = Vector2.ZERO
	_cover.size = screen_size
	_screen.add_child(_cover)

	# THE SCREEN IS BLACK WHEN IT IS OFF. This layer is opaque for the whole call and never fades:
	# it is what makes the phone read as a switched-off handset while it flies in and out, rather
	# than as a window with something dimly behind it.
	var off := ColorRect.new()
	off.color = Color.BLACK
	off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	off.position = Vector2.ZERO
	off.size = screen_size
	_cover.add_child(off)

	# Everything that says "connecting" lives in one wrapper so a single alpha turns the whole
	# display on and off over that black - the glass gradient included, since a lit gradient is part
	# of what makes the screen look powered.
	_connect_ui = Control.new()
	_connect_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_connect_ui.position = Vector2.ZERO
	_connect_ui.size = screen_size
	_connect_ui.modulate.a = 0.0
	_cover.add_child(_connect_ui)

	var grad := Gradient.new()
	grad.set_color(0, COVER_TOP_COLOUR)
	grad.set_color(1, COVER_BOT_COLOUR)
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to   = Vector2(0.0, 1.0)
	grad_tex.width  = int(screen_size.x)
	grad_tex.height = int(screen_size.y)

	var glass := TextureRect.new()
	glass.texture = grad_tex
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.stretch_mode = TextureRect.STRETCH_SCALE
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.size = screen_size
	_connect_ui.add_child(glass)

	# The same spinning accent square the asset-loading overlays use (MenuLoadingOverlay), sized to
	# the phone screen rather than to a menu box.
	var spin_px: float = screen_size.x * SPINNER_SIZE
	_spinner = ColorRect.new()
	_spinner.color = UITheme.col_a("accent", 0.9)
	_spinner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spinner.size = Vector2(spin_px, spin_px)
	_spinner.pivot_offset = _spinner.size * 0.5
	_spinner.position = Vector2(
		(screen_size.x - spin_px) * 0.5,
		screen_size.y * 0.5 - spin_px * 0.75)
	_connect_ui.add_child(_spinner)

	_cover_label = Label.new()
	UIKit.set_label(_cover_label, "small_label", CONNECT_WORD, "field_fg", COVER_LABEL_SIZE)
	_cover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover_label.size = Vector2(screen_size.x, 0.0)
	_cover_label.position = Vector2(
		0.0, _spinner.position.y + spin_px + screen_size.y * COVER_LABEL_GAP)
	_connect_ui.add_child(_cover_label)


## Fades the whole picture - caller, background and name pill - up from the black behind it, or back
## down into it.
##
## It is never a snap, and it is never left half-way: the picture is only ever brought up while the
## screen is sliding away to reveal it, and only ever taken down while the screen is sliding back
## over it, so the fade rides the movement instead of being a second thing to notice.
##
## Fading is also the only honest way to do this. `modulate` applies to each child SEPARATELY, so
## while the rig fades in at, say, 50%, the cover over the caller is 50% transparent too and the
## caller shows straight through it - which is precisely what an unconnected phone must not do.
func _fade_picture(to: float, seconds: float) -> Tween:
	var t := create_tween()
	t.tween_property(_picture, "modulate:a", to, seconds)
	return t


## The call's own message box.
func _build_message_box() -> void:
	var built := MessageBoxHelper.build(138.0, -1, false)
	_box = built["root"]
	if _speaker == "":
		_box.show_as_plain()
	else:
		# The caller's COLOUR but not their name: a call already says who is speaking, in the pill
		# over the picture, and a second name pill on the box repeats it a foot lower.
		_box.apply_theme(_colour)
		if _screen_name == "":
			_box.set_name_pill(_speaker, _speaker_sprite)
		# Outside the name-pill branch on purpose: a call that shows its caller's name
		# over the picture instead of on the box is still that caller speaking, and the
		# voice follows the speaker, not the pill.
		#
		# pill_sprite is OPTIONAL and most calls leave it out - a video call already says
		# who is on it with the pill over the picture, so it has no overworld portrait to
		# name.
		_box.set_voice(_speaker_sprite if _speaker_sprite != "" else "%s_%s" % [_character, _clothes])
	_box.set_mode("ok")
	# A timed call cannot be advanced, so it must not show the caret that says it can.
	if _auto_advance:
		_box.show_advance_caret(false)
	_box.visible = false
	add_child(_box)


# ============================================================
# THE SEQUENCE
# ============================================================

## Rings, connects, talks, hangs up, leaves.
func play() -> void:
	# One frame before anything happens. play_call() starts the call in the same breath as creating
	# it, so without this a caller doing `await call.finished` would not have reached its await yet -
	# and on the art-missing path below, which finishes immediately, it would wait for ever.
	await get_tree().process_frame
	if _rig == null:
		# The art failed to load; do not leave a caller awaiting a signal that will never come.
		_finished = true
		finished.emit()
		queue_free()
		return
	_playing = true
	_spin_spinner()
	# The phone fades in as it rises: a call can start over a scene that is itself still fading up
	# from black - the taxi intro does exactly that - and this layer sits above that fade.
	_rig.modulate.a = 0.0
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)

	# ── Rise from the bottom with the screen OFF ──
	# Two tweens rather than one parallel one: the flight is a SEQUENCE (sail past the resting
	# place, settle back onto it) and the fade has to run across both halves of it.
	var fade_in := create_tween()
	fade_in.tween_property(_rig, "modulate:a", 1.0, SLIDE_IN_TIME * 0.6)
	var rise := create_tween()
	rise.tween_property(_rig, "position:y", _rest_y - PHONE_OVERSHOOT, SLIDE_IN_TIME * 0.78) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_OUT)
	rise.tween_property(_rig, "position:y", _rest_y, SLIDE_IN_TIME * 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await rise.finished

	# ── The screen wakes up: the display fades on over the black, then it connects ──
	# Nothing of the call is lit until this point.
	var wake := create_tween()
	wake.tween_property(_connect_ui, "modulate:a", 1.0, CONNECT_FADE_IN)
	await wake.finished

	await get_tree().create_timer(CONNECT_HOLD).timeout

	# ── Connected: the display goes dark again, then the screen slides away ──
	# The whole connecting display fades out together - gradient, spinner and word - leaving the
	# screen black, so what slides down is a dead screen rather than a lit one.
	var fade := create_tween()
	fade.tween_property(_connect_ui, "modulate:a", 0.0, SPINNER_FADE)
	await fade.finished
	_stop_spinner()

	# The picture comes up from black IN STEP with the screen sliding away, so the caller does not
	# snap into existence behind a moving edge - the two together read as one transition.
	_fade_picture(1.0, SCREEN_DROP_TIME)
	var drop := create_tween()
	drop.tween_property(_cover, "position:y", _screen.size.y, SCREEN_DROP_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await drop.finished

	# ── Hold on their closed-mouth frame before they start talking ──
	await get_tree().create_timer(FIRST_FRAME_HOLD).timeout

	await _speak_lines()

	# ── Hang up: the screen slides back up over them, then the phone leaves ──
	_box.visible = false
	_cover_label.text = UITheme.cased("small_label", HANGUP_WORD)
	_spin_spinner()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_disconnecting)
	# Down into the black as the screen comes back over them, the mirror of the reveal.
	_fade_picture(0.0, HANGUP_RISE_TIME)
	var back := create_tween()
	back.set_parallel(true)
	back.tween_property(_cover, "position:y", 0.0, HANGUP_RISE_TIME) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(_connect_ui, "modulate:a", 1.0, HANGUP_RISE_TIME)
	await back.finished

	await get_tree().create_timer(HANGUP_HOLD).timeout

	# ── Hung up: the display switches off, and the phone leaves on a dead black screen ──
	# 'Disconnecting' is gone before the flight starts, so the last thing on screen is a phone
	# that has been put down rather than one still mid-message.
	var sleep_screen := create_tween()
	sleep_screen.tween_property(_connect_ui, "modulate:a", 0.0, SPINNER_FADE)
	await sleep_screen.finished
	_stop_spinner()
	await get_tree().create_timer(SCREEN_BLACK_HOLD).timeout

	# A short dip upward before it drops - the wind-up that makes the exit read as thrown rather
	# than simply dropped - and it fades as it goes, so it is GONE rather than merely off-screen by
	# the time `finished` fires.
	var fade_out := create_tween()
	fade_out.tween_property(_rig, "modulate:a", 0.0, SLIDE_OUT_TIME)
	var leave := create_tween()
	leave.tween_property(_rig, "position:y", _rest_y - PHONE_OVERSHOOT, SLIDE_OUT_TIME * 0.25) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	leave.tween_property(_rig, "position:y", _offscreen_y(), SLIDE_OUT_TIME * 0.75) \
		.set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN)
	await leave.finished

	_stop_spinner()
	_playing = false
	_finished = true
	finished.emit()
	queue_free()


## One line at a time.
func _speak_lines(lines: Array = _lines) -> void:
	for line in lines:
		if line is Dictionary and line.has("ask"):
			await _play_ask(line)
			continue
		if line is Dictionary:
			await _play_reveal(line)
			continue
		# The emotion is read off the front of the line and the face is changed BEFORE the box says
		# anything, so the expression is already right as the first letter lands.
		var spoken := _split_emotion(String(line))
		_set_emotion(String(spoken["emotion"]))
		var text := String(spoken["text"])
		_box.set_body_text(text)
		_box.visible = true

		if _auto_advance:
			# Wait for the typing to FINISH before the reading hold starts, so a slow text speed
			# does not eat the time the line is readable for.
			while _box.is_typing():
				if not is_inside_tree():
					return
				await get_tree().process_frame
			if not is_inside_tree():
				return
			await get_tree().create_timer(_auto_hold_for(text)).timeout
		else:
			_advance_pressed = false
			while not _advance_pressed:
				# The map changed under the call (a quit, a debug jump): it goes with the map.
				if not is_inside_tree():
					return
				await get_tree().process_frame
			_advance_pressed = false


## A Yes/No MID-CALL: {"ask": the question, "yes" / "no": Callables that return what they say next}.
func _play_ask(step: Dictionary) -> void:
	_box.visible = false
	var answer := [null]
	MapManager.show_cutscene_choice(String(step["ask"]), {"name": _speaker, "sprite": _speaker_sprite, "colour": _colour},
			func() -> void: answer[0] = step["yes"], func() -> void: answer[0] = step["no"])
	while answer[0] == null:
		if not is_inside_tree():
			return
		await get_tree().process_frame
	MapManager.end_cutscene_message()
	await _speak_lines((answer[0] as Callable).call())


## A key item revealed MID-CALL -- the Fish Shop's "X can now be purchased" notice.
func _play_reveal(step: Dictionary) -> void:
	_box.visible = false
	var dim := create_tween()
	dim.tween_property(_rig, "modulate", Color(REVEAL_PHONE_DIM, REVEAL_PHONE_DIM,
			REVEAL_PHONE_DIM, 1.0), REVEAL_DIM_TIME)
	var on_shown = step.get("on_shown", null)
	if on_shown is Callable and (on_shown as Callable).is_valid():
		(on_shown as Callable).call()
	var done := [false]
	MapManager.show_item_reveal(String(step.get("reveal_text", "")),
			String(step.get("reveal_image", "")), func(): done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	# MapManager hands the OK to the callback and leaves its box up, expecting a chain;
	# this is the end of that chain.
	MapManager._hide_message()
	var undim := create_tween()
	undim.tween_property(_rig, "modulate", Color.WHITE, REVEAL_DIM_TIME)
	await undim.finished


## How long an auto-advancing line stays up once it has finished typing.
func _auto_hold_for(text: String) -> float:
	return clampf(float(text.length()) * AUTO_HOLD_PER_CHAR, AUTO_HOLD_MIN, AUTO_HOLD_MAX)


func _offscreen_y() -> float:
	return UIKit.screen_h() + PHONE_OFFSCREEN_PAD


# ============================================================
# THE MOUTH
# ============================================================

# Frames step ONLY while letters are landing.
func _process(delta: float) -> void:
	if _mouth == null or _frames.size() < 2:
		return
	if _box != null and _box.visible and _box.is_typing() and not _box.is_pausing():
		_mouth_timer -= delta
		if _mouth_timer <= 0.0:
			_mouth_timer = MOUTH_FRAME_TIME
			_frame_step = (_frame_step + 1) % _frame_order.size()
			_mouth.texture = _frames[_frame_order[_frame_step]]
	elif _frame_step != 0:
		_frame_step = 0
		_mouth_timer = 0.0
		_mouth.texture = _frames[0]


# ============================================================
# EXPRESSIONS
# ============================================================
# A line may open with an emotion tag, and that emotion applies to THAT LINE ONLY:
#
# "[HAPPY]Oh hey!
#
# An expression swaps the MOUTH set for that line: Mouths/<Character>_<Clothes>_<Emotion>_Mouth_1.png...

## Tags that are NOT expressions. [TIME] and [NAME] are dialogue tokens the message box substitutes
## (see DynamicMessageBox._resolve_tokens), and anything in lower case is bbcode - [center], [b] -
## which is why an expression is written in capitals.
const RESERVED_TAGS := ["TIME", "NAME"]


## Splits "[HAPPY]Oh hey!" into its emotion and the words actually spoken.
func _split_emotion(line: String) -> Dictionary:
	var plain := line.strip_edges()
	if not plain.begins_with("["):
		return { "emotion": "", "text": line }
	var close := plain.find("]")
	if close < 2:
		return { "emotion": "", "text": line }
	var tag := plain.substr(1, close - 1)
	if not _is_emotion_tag(tag):
		return { "emotion": "", "text": line }
	return { "emotion": tag, "text": plain.substr(close + 1).strip_edges() }


func _is_emotion_tag(tag: String) -> bool:
	if tag == "" or tag.to_upper() in RESERVED_TAGS:
		return false
	# Lower case means bbcode.
	if tag == tag.to_lower():
		return false
	# Letters, digits and underscores only - anything else is punctuation, so it was never a tag.
	for i in tag.length():
		var c := tag[i]
		var is_letter := c.to_lower() != c.to_upper()
		var is_digit := c >= "0" and c <= "9"
		if not (is_letter or is_digit or c == "_"):
			return false
	return true


## Puts the named expression's mouth set on the caller for the line about to be spoken.
func _set_emotion(emotion: String) -> void:
	if _mouth == null:
		return
	if emotion == "":
		_use_mouth(_neutral_frames)
		return
	if not _emotion_looks.has(emotion):
		var found := _mouth_frames(emotion)
		_emotion_looks[emotion] = found if not found.is_empty() else _neutral_frames
	var chosen: Array[Texture2D] = []
	chosen.assign(_emotion_looks[emotion])
	_use_mouth(chosen)


## How an emotion tag might be spelled in a filename, best guess first: Happy, then HAPPY as typed,
## then happy.
func _emotion_spellings(emotion: String) -> Array:
	var parts := emotion.split("_", false)
	var camel := ""
	for part in parts:
		camel += "_" if camel != "" else ""
		camel += String(part).substr(0, 1).to_upper() + String(part).substr(1).to_lower()
	var out := [camel]
	for spelling in [emotion, emotion.to_lower(), emotion.to_upper()]:
		if not spelling in out:
			out.append(spelling)
	return out


## 1-2-3-2 for three frames, 1-2-3-4-3-2 for four, and so on — a ping-pong, so looping it plays
## 1 2 3 2 1 2 3 2 1 ... with no jump back to the start.
func _ping_pong_order(count: int) -> PackedInt32Array:
	var order := PackedInt32Array()
	for i in range(count):
		order.append(i)
	for i in range(count - 2, 0, -1):
		order.append(i)
	return order


# ============================================================
# THE CALLER
# ============================================================
# One picture: Talking_Sprites/Characters/<Character>/<Character>_<Clothes>.png, their full sprite.
#
# The mouth is a second TextureRect with EXACTLY the same crop, size, position and flip, showing one of
# Talking_Sprites/Mouths/<Character>_<Clothes>_Mouth_1.png, _2, _3.

func _build_caller(screen_size: Vector2) -> void:
	_screen_size = screen_size
	var tex := _load_caller_sprite()
	if tex == null:
		push_warning("PhoneCall: no caller sprite '%s.png' in %s%s/" % [_sprite_name, CHARACTER_DIR, _character])
		return
	_sprite_size = tex.get_size()
	var img := _readable_image(tex)
	var used := Rect2(Vector2.ZERO, _sprite_size)
	if img != null:
		var r := img.get_used_rect()
		if r.size.x > 0 and r.size.y > 0:
			used = Rect2(r)
	_show = Rect2(used.position, Vector2(used.size.x, maxf(1.0, round(used.size.y * SHOW_FRACTION))))
	var scale: float = screen_size.y / _show.size.y

	if not _still:
		_neutral_frames = _mouth_frames("")
	# Centre on the mouth; with no mouth frames, on the head (the top band's visible pixels).
	var centre_x: float = _mouth_centre_x(_neutral_frames)
	if centre_x < 0.0:
		centre_x = _caller_head_centre_x(img, _show)
	var pos_x: float = screen_size.x * 0.5 - _caller_local_x(centre_x) * scale
	var width: float = _show.size.x * scale
	# Never leave a strip of black at either edge when the picture is wide enough to cover them.
	if width >= screen_size.x:
		pos_x = clampf(pos_x, screen_size.x - width, 0.0)

	var rect := _caller_rect(_cropped(tex), Vector2(pos_x, 0.0), _show.size * scale)
	_picture.add_child(rect)

	if _still:
		return
	if _neutral_frames.is_empty():
		push_warning("PhoneCall: no mouth frames %s%s_Mouth_1.png - the caller will not talk. Run Scripts/Utilities/make_talking_mouths.py."
			% [MOUTH_DIR, _sprite_name])
		return
	# The mouth: the same crop of the same-sized canvas in the same rect, so it sits exactly on the face.
	_mouth = _caller_rect(_neutral_frames[0], rect.position, rect.size)
	_picture.add_child(_mouth)
	_use_mouth(_neutral_frames)


## One layer of the caller - the sprite or the mouth.
func _caller_rect(tex: Texture2D, pos: Vector2, rect_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # load-bearing: see _build_background
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.flip_h = _flip
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = rect_size
	rect.position = pos
	return rect


## The shown slice of a caller-sized canvas.
func _cropped(tex: Texture2D) -> AtlasTexture:
	var crop := AtlasTexture.new()
	crop.atlas = tex
	crop.region = _show
	return crop


## A sprite x (in its own pixels) as an x inside the shown slice, with the flip applied.
func _caller_local_x(sprite_x: float) -> float:
	var local := sprite_x - _show.position.x
	return _show.size.x - local if _flip else local


## The middle of the pixels the mouth frames draw, in the sprite's own pixels; -1 with none.
func _mouth_centre_x(frames: Array[Texture2D]) -> float:
	var union := Rect2i()
	for f in frames:
		var at := f as AtlasTexture
		var img := _readable_image(at.atlas if at != null else f)
		if img == null:
			continue
		var r := img.get_used_rect()
		if r.size.x <= 0:
			continue
		union = r if union.size.x <= 0 else union.merge(r)
	if union.size.x <= 0:
		return -1.0
	return float(union.position.x) + float(union.size.x) * 0.5


## The visible centre of the top band of the shown slice - the head, in a head-and-shoulders crop.
func _caller_head_centre_x(img: Image, show: Rect2) -> float:
	var fallback := show.position.x + show.size.x * 0.5
	if img == null:
		return fallback
	var band := Rect2i(Vector2i(show.position), Vector2i(int(show.size.x), maxi(1, int(show.size.y * SPRITE_HEAD_BAND))))
	var head := img.get_region(band).get_used_rect()
	if head.size.x <= 0:
		return fallback
	return show.position.x + float(head.position.x) + float(head.size.x) * 0.5


## Characters/<Character>/<sprite>.png.
func _load_caller_sprite() -> Texture2D:
	var folder := "%s%s/" % [CHARACTER_DIR, _character]
	var direct := _load_art(folder, _sprite_name)
	if direct != null:
		return direct
	var wanted := _sprite_name.strip_edges().to_lower()
	for fname in DirAccess.get_files_at(folder):
		var clean := fname.trim_suffix(".import").trim_suffix(".remap")
		if clean.get_extension().to_lower() == "png" and clean.get_basename().strip_edges().to_lower() == wanted:
			_sprite_name = clean.get_basename()
			return load(folder + clean) as Texture2D
	# No talking picture drawn yet: their battle sprite, with a still mouth.
	var battle_art := "res://Image_Assets/Character_Sprites/In_Battle_Sprites/%s.webp" % _speaker_sprite
	if ResourceLoader.exists(battle_art):
		_still = true
		return load(battle_art) as Texture2D
	return null


## The caller's mouth frames for an emotion ("" = ordinary), each cropped to the shown slice.
func _mouth_frames(emotion: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var raw: Array[Texture2D] = []
	if emotion == "":
		raw = _load_numbered_frames(MOUTH_DIR, "%s_Mouth" % _sprite_name)
	else:
		for e in _emotion_spellings(emotion):
			raw = _load_numbered_frames(MOUTH_DIR, "%s_%s_Mouth" % [_sprite_name, String(e)])
			if not raw.is_empty():
				break
	for tex in raw:
		if tex.get_size() != _sprite_size:
			push_warning("PhoneCall: %s mouth frames are %s but %s.png is %s - mouths must be drawn on the sprite's own canvas."
				% [_sprite_name, tex.get_size(), _sprite_name, _sprite_size])
			out.clear()
			return out
		out.append(_cropped(tex))
	return out


func _use_mouth(frames: Array[Texture2D]) -> void:
	if _mouth == null or frames.is_empty():
		return
	_frames = frames
	_mouth.texture = _frames[0]
	_frame_order = _ping_pong_order(_frames.size())
	_frame_step = 0
	_mouth_timer = 0.0


# ============================================================
# INPUT
# ============================================================

# A normal call advances on a click or Space/Enter, and the FIRST press finishes the line being
# typed rather than skipping past it — the same contract every other message box in the game has.
func _input(event: InputEvent) -> void:
	if not _playing:
		return
	if not (UIInput.is_advance(event) or UIInput.is_click(event)):
		return
	# An auto call eats the input for its whole run - connecting and hanging up included - so a
	# stray click during the cutscene cannot reach the map underneath.
	if _auto_advance:
		get_viewport().set_input_as_handled()
		return
	if _box == null or not _box.visible:
		return
	get_viewport().set_input_as_handled()
	if _box.advance_consumed():
		return
	_advance_pressed = true


# ============================================================
# HELPERS
# ============================================================

func _spin_spinner() -> void:
	_stop_spinner()
	if _spinner == null:
		return
	_spinner_tween = create_tween().set_loops()
	_spinner_tween.tween_property(_spinner, "rotation_degrees", 360.0, SPINNER_SPIN_TIME).from(0.0)


func _stop_spinner() -> void:
	if _spinner_tween != null and _spinner_tween.is_valid():
		_spinner_tween.kill()
	_spinner_tween = null


func _load_art(folder: String, art_name: String) -> Texture2D:
	if art_name == "":
		return null
	var path := folder + art_name + ".png"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


## Frames numbered from ONE: `Name_1.png`, `Name_2.png` ...
func _load_numbered_frames(folder: String, base: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	var n := 1
	while true:
		var tex := _load_art(folder, "%s_%d" % [base, n])
		if tex == null:
			break
		out.append(tex)
		n += 1
	return out


## FINDS the phone's screen: the transparent rectangle INSIDE its opaque body.
##
## Not simply "the bounds of every transparent pixel" - the handset has rounded corners, and those
## are transparent too, so that test returns the whole image.
##
## A phone with no transparent screen falls back to a centred rectangle over most of the body, which
## is wrong-looking but harmless, and says so; that art should pass "screen_rect" in its config.
static func _find_screen_rect(tex: Texture2D) -> Rect2:
	var img := _readable_image(tex)
	if img == null:
		return _fallback_screen_rect(tex)
	var w := img.get_width()
	var h := img.get_height()
	if w <= 2 or h <= 2:
		return _fallback_screen_rect(tex)

	# Flood fill the OUTSIDE.
	var outside := {}
	var stack: Array[Vector2i] = []
	for x in range(w):
		_seed_outside(img, outside, stack, Vector2i(x, 0))
		_seed_outside(img, outside, stack, Vector2i(x, h - 1))
	for y in range(h):
		_seed_outside(img, outside, stack, Vector2i(0, y))
		_seed_outside(img, outside, stack, Vector2i(w - 1, y))
	while not stack.is_empty():
		var at: Vector2i = stack.pop_back()
		for step: Vector2i in FILL_NEIGHBOURS:
			var next := at + step
			if next.x < 0 or next.y < 0 or next.x >= w or next.y >= h:
				continue
			_seed_outside(img, outside, stack, next)

	# What is left transparent is the hole.
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.0 or outside.has(Vector2i(x, y)):
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)

	if max_x < min_x or max_y < min_y:
		push_warning("PhoneCall: '%s' has no transparent screen; pass a screen_rect." % tex.resource_path)
		return _fallback_screen_rect(tex)
	return Rect2(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


## Marks one pixel as reachable from outside the handset, if it is transparent and not marked yet.
static func _seed_outside(img: Image, outside: Dictionary, stack: Array[Vector2i], at: Vector2i) -> void:
	if outside.has(at) or img.get_pixel(at.x, at.y).a > 0.0:
		return
	outside[at] = true
	stack.push_back(at)


## An Image whose pixels can actually be read.
static func _readable_image(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		# A duplicate, so decompressing never touches the cached texture everyone else is drawing.
		img = img.duplicate()
		if img.decompress() != OK:
			return null
	return img


static func _fallback_screen_rect(tex: Texture2D) -> Rect2:
	var w := float(tex.get_width())
	var h := float(tex.get_height())
	return Rect2(w * 0.1, h * 0.15, w * 0.8, h * 0.7)

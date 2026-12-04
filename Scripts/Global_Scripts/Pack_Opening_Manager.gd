extends Node

# ============================================================
# PACK OPENING MANAGER - Autoload singleton
# ============================================================
# Full pack opening animation (split, card flip-through, summary).
# Called by Pack_Purchase_Script for bought packs and by
# MapManager for gifted packs. All animation logic lives here
# so updating the sequence only requires editing this file.
#
# Usage:
#   PackOpeningManager.open_packs(["base1_a", "base5_c"])
#   PackOpeningManager.open_packs(["base1_a"], 0.0)   # no intro fade
#   PackOpeningManager.open_packs(["base1_a"], 0.0, true)  # weighted (no rare slot)
#   PackOpeningManager.all_packs_opened                # signal: done
#   PackOpeningManager.is_active()                     # bool guard
# ============================================================

signal all_packs_opened

const CARD_DISPLAY_SIZE  := Vector2(563, 788)
const PACK_IMAGES_FOLDER := "res://Image_Assets/Packs/"
const CARDBACK_PATH      := "res://Image_Assets/Sleeves/1_Default_English.png"  # ISSUE #51: was cardback.png which doesn't exist -> null texture crash
const CARD_SET_DATA_PATH := "res://Card_Set_Data/"

# The pack sits exactly this many pixels proud of the revealed card on every side, so it fully
# covers the cards underneath and slides away to reveal them rather than being drawn over.
const PACK_CARD_MARGIN : float = 5.0
# Pack halves always draw above every card/cardback in the overlay (card z tops out at ~11).
const PACK_Z_INDEX     : int   = 500
const PACK_TOP_FRACTION : float = 0.11  # Share of the pack's height that is snipped off and flies away

# ── Sequence timing (TWEAKABLE) ────────────────────────────
# Base seconds; every one of these is divided by the pack speed multiplier at the call site.
const PAUSE_BEFORE_TEAR      : float = 0.1   # Beat after the pack lands, before it splits
const PACK_TEAR_TIME         : float = 0.25  # Halves parting, and the top tilting as they part
const PACK_TEAR_ROTATION_DEG : float = 10.0  # How far the torn top tilts while parting
const PAUSE_AFTER_TEAR       : float = 0.1   # Beat on the opened pack before the halves leave
const PACK_FLY_OFF_TIME      : float = 0.2   # Top flying up / body sliding down, each

# ── Card fly-off (TWEAKABLE) ───────────────────────────────
# Each revealed card leaves on its own random heading and spin, so no two reveals look alike.
const CARD_FLY_OFF_TIME      : float = 0.2   # Base seconds for a card to leave the screen
const CARD_FLY_ANGLE_MAX_DEG : float = 65.0  # Heading is randf_range(-this, +this); 0 = straight up
const CARD_SPIN_MIN_RPS      : float = 0.01  # Slowest spin, full rotations per second
const CARD_SPIN_MAX_RPS      : float = 4.0   # Fastest spin, full rotations per second
const CARD_FLY_CLEARANCE     : float = 40.0  # Safety margin past the point the card is provably gone

# God-pack tuning — see _generate_pack_cards() for full behaviour.
const GOD_PACK_UNLOCK_AT : int   = 20      # No god packs until pack > this
const GOD_PACK_CHANCE    : float = 0.005   # 0.5% per pack once unlocked
const GOD_PACK_GUARANTEE : int   = 100     # Every Nth pack is guaranteed
const GOD_PACK_SIZE      : int   = 10      # Cards per god pack

# Weighted packs — the Weighed Pack Seller's discounted stock. Same 10 cards, but the rare
# slot is another uncommon and none of the bonus rolls apply. See _generate_pack_cards().
const WEIGHTED_COMMONS   : int   = 6
const WEIGHTED_UNCOMMONS : int   = 4

# A GETTER, not a stored resource. Two reasons: an autoload member initialiser
# runs during autoload construction, before another autoload is safe to reach;
# and a stored Theme would go stale the moment the player changes theme.
# load() hits Godot's resource cache, so this is not a per-call disk read.
var _theme_kenney : Theme:
	get: return UIKit.button_theme("secondary")

# ── Session state ──────────────────────────────────────────
var _is_active           : bool  = false
# TWEAKABLE: the most cards the end-of-pack summary puts on one row before wrapping.
const SUMMARY_MAX_PER_ROW := 10

var _pack_queue          : Array = []
var _intro_fade_duration : float = 0.4
# Applies to every pack in the current open_packs() call — the shops only ever queue one.
var _weighted_pack       : bool  = false
var _pack_total          : int   = 0   # ISSUE #527
var _pack_number         : int   = 0

# ── Overlay ────────────────────────────────────────────────
var _overlay : CanvasLayer = null
var _bg_rect : ColorRect   = null

# ── Per-pack animation state ───────────────────────────────
var _current_pack_art    : String          = ""
var _pack_cards          : Array           = []
var _current_card_index  : int             = 0
var _face_card_rect      : TextureRect     = null
var _cardback_rect       : TextureRect     = null
var _waiting_for_advance : bool            = false
var _pack_body_rect      : TextureRect     = null
var _pack_top_rect       : TextureRect     = null
var _flying_card_rects   : Array           = []
var _showing_summary     : bool            = false
var _actual_card_size    : Vector2         = Vector2.ZERO
var _card_pos            : Vector2         = Vector2.ZERO
var _active_particles    : CPUParticles2D  = null
var _stack_rects         : Array           = []
var _new_card_ids        : Dictionary      = {}
# Indices into _pack_cards that earned the "Bonus!" flourish: the extra rare slot on a standard
# pack, or every card of a god pack. Populated by _generate_pack_cards().
var _bonus_indices       : Dictionary      = {}


# ── Public API ─────────────────────────────────────────────

func open_packs(pack_arts: Array, intro_fade_duration: float = 0.4, weighted: bool = false) -> void:
	if pack_arts.is_empty():
		return
	if _is_active:
		push_warning("PackOpeningManager: already active, ignoring call")
		return
	_is_active           = true
	_pack_queue          = pack_arts.duplicate()
	_pack_total          = pack_arts.size()   # ISSUE #527
	_pack_number         = 0
	_intro_fade_duration = intro_fade_duration
	_weighted_pack       = weighted
	_create_overlay()
	_open_next_pack()


func is_active() -> bool:
	return _is_active


## Screen rect the pack occupies for the whole opening: the revealed card rect grown by
## PACK_CARD_MARGIN on every side (so PACK_CARD_MARGIN * 2 larger in each dimension, positioned
## PACK_CARD_MARGIN up and left of the card).
##
## Public because Pack_Purchase_Script tweens its bought pack into exactly this rect before handing
## over — matching the start rect here to the shop's end rect is what keeps the handoff snap-free.
##
## 2026-11-12: the pack keeps its art's own aspect (it used to be stretched to the card shape,
## which widened it). It is as wide as the card + margin, and since pack art is taller than a card,
## the extra height goes ABOVE the cards: pack bottom lines up with card bottom (+margin), leaving
## empty pack space over the cards. Pass the pack texture so its exact aspect is used.
func get_pack_target_rect(pack_tex: Texture2D = null) -> Rect2:
	var card_rect : Rect2 = _compute_card_layout()
	var aspect    : float = DEFAULT_PACK_ASPECT
	if pack_tex != null and pack_tex.get_height() > 0:
		aspect = float(pack_tex.get_width()) / float(pack_tex.get_height())
	var cover : Vector2 = card_rect.size + Vector2(PACK_CARD_MARGIN, PACK_CARD_MARGIN) * 2.0
	# Fit the art's aspect around the cards so they are fully covered either way.
	var fit   : Vector2 = Vector2(cover.x, cover.x / aspect)
	if fit.y < cover.y:
		fit = Vector2(cover.y * aspect, cover.y)
	var bottom   : float = card_rect.end.y + PACK_CARD_MARGIN
	var centre_x : float = card_rect.get_center().x
	return Rect2(Vector2(centre_x - fit.x / 2.0, bottom - fit.y), fit)


## Pack art is ~455x726; used when a caller has no texture to hand.
const DEFAULT_PACK_ASPECT : float = 455.0 / 726.0


## 2026-11-12: everything from the pack heading to the centre up to the first card flipping face-up
## runs at this fraction of its base time (0.75 = 25% quicker). Callers' handoff glides use it too.
const OPEN_SPEEDUP : float = 0.75

func open_time(base_seconds: float) -> float:
	return GameState.pack_time(base_seconds * OPEN_SPEEDUP)


## Cardback texture for the reveal: ALWAYS the default back.
##
## ISSUE #207: this used to be the player's equipped sleeve (ISSUE #51), matching
## the match board. A sleeve is something you put YOUR deck in — the cards coming
## out of a freshly opened booster are not in it yet, so the pack reveal shows the
## printed back. _resolve_player_cardback_path() is kept below for the fallback
## chain's default path and in case a future screen wants the sleeve again.
func _get_cardback_texture() -> Texture2D:
	var tex : Texture2D = _load_texture(DEFAULT_CARDBACK_PATH)
	if tex == null:
		tex = _load_texture(CARDBACK_PATH)
	return tex


## ISSUE #207: the printed card back every unopened booster card shows.
const DEFAULT_CARDBACK_PATH := "res://Image_Assets/Sleeves/1_Default_English.png"


## Centred rect the revealed cards occupy — the cardback aspect fitted inside CARD_DISPLAY_SIZE.
## Also caches into _actual_card_size / _card_pos for the reveal itself.
func _compute_card_layout() -> Rect2:
	var viewport_size : Vector2   = get_viewport().get_visible_rect().size
	var cardback_tex  : Texture2D = _get_cardback_texture()
	var cb_aspect     : float     = CARD_DISPLAY_SIZE.x / CARD_DISPLAY_SIZE.y
	if cardback_tex != null and cardback_tex.get_height() > 0:
		cb_aspect = float(cardback_tex.get_width()) / float(cardback_tex.get_height())

	# ANY SCREEN SHAPE: the card grows with UIKit.item_scale(), but never taller than the
	# design's share of the screen height (a 32:9 screen is no taller, so it stays put).
	var display: Vector2 = CARD_DISPLAY_SIZE * minf(UIKit.item_scale(),
		viewport_size.y / UIKit.SCREEN_H)
	if cb_aspect >= display.x / display.y:
		_actual_card_size = Vector2(display.x, display.x / cb_aspect)
	else:
		_actual_card_size = Vector2(display.y * cb_aspect, display.y)

	_card_pos = (viewport_size - _actual_card_size) / 2.0
	return Rect2(_card_pos, _actual_card_size)


# ── Input ──────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if not _is_active:
		return

	# Space/Enter/Escape (and pad A/B) all advance, same as a click — the same keys
	# that step through every other message in the game. Was Space-only.
	if _showing_summary:
		var is_key   : bool = UIInput.is_advance(event)
		var is_click : bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if is_key or is_click:
			_showing_summary = false
			get_viewport().set_input_as_handled()
			_on_summary_dismissed()
		return

	if _waiting_for_advance:
		var is_key   : bool = UIInput.is_advance(event)
		var is_click : bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if is_key or is_click:
			get_viewport().set_input_as_handled()
			_advance_card_reveal()


# ── Overlay management ─────────────────────────────────────

func _create_overlay() -> void:
	_overlay       = CanvasLayer.new()
	_overlay.layer = 20
	get_tree().current_scene.add_child(_overlay)

	_bg_rect                = ColorRect.new()
	_bg_rect.color          = Color(0, 0, 0, 0.8)
	_bg_rect.anchor_right   = 1.0
	_bg_rect.anchor_bottom  = 1.0
	_bg_rect.mouse_filter   = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_bg_rect)


func _clear_pack_visuals() -> void:
	for child in _overlay.get_children():
		if child != _bg_rect:
			child.queue_free()
	_pack_cards.clear()
	_face_card_rect      = null
	_cardback_rect       = null
	_pack_body_rect      = null
	_pack_top_rect       = null
	_flying_card_rects.clear()
	_showing_summary     = false
	_waiting_for_advance = false
	_active_particles    = null
	_stack_rects.clear()
	_new_card_ids.clear()
	_bonus_indices.clear()
	_current_card_index  = 0


func _finish_all() -> void:
	_is_active = false
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay       = null
	_bg_rect       = null
	_weighted_pack = false
	_pack_queue.clear()
	emit_signal("all_packs_opened")


# ── Pack queue ─────────────────────────────────────────────

func _open_next_pack() -> void:
	_clear_pack_visuals()
	if _pack_queue.is_empty():
		_finish_all()
		return
	_current_pack_art = _pack_queue.pop_front()
	_pack_number += 1
	_show_pack_counter()
	_start_pack_opening()


## ISSUE #527: "PACK x/TOTAL" chip at the top of the screen while a run of packs is opened (the hard-mode draft
## opens a stack of them one after another). Not shown for a single pack. Freed with the pack visuals.
const PACK_COUNTER_TOP : float = 28.0
const PACK_COUNTER_FONT_SIZE : int = 30

func _show_pack_counter() -> void:
	if _pack_total <= 1 or _overlay == null:
		return
	var chip := UIKit.make_chip("PACK %d/%d" % [_pack_number, _pack_total], "on_field")
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.z_index = PACK_Z_INDEX + 10
	for l in chip.find_children("*", "Label", true, false):
		(l as Label).add_theme_font_size_override("font_size", PACK_COUNTER_FONT_SIZE)
	_overlay.add_child(chip)
	chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	chip.position.y = PACK_COUNTER_TOP
	print("ISSUE #527 FIX ACTIVE: pack counter ", _pack_number, "/", _pack_total)


func _on_summary_dismissed() -> void:
	if _pack_queue.is_empty():
		_finish_all()
	else:
		_open_next_pack()


# ── Opening animation ──────────────────────────────────────

func _start_pack_opening() -> void:
	var viewport_size : Vector2 = get_viewport().get_visible_rect().size

	var pack_path : String    = PACK_IMAGES_FOLDER + _current_pack_art + ".png"
	var pack_tex  : Texture2D = _load_texture(pack_path)
	if pack_tex == null:
		push_error("PackOpeningManager: pack texture not found: " + pack_path)
		_open_next_pack()
		return

	# ── Generate and grant the cards up front ──
	# Hoisted above the animation so the skipped path below grants exactly the same cards as the
	# animated one. Nothing between here and the reveal depends on the animation having played.
	if GameState.FIXED_PACKS.has(_current_pack_art):
		_open_fixed_pack(_current_pack_art)
	else:
		var pack_id_for_set : String = _current_pack_art.rsplit("_", true, 1)[0]
		_pack_cards   = _generate_pack_cards(pack_id_for_set)
		_new_card_ids = _save_cards_to_player(pack_id_for_set, _pack_cards)
	_current_card_index = 0

	# ISSUE #35: Options "Pack Opening Animation Speed" = skip. Go straight from the buy press to the
	# finished row of cards — no fade-in, no tear, no cardback flip, no clicking through one card at
	# a time. The overlay is already up (the buy button hid the shop as normal) and a click on the
	# row dismisses it exactly as it does after the full animation.
	if GameState.is_pack_skipped():
		_show_card_summary()
		return

	# ── Pack geometry ──
	# The pack covers the cards it is about to reveal (+PACK_CARD_MARGIN a side) at its art's own
	# aspect, bottoms lined up, extra height above the cards — see get_pack_target_rect().
	var pack_rect        : Rect2   = get_pack_target_rect(pack_tex)
	var pack_size        : Vector2 = pack_rect.size
	var center_pos       : Vector2 = pack_rect.position
	var actual_card_size : Vector2 = _actual_card_size   # set by get_pack_target_rect()
	var card_pos         : Vector2 = _card_pos

	# ── Create pack image at centre ──
	var anim_pack := TextureRect.new()
	anim_pack.texture      = pack_tex
	anim_pack.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	anim_pack.stretch_mode = TextureRect.STRETCH_SCALE
	anim_pack.size         = pack_size
	anim_pack.position     = center_pos
	anim_pack.z_index      = PACK_Z_INDEX
	anim_pack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(anim_pack)

	if _intro_fade_duration > 0.0:
		anim_pack.modulate.a = 0.0
		var fade_tw := create_tween()
		fade_tw.tween_property(anim_pack, "modulate:a", 1.0, open_time(_intro_fade_duration))
		await fade_tw.finished

	# ── Split pack into top / body ──
	# Scales with the pack, so the snip line sits in the empty space above the cards.
	var top_height  : float = pack_size.y * PACK_TOP_FRACTION
	var body_height : float = pack_size.y - top_height
	var tex_w       : float = float(pack_tex.get_width())
	var tex_h       : float = float(pack_tex.get_height())
	var top_tex_h   : float = tex_h * (top_height / pack_size.y)
	var body_tex_h  : float = tex_h - top_tex_h

	var top_atlas := AtlasTexture.new()
	top_atlas.atlas  = pack_tex
	top_atlas.region = Rect2(0, 0, tex_w, top_tex_h)

	var body_atlas := AtlasTexture.new()
	body_atlas.atlas  = pack_tex
	body_atlas.region = Rect2(0, top_tex_h, tex_w, body_tex_h)

	anim_pack.queue_free()

	# ── Spawn the cardback underneath the still-intact pack ──
	# It is created here, before the tear, so the top flying off and the body sliding down uncover it
	# progressively. (It used to be spawned after the tear, which made it pop in on top of the pack.)
	var cardback_tex : Texture2D = _get_cardback_texture()

	_cardback_rect                    = TextureRect.new()
	_cardback_rect.texture            = cardback_tex
	_cardback_rect.expand_mode        = TextureRect.EXPAND_IGNORE_SIZE
	_cardback_rect.stretch_mode       = TextureRect.STRETCH_SCALE
	_cardback_rect.custom_minimum_size = actual_card_size
	_cardback_rect.size               = actual_card_size
	_cardback_rect.position           = card_pos
	_cardback_rect.pivot_offset       = actual_card_size / 2.0
	_cardback_rect.z_index            = _pack_cards.size() + 1
	_cardback_rect.mouse_filter       = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_cardback_rect)

	_pack_top_rect             = TextureRect.new()
	_pack_top_rect.texture     = top_atlas
	_pack_top_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pack_top_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_pack_top_rect.size        = Vector2(pack_size.x, top_height)
	_pack_top_rect.position    = center_pos
	_pack_top_rect.pivot_offset = Vector2(pack_size.x / 2.0, top_height / 2.0)
	_pack_top_rect.z_index     = PACK_Z_INDEX
	_pack_top_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_pack_top_rect)

	_pack_body_rect             = TextureRect.new()
	_pack_body_rect.texture     = body_atlas
	_pack_body_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pack_body_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_pack_body_rect.size        = Vector2(pack_size.x, body_height)
	_pack_body_rect.position    = center_pos + Vector2(0, top_height)
	_pack_body_rect.z_index     = PACK_Z_INDEX
	_pack_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_pack_body_rect)

	# ── Beat on the intact pack before it tears ──
	await get_tree().create_timer(open_time(PAUSE_BEFORE_TEAR)).timeout

	# ── Tear: the halves part and the top tilts as it comes away ──
	# The tilt runs with the tear rather than with the fly-off, so the lid reads as being peeled
	# open rather than snapping straight then rotating on its way out.
	var tear_time : float = open_time(PACK_TEAR_TIME)
	SoundManagerScript.play_sfx_from_path("res://Audio/SFX/pack_tear_sfx.ogg")
	var split_tw := create_tween()
	split_tw.set_parallel(true)
	split_tw.tween_property(_pack_top_rect,  "position:y", center_pos.y - 20.0, tear_time).set_ease(Tween.EASE_OUT)
	split_tw.tween_property(_pack_top_rect,  "rotation_degrees", PACK_TEAR_ROTATION_DEG, tear_time).set_ease(Tween.EASE_OUT)
	split_tw.tween_property(_pack_body_rect, "position:y", center_pos.y + top_height + 20.0, tear_time).set_ease(Tween.EASE_OUT)
	await split_tw.finished

	# ── Beat on the opened pack before the halves leave ──
	await get_tree().create_timer(open_time(PAUSE_AFTER_TEAR)).timeout

	var fly_tw := create_tween()
	fly_tw.tween_property(_pack_top_rect, "position:y", -200.0 - top_height, open_time(PACK_FLY_OFF_TIME)).set_ease(Tween.EASE_IN)
	await fly_tw.finished
	_pack_top_rect.queue_free()
	_pack_top_rect = null

	# (Cards were generated at the top of this function, and the cardback is already sitting
	#  underneath the pack body — see the tear section above.)

	# ── Slide body off downward, revealing cardback ──
	var slide_tw := create_tween()
	slide_tw.tween_property(_pack_body_rect, "position:y", viewport_size.y + 50.0, open_time(PACK_FLY_OFF_TIME)).set_ease(Tween.EASE_IN)
	await slide_tw.finished
	_pack_body_rect.queue_free()
	_pack_body_rect = null

	# ── Pre-spawn first card (hidden, flips in after cardback flips out) ──
	var first_cd  : Dictionary = _pack_cards[0]
	var first_tex : Texture2D  = _load_card_texture(first_cd.get("id", ""), actual_card_size)
	var first_rect := TextureRect.new()
	first_rect.texture             = first_tex
	first_rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
	first_rect.stretch_mode        = TextureRect.STRETCH_SCALE
	first_rect.custom_minimum_size = actual_card_size
	first_rect.size                = actual_card_size
	first_rect.position            = card_pos
	first_rect.pivot_offset        = actual_card_size / 2.0
	first_rect.scale               = Vector2(0.0, 1.0)
	first_rect.z_index             = _pack_cards.size()
	first_rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(first_rect)

	# ── Flip cardback out ──
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_card_draw_sound)
	var flip_out := create_tween()
	flip_out.tween_property(_cardback_rect, "scale:x", 0.0, open_time(0.25)).set_ease(Tween.EASE_IN)
	await flip_out.finished
	_cardback_rect.queue_free()
	_cardback_rect = null

	# ── Flip first card in ──
	_face_card_rect = first_rect
	var flip_in := create_tween()
	flip_in.tween_property(_face_card_rect, "scale:x", 1.0, open_time(0.25)).set_ease(Tween.EASE_OUT)
	await flip_in.finished

	# ── Spawn remaining cards as a stack behind the face card ──
	_stack_rects = [_face_card_rect]
	for i in range(1, _pack_cards.size()):
		var cd : Dictionary = _pack_cards[i]
		var fr := TextureRect.new()
		fr.texture             = _load_card_texture(cd.get("id", ""), actual_card_size)
		fr.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode        = TextureRect.STRETCH_SCALE
		fr.custom_minimum_size = actual_card_size
		fr.size                = actual_card_size
		fr.position            = card_pos
		fr.pivot_offset        = actual_card_size / 2.0
		fr.z_index             = _pack_cards.size() - i
		fr.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(fr)
		_stack_rects.append(fr)

	# Holo sparkle on first card if applicable
	_active_particles = null
	if _pack_cards[0].get("rarity", "") == "Rare Holo":
		_active_particles = _start_holo_sparkle(_face_card_rect, _pack_cards[0])

	# NEW label if first card is new
	var first_id : String = _pack_cards[0].get("id", "")
	if _new_card_ids.has(first_id):
		_show_new_label(_face_card_rect)

	# Bonus label — only reachable on card 0 for a god pack, where every card is a bonus
	if _bonus_indices.has(0):
		_show_bonus_label(_face_card_rect)

	_waiting_for_advance = true


func _advance_card_reveal() -> void:
	if _face_card_rect == null or not is_instance_valid(_face_card_rect):
		return

	# Kill current holo particles
	if _active_particles != null and is_instance_valid(_active_particles):
		_active_particles.queue_free()
	_active_particles = null

	# Pre-start holo on next card so it's already glittering as the current flies away
	var next_index    : int             = _current_card_index + 1
	var new_particles : CPUParticles2D  = null
	if next_index < _pack_cards.size():
		if _pack_cards[next_index].get("rarity", "") == "Rare Holo":
			new_particles = _start_holo_sparkle(_stack_rects[next_index], _pack_cards[next_index])

	# Fly current card off screen (non-blocking) on a random upward heading with a random spin, so
	# no two cards leave the same way. The heading is measured from straight up, and the travel
	# distance is derived from it so the card always clears the top edge regardless of the angle.
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_card_draw_sound)
	var flying_card : TextureRect = _face_card_rect
	_flying_card_rects.append(flying_card)

	var fly_time : float = GameState.pack_time(CARD_FLY_OFF_TIME)
	var heading  : float = deg_to_rad(randf_range(-CARD_FLY_ANGLE_MAX_DEG, CARD_FLY_ANGLE_MAX_DEG))

	# Travel only as far as it takes to leave by whichever edge the heading actually reaches first.
	# Solving for the top edge alone would send a steeply-angled card down a far longer path in the
	# same time, so the steeper the throw the faster it would appear to move. Measured from the
	# card's centre, using its half-diagonal as its reach so a spinning corner can never clip back in.
	var viewport_size : Vector2 = get_viewport().get_visible_rect().size
	var centre : Vector2 = flying_card.position + _actual_card_size / 2.0
	var reach  : float   = (_actual_card_size.length() / 2.0) + CARD_FLY_CLEARANCE
	var travel : float   = (centre.y + reach) / cos(heading)
	if absf(sin(heading)) > 0.001:
		var to_side : float = (viewport_size.x + reach - centre.x) if heading > 0.0 else (centre.x + reach)
		travel = minf(travel, to_side / absf(sin(heading)))
	var fly_to : Vector2 = flying_card.position + Vector2(sin(heading), -cos(heading)) * travel

	# Spin is expressed in rotations per second, so the tumble stays consistent when the player
	# changes the pack speed — a faster setting means less total rotation, not a faster spin.
	var spin_deg : float = randf_range(CARD_SPIN_MIN_RPS, CARD_SPIN_MAX_RPS) * 360.0 * fly_time
	if randf() < 0.5:
		spin_deg = -spin_deg

	var fly_tw := create_tween()
	fly_tw.set_parallel(true)
	fly_tw.tween_property(flying_card, "position", fly_to, fly_time).set_ease(Tween.EASE_IN)
	fly_tw.tween_property(flying_card, "rotation_degrees", spin_deg, fly_time)
	fly_tw.chain().tween_callback(Callable(self, "_on_flying_card_finished").bind(flying_card))

	_face_card_rect = null
	_current_card_index += 1

	if _current_card_index >= _pack_cards.size():
		_waiting_for_advance = false
		_show_card_summary()
		return

	# Promote next card immediately — it was already rendered underneath
	_face_card_rect          = _stack_rects[_current_card_index]
	_face_card_rect.size     = _actual_card_size
	_face_card_rect.position = _card_pos
	_face_card_rect.scale    = Vector2(1.0, 1.0)

	var next_id : String = _pack_cards[_current_card_index].get("id", "")
	if _new_card_ids.has(next_id):
		_show_new_label(_face_card_rect)

	if _bonus_indices.has(_current_card_index):
		_show_bonus_label(_face_card_rect)

	_active_particles    = new_particles
	_waiting_for_advance = true


# Untyped: clicking through fast frees a card still in flight (_show_card_summary), and a typed
# TextureRect argument refuses the freed object with "Cannot convert argument 1 from Object to Object".
func _on_flying_card_finished(card_rect) -> void:
	if card_rect != null and is_instance_valid(card_rect):
		_flying_card_rects.erase(card_rect)
		card_rect.queue_free()


func _show_card_summary() -> void:
	_waiting_for_advance = false

	# Clean up any cards still in flight
	for c in _flying_card_rects:
		if c != null and is_instance_valid(c):
			c.queue_free()
	_flying_card_rects.clear()

	if _active_particles != null and is_instance_valid(_active_particles):
		_active_particles.queue_free()
	_active_particles = null

	var viewport_size      : Vector2 = get_viewport().get_visible_rect().size
	var card_count         : int     = _pack_cards.size()
	var gap                : float   = 8.0
	var horizontal_padding : float   = 40.0
	# A normal booster is one row of 10. The bigger one-off packs (Olly's bonus packs, up
	# to 18 cards) wrap onto as many rows as SUMMARY_MAX_PER_ROW needs, evenly filled.
	var rows               : int     = int(ceil(float(card_count) / float(SUMMARY_MAX_PER_ROW)))
	var per_row            : int     = int(ceil(float(card_count) / float(rows)))
	var available_w        : float   = viewport_size.x - (horizontal_padding * 2.0) - (gap * (per_row - 1))
	var card_w             : float   = available_w / float(per_row)
	var card_aspect        : float   = CARD_DISPLAY_SIZE.x / CARD_DISPLAY_SIZE.y
	var card_h             : float   = card_w / card_aspect
	var max_h              : float   = (viewport_size.y * 0.8 - gap * (rows - 1)) / float(rows)
	if card_h > max_h:
		card_h = max_h
		card_w = card_h * card_aspect
	var summary_size : Vector2 = Vector2(card_w, card_h)
	var block_h      : float   = card_h * rows + gap * (rows - 1)

	var summary_rects : Array = []
	for i in range(card_count):
		var cd  : Dictionary = _pack_cards[i]
		var tex : Texture2D  = _load_card_texture(cd.get("id", ""), summary_size)
		var rect := TextureRect.new()
		rect.texture             = tex
		rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode        = TextureRect.STRETCH_SCALE
		rect.custom_minimum_size = summary_size
		rect.size                = summary_size
		# Each row is centred on its own, so a short last row sits in the middle.
		var row        : int   = i / per_row
		var in_row     : int   = mini(per_row, card_count - row * per_row)
		var row_w      : float = (card_w * in_row) + (gap * (in_row - 1))
		var start_x    : float = (viewport_size.x - row_w) / 2.0
		var row_y      : float = (viewport_size.y - block_h) / 2.0 + row * (card_h + gap)
		rect.position            = Vector2(start_x + (i % per_row) * (card_w + gap), row_y)
		rect.pivot_offset        = summary_size / 2.0
		rect.modulate.a          = 0.0
		rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(rect)
		summary_rects.append(rect)

	var fade_tw := create_tween()
	fade_tw.set_parallel(true)
	for rect in summary_rects:
		fade_tw.tween_property(rect, "modulate:a", 1.0, GameState.pack_time(0.35))
	await fade_tw.finished

	# Sparkle on any holo rares in the summary row
	for i in range(card_count):
		if _pack_cards[i].get("rarity", "") == "Rare Holo":
			_start_holo_sparkle(summary_rects[i], _pack_cards[i], true)

	_showing_summary = true


# ── Card generation ────────────────────────────────────────

## A one-off pack with fixed contents (GameState.FIXED_PACKS, keyed by the art id).
## The cards are looked up in their own sets and saved set by set, in pack order.
func _open_fixed_pack(art_id: String) -> void:
	_bonus_indices.clear()
	_pack_cards = []
	var by_set : Dictionary = {}
	var set_cache : Dictionary = {}
	for card_id in GameState.FIXED_PACKS[art_id]:
		var set_id : String = String(card_id).split("-")[0]
		if not set_cache.has(set_id):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(CARD_SET_DATA_PATH + set_id + ".json"))
			var index : Dictionary = {}
			if parsed is Array:
				for c in parsed:
					index[c.get("id", "")] = c
			set_cache[set_id] = index
		var card : Dictionary = set_cache[set_id].get(card_id, {})
		if card.is_empty():
			push_error("PackOpeningManager: fixed pack %s names unknown card %s" % [art_id, card_id])
			continue
		_pack_cards.append(card)
		if not by_set.has(set_id):
			by_set[set_id] = []
		by_set[set_id].append(card)
	_new_card_ids = {}
	for set_id in by_set:
		_new_card_ids.merge(_save_cards_to_player(set_id, by_set[set_id]))


func _generate_pack_cards(set_id: String) -> Array:
	_bonus_indices.clear()
	var json_path := CARD_SET_DATA_PATH + set_id + ".json"
	var file := FileAccess.open(json_path, FileAccess.READ)
	if file == null:
		push_error("PackOpeningManager: cannot open card set: " + json_path)
		return []
	var all_cards = JSON.parse_string(file.get_as_text())
	file.close()
	if not all_cards is Array:
		push_error("PackOpeningManager: unexpected card set format in " + json_path)
		return []

	var commons    : Array = []
	var uncommons  : Array = []
	var rares      : Array = []   # Non-holo rares only
	var holo_rares : Array = []   # Rare Holo only — pulled exclusively for god packs
	var rare_pool  : Array = []   # rares + holo_rares — used for the standard rare slot

	for card in all_cards:
		if _is_basic_energy(card):
			continue
		match card.get("rarity", ""):
			"Common":    commons.append(card)
			"Uncommon":  uncommons.append(card)
			"Rare":
				rares.append(card)
				rare_pool.append(card)
			"Rare Holo":
				holo_rares.append(card)
				rare_pool.append(card)

	# ── Pack counters ───────────────────────────────────────────
	# Two of them, and they are deliberately different numbers.
	#
	# packs_opened_total is the lifetime stat the trainer card shows: EVERY pack counts,
	# weighted ones included.
	#
	# packs_opened_standard drives the god pack, and only full-price packs move it. If the
	# discounted weighted packs counted, a player could walk the odometer up to 99 on cheap
	# rare-less packs and then buy their guaranteed 100th at full price — the god pack has to
	# be earned by the packs that could actually have contained it.
	var pack_number: int = int(GameState.progress.get("packs_opened_total", 0)) + 1
	GameState.progress["packs_opened_total"] = pack_number

	var standard_number: int = int(GameState.progress.get("packs_opened_standard", 0))
	if not _weighted_pack:
		standard_number += 1
		GameState.progress["packs_opened_standard"] = standard_number
	GameState.save_progress()
	GameState.add_pack_opened_time()
	RegistrationReminders.note_pack_opened()   # day 3: counts toward the "get to the Town Hall" calls

	# ── Weighted pack ───────────────────────────────────────────
	# The Weighed Pack Seller's discounted stock: still 10 cards, but the rare slot becomes a
	# fourth uncommon. No rare, no bonus rare, no god pack — that is what the discount buys.
	if _weighted_pack:
		var w_result   : Array      = []
		var w_used     : Dictionary = {}
		for _i in range(WEIGHTED_COMMONS):
			var w_common := _pick_unique(commons, w_used)
			if not w_common.is_empty():
				w_result.append(w_common)
		for _i in range(WEIGHTED_UNCOMMONS):
			var w_uncommon := _pick_unique(uncommons, w_used)
			if not w_uncommon.is_empty():
				w_result.append(w_uncommon)
		return w_result

	# ── God-pack check ──────────────────────────────────────────
	# Every Nth standard pack (N = GOD_PACK_GUARANTEE) is a guaranteed god pack; otherwise a
	# flat GOD_PACK_CHANCE roll per pack. The natural roll does NOT reset the modulo cadence —
	# pack 100, 200, 300… are always god packs no matter how lucky the player was beforehand.
	#
	# A new-player lockout gates the whole feature: god packs are unavailable for the first
	# GOD_PACK_UNLOCK_AT packs so beginners don't stumble into one before they understand the
	# game. The counter still ticks from pack 1, so the first guaranteed god pack still lands
	# at pack 100 (80 packs after the lockout lifts at pack 20).
	var god_pack_available: bool = standard_number > GOD_PACK_UNLOCK_AT
	var is_god_pack: bool = god_pack_available \
			and ((standard_number % GOD_PACK_GUARANTEE == 0) or (randf() < GOD_PACK_CHANCE))

	if is_god_pack and holo_rares.size() > 0:
		GameState.bump_counter("god_packs_opened")   # MEDALS: the secret "Super Lucky!" medal
		print("PACK_OPENING: GOD PACK at standard pack #", standard_number, " (", holo_rares.size(), " unique Rare Holos in set)")
		var god_result : Array = []
		var god_used   : Dictionary = {}
		for _i in range(GOD_PACK_SIZE):
			var pick := _pick_unique(holo_rares, god_used)
			if not pick.is_empty():
				god_result.append(pick)
				# Every card of a god pack is a bonus, so all of them get the flourish.
				_bonus_indices[god_result.size() - 1] = true
		return god_result

	# ── Standard pack ───────────────────────────────────────────
	# ISSUE #197: A PACK IS ALWAYS TEN CARDS.
	#
	# The bonus rare used to be an ELEVENTH card bolted onto a full pack, at a 25%
	# roll. It is half as likely now, and it REPLACES a common rather than adding
	# to the pack — so a lucky pack is 5 commons, 3 uncommons, the normal rare and
	# then the bonus rare, in that order, and every pack the player opens has the
	# same number of cards in it whatever it rolled.
	var bonus_rare : bool  = randf() < BONUS_RARE_CHANCE and rare_pool.size() > 0
	var result     : Array = []
	var used_ids   : Dictionary = {}

	# One fewer common on a bonus-rare pack — that is the slot the extra rare takes.
	var common_count : int = PACK_COMMONS - (1 if bonus_rare else 0)
	for _i in range(common_count):
		var pick := _pick_unique(commons, used_ids)
		if not pick.is_empty():
			result.append(pick)

	for _i in range(PACK_UNCOMMONS):
		var pick := _pick_unique(uncommons, used_ids)
		if not pick.is_empty():
			result.append(pick)

	if rare_pool.size() > 0:
		var pick := _pick_unique(rare_pool, used_ids)
		if not pick.is_empty():
			result.append(pick)

	if bonus_rare:
		var pick := _pick_unique(rare_pool, used_ids)
		if not pick.is_empty():
			result.append(pick)
			# The extra rare always lands last, so it is the final card revealed.
			_bonus_indices[result.size() - 1] = true

	return result


## ISSUE #197: the standard pack's shape, and the bonus-rare roll.
## Halved from 0.25. The bonus rare no longer makes an 11th card — it takes a
## common's slot, so PACK_COMMONS drops to 5 on a pack that rolls it and the pack
## is ten cards either way.
const BONUS_RARE_CHANCE := 0.125
const PACK_COMMONS      := 6
const PACK_UNCOMMONS    := 3


func _pick_unique(pool: Array, used_ids: Dictionary) -> Dictionary:
	if pool.is_empty():
		return {}
	var indices : Array = range(pool.size())
	indices.shuffle()
	for i in indices:
		var card : Dictionary = pool[i]
		var id   : String     = card.get("id", "")
		if not used_ids.has(id):
			used_ids[id] = true
			return card
	return pool[randi() % pool.size()]


func _is_basic_energy(card: Dictionary) -> bool:
	if card.get("supertype", "") != "Energy":
		return false
	for st in card.get("subtypes", []):
		if st == "Basic":
			return true
	return false


func _save_cards_to_player(set_id: String, cards: Array) -> Dictionary:
	if cards.is_empty():
		return {}

	var json_path := GameState.OWNED_CARDS_FOLDER + set_id + "_player_owned_cards.json"

	var file := FileAccess.open(json_path, FileAccess.READ)
	var data : Dictionary = {"owned_cards": []}
	if file != null:
		var parsed = JSON.parse_string(file.get_as_text())
		file.close()
		if parsed is Dictionary:
			data = parsed

	var new_card_ids : Dictionary = {}

	for card in cards:
		var card_id : String = card.get("id", "")
		if card_id == "":
			continue
		var found := false
		for entry in data["owned_cards"]:
			if entry["card_id"] == card_id:
				if entry["owned"] == 0:
					new_card_ids[card_id] = true
				entry["owned"] = entry["owned"] + 1
				GameState.medals_dirty = true   # MEDALS
				found = true
				break
		if not found:
			new_card_ids[card_id] = true
			data["owned_cards"].append({"card_id": card_id, "owned": 1})

	data["set_unlocked"] = true
	GameState.invalidate_set_unlocks()   # MEDALS + the one set-unlock check
	# AUDIT 2026-11-24: safe save - a crash mid-write must not lose the set's collection.
	if not GameState.write_text_atomic(json_path, JSON.stringify(data, "\t")):
		push_error("PackOpeningManager: cannot write " + json_path)
	return new_card_ids


func _load_card_texture(card_id: String, target_size: Vector2) -> Texture2D:
	var parts := card_id.split("-")
	if parts.size() < 2:
		return _load_texture("res://Image_Assets/null.png")
	var card_set : String = parts[0]
	var path     : String
	if target_size.x < 250 or target_size.y < 350:
		path = "res://Image_Assets/Card_Image_Library/" + card_set + "/Small/" + AssetLookup.card_image_name(card_id) + ".png"
	else:
		path = "res://Image_Assets/Card_Image_Library/" + card_set + "/Large/" + AssetLookup.card_image_name(card_id) + ".png"
	var tex := SceneCache.card_texture(path) if "/Small/" in path else _load_texture(path)
	if tex == null:
		tex = _load_texture("res://Image_Assets/null.png")
	return tex


func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path)


# ── Holo sparkle ──────────────────────────────────────────
# Tuning constants — big card reveal (face card, one at a time)
const SPARKLE_BIG_AMOUNT       : int   = 216   # 180 × 1.2
const SPARKLE_BIG_LIFETIME     : float = 2.16  # 1.8 × 1.2
const SPARKLE_BIG_SCALE_MIN    : float = 4.32  # 3.6 × 1.2
const SPARKLE_BIG_SCALE_MAX    : float = 11.52 # 9.6 × 1.2
const SPARKLE_BIG_EXPLOSIVENESS: float = 0.4

# Tuning constants — summary row (all cards shown small side-by-side)
const SPARKLE_SMALL_AMOUNT       : int   = 96   # 120 × 0.8
const SPARKLE_SMALL_LIFETIME     : float = 1.44 # 1.2 × 1.2
const SPARKLE_SMALL_SCALE_MIN    : float = 1.92 # 2.4 × 0.8
const SPARKLE_SMALL_SCALE_MAX    : float = 5.12 # 6.4 × 0.8
const SPARKLE_SMALL_EXPLOSIVENESS: float = 0.32 # 0.4 × 0.8

func _start_holo_sparkle(card_rect: TextureRect, card_data: Dictionary,
		is_summary: bool = false) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	_overlay.add_child(particles)

	var card_size : Vector2 = card_rect.size
	particles.global_position       = card_rect.global_position + card_size / 2.0
	particles.z_index               = card_rect.z_index + 1
	particles.amount                = SPARKLE_SMALL_AMOUNT        if is_summary else SPARKLE_BIG_AMOUNT
	particles.lifetime              = SPARKLE_SMALL_LIFETIME      if is_summary else SPARKLE_BIG_LIFETIME
	particles.one_shot              = false
	particles.explosiveness         = SPARKLE_SMALL_EXPLOSIVENESS if is_summary else SPARKLE_BIG_EXPLOSIVENESS
	particles.emitting              = true
	particles.emission_shape        = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = card_size / 2.0
	particles.direction             = Vector2(0, 0)
	particles.initial_velocity_min  = 0.0
	particles.initial_velocity_max  = 0.0
	particles.gravity               = Vector2(0, 0)
	particles.scale_amount_min      = SPARKLE_SMALL_SCALE_MIN if is_summary else SPARKLE_BIG_SCALE_MIN
	particles.scale_amount_max      = SPARKLE_SMALL_SCALE_MAX if is_summary else SPARKLE_BIG_SCALE_MAX

	var sparkle_colour : Color = _get_holo_sparkle_colour(card_data)
	var bright         : Color = sparkle_colour.lightened(1)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(bright.r, bright.g, bright.b, 0.0))
	gradient.add_point(0.3, sparkle_colour)
	gradient.add_point(0.5, bright)
	gradient.set_color(3, Color(sparkle_colour.r, sparkle_colour.g, sparkle_colour.b, 0.0))
	particles.color_ramp = gradient

	return particles


func _get_holo_sparkle_colour(card_data: Dictionary) -> Color:
	var supertype : String = card_data.get("supertype", "")
	if supertype == "Pokémon" or supertype == "Pokemon":
		var types = card_data.get("types", [])
		if types.size() > 0:
			return _get_type_colour(types[0])
	return Color(0.85, 0.85, 0.9)


func _get_type_colour(type_name: String) -> Color:
	match type_name.to_lower():
		"fire":      return Color(1.0, 0.2, 0.1)
		"water":     return Color(0.2, 0.5, 1.0)
		"grass":     return Color(0.2, 0.8, 0.3)
		"lightning": return Color(1.0, 0.9, 0.1)
		"darkness":  return Color(0.15, 0.1, 0.2)
		"psychic":   return Color(0.55, 0.1, 1.0)
		"metal":     return Color(0.6, 0.6, 0.65)
		"fighting":  return Color(0.5, 0.3, 0.2)
		"dragon":    return Color(0.9, 0.7, 0.2)
		"fairy":     return Color(1.0, 0.4, 0.7)
		_:           return Color(1.0, 1.0, 1.0)


# ── Floating labels (NEW! / Bonus!) ───────────────────────
# The theme font (kenvector_future.ttf) ships in a single weight with no bold face, so "bold" has to
# be synthesised: a FontVariation emboldens the strokes without changing glyph advances, so the text
# thickens in place and the measured width is unchanged. Built once and reused by both labels.
const LABEL_EMBOLDEN : float = 0.6   # TWEAKABLE — 0.0 is the plain face, ~0.6 reads as bold

var _bold_font_cache : FontVariation = null

func _get_bold_font() -> FontVariation:
	if _bold_font_cache != null:
		return _bold_font_cache
	var base : Font = _theme_kenney.default_font
	if base == null:
		return null
	var variation := FontVariation.new()
	variation.base_font          = base
	variation.variation_embolden = LABEL_EMBOLDEN
	_bold_font_cache = variation
	return _bold_font_cache


# ── NEW label ─────────────────────────────────────────────
# TWEAKABLE. Rise distance and rise time set the drift SPEED between them (88 / 1.25 = 70 px/sec).
# To change how long the label lives without changing how fast it drifts, scale RISE_PX and
# RISE_TIME by the same factor — that ratio is the speed.
const NEW_LABEL_RISE_PX   : float   = 88.0
const NEW_LABEL_RISE_TIME : float   = 1.25
const NEW_LABEL_FADE_TIME : float   = 0.9
const NEW_LABEL_FONT_SIZE : int     = 78
const NEW_LABEL_OUTLINE   : int     = 8
const NEW_LABEL_SIZE      : Vector2 = Vector2(320, 110)  # "NEW!" at 78 measures 260 x 89
const NEW_LABEL_TOP_INSET : float   = 20.0               # How far below the card's top edge it starts

func _show_new_label(card_rect: TextureRect) -> void:
	var label := Label.new()
	label.text                 = "NEW!"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment   = VERTICAL_ALIGNMENT_TOP
	label.custom_minimum_size  = NEW_LABEL_SIZE
	label.size                 = NEW_LABEL_SIZE
	label.add_theme_color_override("font_color",         Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", NEW_LABEL_OUTLINE)
	label.add_theme_font_size_override("font_size", NEW_LABEL_FONT_SIZE)
	var bold : FontVariation = _get_bold_font()
	if bold != null:
		label.add_theme_font_override("font", bold)
	label.theme    = _theme_kenney
	label.z_index  = 100
	label.modulate = Color.WHITE

	var spawn_x : float = card_rect.position.x + (card_rect.size.x / 2.0) - (NEW_LABEL_SIZE.x / 2.0)
	var spawn_y : float = card_rect.position.y + NEW_LABEL_TOP_INSET
	label.position = Vector2(spawn_x, spawn_y)
	_overlay.add_child(label)

	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", spawn_y - NEW_LABEL_RISE_PX, GameState.pack_time(NEW_LABEL_RISE_TIME))
	tw.tween_property(label, "modulate:a", 0.0, GameState.pack_time(NEW_LABEL_FADE_TIME))
	tw.finished.connect(label.queue_free)


# ── Bonus label ───────────────────────────────────────────
# Shown on the extra rare a standard pack sometimes rolls (always the last card revealed) and on
# every card of a god pack. Same drift and fade as the NEW! label, half again the font size, and a
# rainbow that travels through the word while it rises.
# TWEAKABLE — RISE_PX / RISE_TIME is the drift speed, as with the NEW! label above.
const BONUS_LABEL_RISE_PX   : float   = 88.0
const BONUS_LABEL_RISE_TIME : float   = 1.25
const BONUS_LABEL_FADE_TIME : float   = 0.9
const BONUS_LABEL_FONT_SIZE : int     = 117               # NEW_LABEL_FONT_SIZE + 50%
const BONUS_LABEL_OUTLINE   : int     = 10
# "Bonus!" at 117 measures 555 x 133. RichTextLabel clips to its own rect, unlike Label — at the
# old 520 width the "!" fell outside the box and was cut off entirely, so keep real headroom here.
const BONUS_LABEL_SIZE      : Vector2 = Vector2(620, 170)
const BONUS_LABEL_TOP_INSET : float   = 130.0             # Sits below NEW!, so both can show at once
const BONUS_RAINBOW_FREQ    : float   = 1.0               # Colour cycles per second
const BONUS_RAINBOW_SAT     : float   = 0.9               # 0 = white, 1 = fully saturated hues
const BONUS_RAINBOW_VAL     : float   = 1.0               # Brightness

func _show_bonus_label(card_rect: TextureRect) -> void:
	# RichTextLabel rather than Label purely for BBCode's built-in [rainbow], which offsets the hue
	# per character and advances it every frame — that is the colour wave running through the word.
	var label := RichTextLabel.new()
	label.bbcode_enabled      = true
	label.scroll_active       = false
	label.autowrap_mode       = TextServer.AUTOWRAP_OFF   # One word on one line, never rewrapped
	label.custom_minimum_size = BONUS_LABEL_SIZE
	label.size                = BONUS_LABEL_SIZE
	label.add_theme_font_size_override("normal_font_size", BONUS_LABEL_FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", BONUS_LABEL_OUTLINE)
	var bold : FontVariation = _get_bold_font()
	if bold != null:
		label.add_theme_font_override("normal_font", bold)
	label.theme        = _theme_kenney
	label.z_index      = 100
	label.modulate     = Color.WHITE
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "[center][rainbow freq=%s sat=%s val=%s]Bonus![/rainbow][/center]" % [
			BONUS_RAINBOW_FREQ, BONUS_RAINBOW_SAT, BONUS_RAINBOW_VAL]

	var spawn_x : float = card_rect.position.x + (card_rect.size.x / 2.0) - (BONUS_LABEL_SIZE.x / 2.0)
	var spawn_y : float = card_rect.position.y + BONUS_LABEL_TOP_INSET
	label.position = Vector2(spawn_x, spawn_y)
	_overlay.add_child(label)

	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", spawn_y - BONUS_LABEL_RISE_PX, GameState.pack_time(BONUS_LABEL_RISE_TIME))
	tw.tween_property(label, "modulate:a", 0.0, GameState.pack_time(BONUS_LABEL_FADE_TIME))
	tw.finished.connect(label.queue_free)

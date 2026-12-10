extends Node

# ============================================================
# TOUCH GESTURES - play by finger (a phone streaming the game, or a touch screen)
# ============================================================
# Made by InputDevice at startup and kept as the LAST child of the tree root, so its
# _input sees every event before any scene does. Godot turns the first finger into the
# mouse by itself (emulate_mouse_from_touch), so taps are clicks and drags are drags
# already - this adds the two things a finger cannot do with a mouse's buttons:
#
#   LONG PRESS = PREVIEW (on the open overworld map: the MENU - the touch Escape). Hold a finger (or the left button) still on something for
#     LONG_PRESS_TIME: it is enlarged exactly as holding Shift does (a virtual Shift is
#     held down, so every screen's existing preview opens - match cards, the deck
#     builder, coins, sleeves, costumes, the field guide). Lift the finger to close it.
#     That release never counts as a click: Hand_Drag forgets the press and the release
#     is moved off-screen, so buttons and cards under the finger do not fire.
#
#   TWO-FINGER TAP = CANCEL / BACK. A second finger down and both up quickly without
#     sliding sends Escape - the same as the back key everywhere (in a match with nothing
#     to back out of, that opens the pause menu). Needs real touch: a streaming app that
#     passes touches through (Moonlight ZWM does), or a touch screen.
#
# Escape and Shift are "mouse companion" keys (UIInput), so neither flips the game into
# keyboard mode and no cursor rings appear.
#
# ISSUE #607 (touch - full feature set), on top of the above:
#   HOLD = SPACE on the open map at a fishing spot or while crouched: a long press holds a virtual Space
#     until the finger lifts. Fishing: the bait cards open as with a held Space, SLIDE left / right picks a
#     bait, slide DOWN puts the cards away, lift = cast. Crouched: the net comes up, lift = swing.
#   CROUCH button (bottom-left of the open map, touch only) toggles a held Ctrl.
#   DOUBLE TAP in a match = Alt+click (the Active / Bench viewer, the large hand).
#   PINCH = the mouse wheel at the fingers' midpoint (world map + overworld camera zoom).
#   The fishing minigame reads the finger itself (Fishing_Minigame._touch_input), and the match shows an
#   Undo button on "You played X!" (Main_Match _sync_touch_undo).
# ============================================================

# -- TWEAKABLE ------------------------------------------------
const LONG_PRESS_TIME := 0.45      # seconds held still before the preview opens
const LONG_PRESS_MOVE := 14.0      # px the finger may drift and still count as "still"
const TWO_FINGER_TIME := 0.35      # seconds from second finger down to both up
const TWO_FINGER_MOVE := 30.0      # px either finger may slide and still be a tap

var _press_at: Vector2 = Vector2.ZERO
var _press_ms: int = -1            # -1 = no left press being timed
var _long_fired := false
var _long_menu := false            # the hold opened the overworld menu: swallow the lift

var _touch_down: Dictionary = {}   # finger index -> start position
var _two_ms: int = -1              # when the second finger landed (-1 = none)
var _two_cancelled := false
var _two_fired := false            # the tap went through: swallow the first finger's release
var _first_down_ms: int = 0        # when the gesture's first finger landed

# -- ISSUE #607 -------------------------------------------------
const DOUBLE_TAP_TIME := 0.30      # TWEAKABLE: seconds between two taps for a double tap (= Alt+click in a match)
const DOUBLE_TAP_MOVE := 40.0      # TWEAKABLE: px the second tap may land from the first
const BAIT_SLIDE_STEP := 70.0      # TWEAKABLE: finger px per bait card while holding at a fishing spot
const BAIT_CANCEL_SLIDE := 140.0   # TWEAKABLE: finger px slid DOWN that puts the bait cards away
const PINCH_STEP := 1.12           # TWEAKABLE: finger spread ratio per mouse-wheel notch
const CROUCH_BTN_SIZE := Vector2(150.0, 64.0)   # TWEAKABLE
const CROUCH_BTN_MARGIN := 24.0                 # TWEAKABLE: px from the bottom-left corner

var _hold_space := false           # a long press is holding a virtual Space (fishing / bug net)
var _hold_slide := Vector2.ZERO
var _last_tap_ms: int = -100000
var _last_tap_at := Vector2.ZERO
var _alt_release := false          # the release of a double tap gets Alt too
var _touch_pos: Dictionary = {}    # finger index -> where it is now (pinch)
var _pinch_last := -1.0
var _crouch_on := false
var _hud: CanvasLayer = null
var _crouch_btn: Button = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_disable_native_touch_scroll()


func _process(_delta: float) -> void:
	_stay_last()
	# The finger is up but its release never reached here (the match intro overlay swallows
	# every input while it runs, a scene change, an alt-tab): disarm, and let go of the virtual
	# Shift if it was holding a preview open - otherwise the preview sticks and follows the
	# finger round the hand.
	_sync_crouch_hud()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if _hold_space:
			_end_space_hold()
		if _long_fired:
			print("TOUCH: release missed - closing the preview")
			_send_key(KEY_SHIFT, false)
			_long_fired = false
		_press_ms = -1
		return
	if _press_ms >= 0 and not _long_fired and _two_ms < 0 \
			and Time.get_ticks_msec() - _press_ms >= int(LONG_PRESS_TIME * 1000.0):
		_fire_long_press()


## _input runs last-child-first: stay at the end of the root so this sees events before
## any scene. The match transition overlay also wants to be last while it runs (it swallows
## everything anyway), so it is left there.
func _stay_last() -> void:
	var root := get_parent()
	if root == null:
		return
	var last := root.get_child(root.get_child_count() - 1)
	if last != self and not (last is MatchTransition):
		root.move_child(self, -1)


func _input(event: InputEvent) -> void:
	_track_pointer_visibility(event)
	if event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
		return
	if event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touch_down.has(d.index) and d.position.distance_to(_touch_down[d.index]) > TWO_FINGER_MOVE:
			_two_cancelled = true
		_touch_pos[d.index] = d.position
		_pinch()
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _hold_space:
			_slide_bait(mm.relative)
			return
		if _press_ms >= 0 and not _long_fired and mm.position.distance_to(_press_at) > LONG_PRESS_MOVE:
			_press_ms = -1   # it moved: a drag, not a long press
			if _scroll_box != null and not _scrolling and _two_ms < 0:
				_scrolling = true
				_scroll_rest = Vector2.ZERO
				# Whatever the press started (a card pick-up in the match) is a scroll now.
				var hd = _hand_drag()
				if hd != null:
					hd.cancel_press()
				print("TOUCH: drag -> scroll ", _scroll_box.name)
		if _scrolling and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_scroll_by(mm.relative)
		return
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_double_tap_alt(mb)
		# Never start a new gesture with the last one's virtual Shift still down.
		if _long_fired:
			_send_key(KEY_SHIFT, false)
		_press_at = mb.position
		_press_ms = Time.get_ticks_msec()
		_long_fired = false
		_scrolling = false
		_scroll_box = _scroll_box_under(mb.position)
		return
	# Left release. Godot sends the first finger's mouse release BEFORE its touch release, so a
	# two-finger gesture still in progress (_two_ms set) must swallow it too, or the tap lands as
	# a click under the first finger. A drag that scrolled is not a click either.
	if _alt_release:
		mb.alt_pressed = true
		_alt_release = false
	if _hold_space:
		_end_space_hold()
	var swallow := _long_fired or _long_menu or _two_fired or _two_ms >= 0 or _scrolling
	_scrolling = false
	_scroll_box = null
	_long_menu = false
	if _long_fired:
		_send_key(KEY_SHIFT, false)   # closes the preview
	_press_ms = -1
	_long_fired = false
	_two_fired = false
	if swallow:
		_forget_click(mb)


## MOUSE POINTER ON TOUCH. A finger has no pointer, so the arrow left sitting where the last
## tap landed is just clutter on a phone stream. A real touch (InputEventScreenTouch) hides the
## pointer; the real mouse moving shows it again. Godot's own touch-made mouse events carry
## DEVICE_ID_EMULATION, so they never count as "the mouse moved".
func _track_pointer_visibility(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if (event as InputEventScreenTouch).pressed:
			_set_pointer_visible(false)
		return
	if event is InputEventMouseMotion:
		if event.device != InputEvent.DEVICE_ID_EMULATION \
				and (event as InputEventMouseMotion).relative.length() > 0.0:
			_set_pointer_visible(true)


func _set_pointer_visible(show: bool) -> void:
	var want := Input.MOUSE_MODE_VISIBLE if show else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want


func _on_touch(t: InputEventScreenTouch) -> void:
	_pinch_last = -1.0
	if t.pressed:
		_touch_pos[t.index] = t.position
		_touch_down[t.index] = t.position
		if _touch_down.size() == 1:
			_first_down_ms = Time.get_ticks_msec()
		elif _touch_down.size() == 2:
			_two_ms = Time.get_ticks_msec()
			_two_cancelled = false
			_press_ms = -1   # a second finger is never a long press
		elif _touch_down.size() > 2:
			_two_cancelled = true
		return
	_touch_down.erase(t.index)
	_touch_pos.erase(t.index)
	if _touch_down.is_empty() and _two_ms >= 0:
		var quick: bool = Time.get_ticks_msec() - _two_ms <= int(TWO_FINGER_TIME * 1000.0)
		if quick and not _two_cancelled:
			_two_fired = true
			# 2026-12-09: first finger on a right-clickable tile (UIKit.mark_touch_secondary - the
			# deck builder's cards / energy icons / viewer rows) = a right click there, else back.
			var tile: Control = UIKit.touch_secondary_tile
			if tile != null and is_instance_valid(tile) and tile.is_visible_in_tree() \
					and UIKit.touch_secondary_ms >= _first_down_ms:
				print("TOUCH: two-finger tap -> right click on ", tile.name)
				UIKit.touch_secondary_tile = null
				_send_secondary.call_deferred(tile)
			else:
				print("TOUCH: two-finger tap -> back")
				# Deferred: the first finger's mouse release is still on its way and the match
				# ignores Escape mid-click - send it once that release has gone through.
				_send_back.call_deferred()
		_two_ms = -1


## PRESS AND DRAG = SCROLL (finger or mouse). A press inside a scrolling list or grid that
## slides past LONG_PRESS_MOVE drags it - up / down and left / right - the content following
## the finger like a phone. The release is swallowed, so a scroll never presses the card or
## button it started on. Holding still is still the long-press preview; tapping still clicks.
## Not started on sliders or text boxes (they drag / select themselves).
## 2026-12-09 (user, iPad): this used to stand down on a real touchscreen and leave it to Godot's
## own touch drag-scroll - but that only works on the gaps between items (a Button or card tile
## swallows the drag), so lists could not be scrolled at all. Now this does it everywhere, and on
## a touchscreen Godot's own drag-scroll is switched off (_disable_native_touch_scroll) so a drag
## over a gap does not scroll twice. Mouse / Moonlight play is unchanged.
const SCROLL_SPEED := 1.0          # TWEAKABLE: content px moved per finger px
const NATIVE_SCROLL_OFF := 1000000  # scroll_deadzone that Godot's own touch drag never passes


## Touchscreen only: every ScrollContainer, now and later, gets a deadzone no drag can pass.
func _disable_native_touch_scroll() -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	for s in get_tree().root.find_children("*", "ScrollContainer", true, false):
		(s as ScrollContainer).scroll_deadzone = NATIVE_SCROLL_OFF
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is ScrollContainer:
			(n as ScrollContainer).scroll_deadzone = NATIVE_SCROLL_OFF)

var _scrolling := false
var _scroll_box: ScrollContainer = null
var _scroll_rest := Vector2.ZERO   # sub-pixel remainder (scroll values are whole pixels)


## The ScrollContainer a press here would drag, or null: the nearest one round the control
## under the pointer, else the last-drawn visible one that holds the point (popups are added
## after the screen under them, so last = top-most). It must have something to scroll.
func _scroll_box_under(at: Vector2) -> ScrollContainer:
	# A finger's tap arrives with no motion before it, so the hovered control can still be the
	# one under the LAST tap - only trust it when it is really under this press.
	var hovered: Control = get_viewport().gui_get_hovered_control()
	if hovered != null and not hovered.get_global_rect().has_point(at):
		hovered = null
	if hovered is Range or hovered is LineEdit or hovered is TextEdit:
		return null
	var box := _find_scroll_box(hovered, at)
	if box == null:
		return null
	var v := box.get_v_scroll_bar()
	var h := box.get_h_scroll_bar()
	var can_v: bool = v != null and v.max_value - v.page > 0.5
	var can_h: bool = h != null and h.max_value - h.page > 0.5
	return box if can_v or can_h else null


func _find_scroll_box(hovered: Control, at: Vector2) -> ScrollContainer:
	var n: Node = hovered
	while n != null:
		if n is ScrollContainer and (n as ScrollContainer).is_visible_in_tree():
			return n as ScrollContainer
		n = n.get_parent()
	var found: ScrollContainer = null
	for s in get_tree().root.find_children("*", "ScrollContainer", true, false):
		var sc := s as ScrollContainer
		if sc.is_visible_in_tree() and sc.get_global_rect().has_point(at):
			found = sc
	return found


func _scroll_by(finger_move: Vector2) -> void:
	if _scroll_box == null or not is_instance_valid(_scroll_box) or not _scroll_box.is_visible_in_tree():
		return
	# Fingers up = content up = further down the list.
	_scroll_rest -= finger_move * SCROLL_SPEED
	var step := Vector2(roundf(_scroll_rest.x), roundf(_scroll_rest.y))
	_scroll_rest -= step
	if step.y != 0.0:
		_scroll_box.scroll_vertical += int(step.y)
	if step.x != 0.0:
		_scroll_box.scroll_horizontal += int(step.x)


func _fire_long_press() -> void:
	# The match intro (or the way back) owns the screen: this hold is not a gesture. Disarm
	# rather than wait - waiting is how a press from tapping "Yes" fired once the intro ended.
	if MatchTransition.is_active() or MatchTransition.is_returning():
		_press_ms = -1
		return
	# ISSUE #607: the fishing minigame reads the finger itself - no preview / menu over it.
	if not get_tree().get_nodes_in_group("fishing_minigame").is_empty():
		_press_ms = -1
		return
	# On the open overworld map (player free to walk) a still hold OPENS THE MENU - the touch
	# stand-in for Escape. (A preview means nothing there, and its virtual Shift would make the
	# player run.) The lift that follows is swallowed, so it cannot tap a menu tile.
	var pl = MapManager.get("_player")
	if pl != null and is_instance_valid(pl) and pl.is_inside_tree() and pl.get("can_move") == true \
			and not MapManager.overworld_paused:
		# ISSUE #607: at a fishing spot, or crouched, the hold is a held SPACE (bait cards / bug net).
		if _wants_space_hold(pl):
			_press_ms = -1
			_long_menu = true   # the lift is not a tap
			_hold_space = true
			_hold_slide = Vector2.ZERO
			print("ISSUE #607 FIX ACTIVE: long press -> held Space (", "net" if UIInput.is_sneak_held() else "fishing", ")")
			_send_key(KEY_SPACE, true)
			return
		_press_ms = -1
		_long_menu = true
		print("TOUCH: long press on the map -> menu")
		_send_key(KEY_ESCAPE, true)
		_send_key(KEY_ESCAPE, false)
		return
	_long_fired = true
	print("TOUCH: long press -> preview")
	# The press may have started a pick-up / drag in the match: it is a preview now.
	var hd = _hand_drag()
	if hd != null:
		hd.cancel_press()
	_send_key(KEY_SHIFT, true)


## The finger's release after a gesture must not land as a click: the match's hand handler
## forgets the press, and the release itself is moved far off-screen - a Button only fires
## when released over itself, and the deck builder only adds a copy then too.
func _forget_click(mb: InputEventMouseButton) -> void:
	var hd = _hand_drag()
	if hd != null:
		hd.cancel_press()
	mb.position = Vector2(-100000.0, -100000.0)
	mb.global_position = mb.position


func _hand_drag() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	var hd = scene.get("hand_drag")
	return hd if hd != null and is_instance_valid(hd) and hd.has_method("cancel_press") else null


func _send_key(key: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.physical_keycode = key
	e.pressed = down
	e.device = UIInput.TOUCH_KEY_DEVICE   # ISSUE #607: InputDevice keeps treating this as touch
	Input.parse_input_event(e)


# ============================================================
# ISSUE #607 - TOUCH: FULL FEATURE SET
# ============================================================

## A long press on the open map holds Space here: crouched (the bug net) or standing in fishing water.
func _wants_space_hold(pl: Node) -> bool:
	if UIInput.is_sneak_held():
		return true
	for z in get_tree().get_nodes_in_group("fishing_zone"):
		if z.has_method("direction_at") and String(z.call("direction_at", pl.global_position)) != "":
			return true
	return false


func _end_space_hold() -> void:
	_hold_space = false
	_send_key(KEY_SPACE, false)


## While Space is held for the bait cards: slide left / right = previous / next bait, slide down = put them away.
func _slide_bait(rel: Vector2) -> void:
	var open_zone: Node = null
	for z in get_tree().get_nodes_in_group("fishing_zone"):
		if z.has_method("bait_cards_open") and z.call("bait_cards_open"):
			open_zone = z
	if open_zone == null:
		_hold_slide = Vector2.ZERO
		return
	_hold_slide += rel
	while _hold_slide.x >= BAIT_SLIDE_STEP:
		_hold_slide.x -= BAIT_SLIDE_STEP
		_tap_key(KEY_RIGHT)
	while _hold_slide.x <= -BAIT_SLIDE_STEP:
		_hold_slide.x += BAIT_SLIDE_STEP
		_tap_key(KEY_LEFT)
	if _hold_slide.y >= BAIT_CANCEL_SLIDE:
		_hold_slide = Vector2.ZERO
		print("ISSUE #607 FIX ACTIVE: slid down - bait cards put away")
		_tap_key(KEY_ESCAPE)


func _tap_key(key: int) -> void:
	_send_key(key, true)
	_send_key(key, false)


## In a match, a second tap close to the first one quickly = that tap with Alt held (the viewers).
func _double_tap_alt(mb: InputEventMouseButton) -> void:
	if mb.device != InputEvent.DEVICE_ID_EMULATION:
		return   # a real mouse: Alt is the Alt key
	var now := Time.get_ticks_msec()
	var scene := get_tree().current_scene
	var in_match: bool = scene != null and scene.get("hand_drag") != null
	if in_match and now - _last_tap_ms <= int(DOUBLE_TAP_TIME * 1000.0) \
			and mb.position.distance_to(_last_tap_at) <= DOUBLE_TAP_MOVE:
		mb.alt_pressed = true
		_alt_release = true
		_last_tap_ms = -100000
		print("ISSUE #607 FIX ACTIVE: double tap -> Alt+click")
		return
	_last_tap_ms = now
	_last_tap_at = mb.position


## Two fingers spreading / closing = mouse wheel notches at their midpoint (map and camera zoom).
func _pinch() -> void:
	if _touch_pos.size() != 2:
		_pinch_last = -1.0
		return
	var pts: Array = _touch_pos.values()
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	var dist := a.distance_to(b)
	if dist < 1.0:
		return
	if _pinch_last < 0.0:
		_pinch_last = dist
		return
	var ratio := dist / _pinch_last
	if ratio >= PINCH_STEP or ratio <= 1.0 / PINCH_STEP:
		var btn := MOUSE_BUTTON_WHEEL_UP if ratio > 1.0 else MOUSE_BUTTON_WHEEL_DOWN
		_pinch_last = dist
		print("ISSUE #607 FIX ACTIVE: pinch -> ", "zoom in" if ratio > 1.0 else "zoom out")
		for down in [true, false]:
			var w := InputEventMouseButton.new()
			w.button_index = btn
			w.pressed = down
			w.position = (a + b) * 0.5
			w.global_position = w.position
			w.factor = 1.0
			Input.parse_input_event(w)


## The CROUCH toggle: bottom-left of the open map on a touch screen. On = Ctrl held.
func _sync_crouch_hud() -> void:
	var pl = MapManager.get("_player")
	var on_map: bool = pl != null and is_instance_valid(pl) and pl.is_inside_tree()
	var free: bool = on_map and pl.get("can_move") == true and not MapManager.overworld_paused
	if not on_map and _crouch_on:
		_set_crouch(false)   # left the map: let go of Ctrl
	var want: bool = UIKit.touch_ui() and (free or (on_map and _crouch_on))
	if not want and _crouch_btn == null:
		return
	if _crouch_btn == null:
		_hud = CanvasLayer.new()
		_hud.layer = 90
		add_child(_hud)
		_crouch_btn = Button.new()
		_crouch_btn.name = "TouchCrouch"
		_crouch_btn.focus_mode = Control.FOCUS_NONE
		_crouch_btn.custom_minimum_size = CROUCH_BTN_SIZE
		UIKit.style_button(_crouch_btn, "secondary")
		_crouch_btn.pressed.connect(func(): _set_crouch(not _crouch_on))
		_hud.add_child(_crouch_btn)
	_crouch_btn.visible = want
	var view: Vector2 = get_viewport().get_visible_rect().size
	_crouch_btn.size = CROUCH_BTN_SIZE
	_crouch_btn.position = Vector2(CROUCH_BTN_MARGIN, view.y - CROUCH_BTN_MARGIN - CROUCH_BTN_SIZE.y)
	_crouch_btn.text = "Stand up" if _crouch_on else "Crouch"


func _set_crouch(on: bool) -> void:
	if on == _crouch_on:
		return
	_crouch_on = on
	print("ISSUE #607 FIX ACTIVE: touch crouch ", "on" if on else "off")
	_send_key(KEY_CTRL, on)


func _send_secondary(tile: Control) -> void:
	await get_tree().process_frame
	if is_instance_valid(tile) and tile.is_visible_in_tree():
		UIKit.synth_click(tile, MOUSE_BUTTON_RIGHT)


func _send_back() -> void:
	await get_tree().process_frame
	_send_key(KEY_ESCAPE, true)
	_send_key(KEY_ESCAPE, false)

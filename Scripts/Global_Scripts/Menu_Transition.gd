class_name MenuTransition
extends CanvasLayer

# ============================================================
# MENU TRANSITION - the match zoom, for menus and shops
# ============================================================
# The first beat of MatchTransition (screenshot the overworld, zoom in on the
# player with a radial blur, soft blur and darkening, stripes fading in) without
# anything that follows it: no VS badge, no trainers. The menu or shop then
# appears OVER that picture, because every menu screen builds the very same
# backdrop behind itself (MenuBackdrop.add_field).
#
# A root-level overlay (layer 100, above every scene) so it survives a scene
# swap, and swallows all input while it is up.
#
#   zoom_in(player, open)       - Escape menu: zoom in, then `open` builds the menu
#                                 under the overlay and the overlay fades away, so
#                                 only the menu's own UI appears.
#   zoom_into_scene(player, p)  - shops: the same, but `p` is swapped in underneath.
#   zoom_out_overlay(close)     - Escape menu closing: the backdrop covers the menu,
#                                 `close` frees it, then the picture un-zooms back
#                                 into the (paused, unchanged) map.
#   return_to_scene(path)       - leaving a shop: the map reloads under the
#                                 screenshot, which cross-fades into the LIVE map
#                                 blurred the same way while both un-zoom together
#                                 (MatchTransition._run_return's shape).
#
# The way IN is one beat: the zoom, the stripes and the menu's own UI all fade in
# TOGETHER (2026-12-07, user: not zoom -> stripes -> items in sequence). The menu
# builds straight away and its own MenuBackdrop.add_field animates the ground
# while the whole screen fades up over the map (MenuBackdrop.intro_time).
#
# Timings are FIXED seconds - NOT tied to the Animation speed setting (user's call).
# Reduce motion makes every duration 0: the backdrop is still used, nothing moves.
# ============================================================

# -- TWEAKABLE (seconds, fixed - the Animation speed setting does not touch them) -
## Map -> zoomed, blurred backdrop, with the stripes and the menu fading in alongside.
## 2026-12-07: 0.35 -> 0.175 (unnoticeable) -> 0.25, about half the old exit (~0.52 total).
const ZOOM_IN     : float = 0.25
const EXIT_COVER  : float = 0.06    # the menu's UI vanishing as the backdrop covers it
const EXIT_UNZOOM : float = 0.2    # backdrop un-zooming / clearing back into the map
const EXIT_COLOUR : float = 0.2    # shop exit: screenshot -> live map cross-fade (parallel with the un-zoom)

static var _current: MenuTransition = null

var _stage: Control = null
var _bg: ColorRect = null
var _stripes: ColorRect = null


static func is_active() -> bool:
	return _current != null and is_instance_valid(_current)


static func _make() -> MenuTransition:
	var t := MenuTransition.new()
	t.layer = 100
	(Engine.get_main_loop() as SceneTree).root.add_child(t)
	_current = t
	return t


## Escape menu in. `open` builds the menu (it must not await).
static func zoom_in(player: Node, open: Callable) -> void:
	var t := _make()
	await t._run_in(player, open, "")


## Shop in: `path` is swapped in under the finished backdrop.
static func zoom_into_scene(player: Node, path: String) -> void:
	var t := _make()
	await t._run_in(player, Callable(), path)


## Escape menu out. `close` frees the menu (it must not await).
static func zoom_out_overlay(close: Callable) -> void:
	if not MenuBackdrop.has():
		close.call()
		return
	var t := _make()
	await t._run_out(close)


## Shop out, back to the map at `path`.
static func return_to_scene(path: String) -> void:
	if not MenuBackdrop.has():
		SceneCache.change_scene(path)
		return
	var t := _make()
	await t._run_return(path)


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		return
	get_viewport().set_input_as_handled()


func _t(base: float) -> float:
	return 0.0 if GameState.is_motion_reduced() else base


# ============================================================
# STAGE
# ============================================================

func _build_stage(progress: float) -> void:
	_stage = Control.new()
	_stage.name = "menu_transition_stage"
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_stage)
	_bg = MenuBackdrop.make_rect(progress)
	_stage.add_child(_bg)
	_stripes = UIKit.add_field(_stage)
	MatchBackdrop.make_stripes_only(_stripes)
	_stage.move_child(_bg, 0)
	_bg.z_index = _stripes.z_index


## Swaps the current scene for `path` and waits for it to lay itself out.
func _swap_scene(path: String) -> void:
	var tree := get_tree()
	var old: Node = tree.current_scene
	SceneCache.change_scene(path)
	while tree.current_scene == null or tree.current_scene == old:
		await tree.process_frame
	# _input runs last-child-first: stay ahead of the new scene.
	get_parent().move_child(self, -1)
	await tree.process_frame
	await tree.process_frame


func _fade_and_free(node: CanvasItem, secs: float) -> void:
	if secs > 0.0:
		var tw := create_tween()
		tw.tween_property(node, "modulate:a", 0.0, secs)
		await tw.finished
	queue_free()


# ============================================================
# RUNS
# ============================================================

func _run_in(player: Node, open: Callable, path: String) -> void:
	# The frame as it is now (the message box is already hidden by the caller).
	await RenderingServer.frame_post_draw
	var vp: Viewport = get_tree().root
	var focus_px: Vector2 = vp.get_visible_rect().size * 0.5
	if player != null and is_instance_valid(player) and player is CanvasItem:
		focus_px = (player as CanvasItem).get_global_transform_with_canvas().origin
	MenuBackdrop.capture(vp, focus_px)

	var zoom: float = _t(ZOOM_IN)
	if MenuBackdrop.has():
		# Picked up by the menu's own MenuBackdrop.add_field: its ground starts as the map
		# exactly and zooms in while the WHOLE screen (ground, stripes, UI) fades up at once.
		MenuBackdrop.intro_time = zoom

	if path != "":
		# A shop replaces the map, so the screenshot (un-zoomed = the map as it was) is
		# held BEHIND everything while the new scene fades up over it.
		layer = -100
		if MenuBackdrop.has():
			_build_stage(0.0)
			_stripes.visible = false
		await _swap_scene(path)
	else:
		if open.is_valid():
			open.call()
		await get_tree().process_frame
	MenuBackdrop.intro_time = -1.0   # never consumed (a screen without the field): drop it
	if zoom > 0.0:
		await get_tree().create_timer(zoom).timeout
	queue_free()


func _run_out(close: Callable) -> void:
	_build_stage(1.0)
	var cover: float = _t(EXIT_COVER)
	if cover > 0.0:
		_stage.modulate.a = 0.0
		var ct := create_tween()
		ct.tween_property(_stage, "modulate:a", 1.0, cover)
		await ct.finished
	if close.is_valid():
		close.call()
	await get_tree().process_frame
	# The map underneath is paused, so the screenshot at progress 0 IS the screen.
	var unzoom: float = _t(EXIT_UNZOOM)
	if unzoom > 0.0:
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(_bg.material, "shader_parameter/progress", 0.0, unzoom)
		tw.tween_property(_stripes, "modulate:a", 0.0, unzoom)
		await tw.finished
	MenuBackdrop.clear()
	queue_free()


func _run_return(path: String) -> void:
	var focus: Vector2 = MenuBackdrop.focus
	# Live map (under, hidden until it exists) + the screenshot and stripes (over).
	_stage = Control.new()
	_stage.name = "menu_transition_stage"
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_stage)
	var live: ColorRect = MatchBackdrop.make_live_rect(1.0, focus)
	live.visible = false
	_stage.add_child(live)
	var cover_root := Control.new()
	cover_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(cover_root)
	_bg = MenuBackdrop.make_rect(1.0)
	cover_root.add_child(_bg)
	_stripes = UIKit.add_field(cover_root)
	MatchBackdrop.make_stripes_only(_stripes)
	cover_root.move_child(_bg, 0)
	_bg.z_index = _stripes.z_index

	# 1. Cover the shop fast.
	var cover: float = _t(EXIT_COVER)
	if cover > 0.0:
		_stage.modulate.a = 0.0
		var ct := create_tween()
		ct.tween_property(_stage, "modulate:a", 1.0, cover)
		await ct.finished

	# 2. The map loads underneath (MapManager.initialise clears MenuBackdrop;
	#    the rects here keep their own texture).
	await _swap_scene(path)

	# 3. The live map, blurred the same way, appears under the screenshot; the
	#    cross-fade and the un-zoom run TOGETHER (never chain them).
	live.visible = true
	var colour: float = _t(EXIT_COLOUR)
	var unzoom: float = _t(EXIT_UNZOOM)
	if colour > 0.0 or unzoom > 0.0:
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(cover_root, "modulate:a", 0.0, maxf(colour, 0.01))
		tw.tween_property(live.material, "shader_parameter/progress", 0.0, maxf(unzoom, 0.01))
		await tw.finished
	MenuBackdrop.clear()
	queue_free()

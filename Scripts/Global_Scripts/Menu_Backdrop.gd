class_name MenuBackdrop
extends RefCounted

# ============================================================
# MENU BACKDROP - the blurred overworld behind every menu and shop
# ============================================================
# The menu twin of MatchBackdrop. When the Escape menu or a shop is opened from
# the map, MenuTransition takes ONE screenshot of the overworld (capture()) and
# zooms it in, blurred and darkened, exactly like the start of a match. Every
# menu screen from then until the player is back on the map builds the same
# picture behind its UI with add_field(), so moving between the main menu, its
# sub-menus and a shop's screens never changes the background.
#
# It keeps its OWN screenshot rather than writing MatchBackdrop.source: the way
# out of a match cross-fades from the match's screenshot, and a menu opened in
# between must never replace it.
#
# With nothing captured (the title screen, first boot, the autotester, Options
# opened from a match) add_field() is the theme's normal field.
# Cleared when a map loads (MapManager.initialise) and when the Escape menu closes.
# ============================================================

## Set by MenuTransition just before a menu is built: the next add_field() starts its
## ground un-zoomed (= the map) and zooms it in over this many seconds while the whole
## screen fades up - zoom, stripes and UI together. -1 = no intro (already open).
static var intro_time: float = -1.0

## The frozen overworld frame, with mipmaps (the soft blur reads them).
static var source: Texture2D = null
## Where the player stood on that frame, in UV (0..1) - the zoom heads here.
static var focus: Vector2 = Vector2(0.5, 0.5)


static func has() -> bool:
	return source != null


static func clear() -> void:
	source = null
	focus = Vector2(0.5, 0.5)


## Reads the CURRENT frame of `viewport` back from the GPU. Await
## RenderingServer.frame_post_draw first so the frame is complete.
static func capture(viewport: Viewport, focus_px: Vector2) -> void:
	var img: Image = viewport.get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.generate_mipmaps()
	source = ImageTexture.create_from_image(img)
	var vis: Vector2 = viewport.get_visible_rect().size
	if vis.x > 0.0 and vis.y > 0.0:
		focus = Vector2(clampf(focus_px.x / vis.x, 0.0, 1.0), clampf(focus_px.y / vis.y, 0.0, 1.0))
	else:
		focus = Vector2(0.5, 0.5)


## The screenshot through the match zoom blur at `progress` (0 = the map as it
## was, 1 = the finished backdrop).
static func make_rect(progress: float = 1.0) -> ColorRect:
	var rect := MatchBackdrop.make_rect(progress, source, focus)
	rect.name = "menu_backdrop"
	return rect


## The menu stand-in for UIKit.add_field(): the blurred map at the very back,
## the theme's stripes over it. Returns the stripes rect (the node add_field
## would have returned). Falls back to the plain field with no screenshot.
static func add_field(parent: Control) -> ColorRect:
	var stripes: ColorRect = UIKit.add_field(parent)
	if not has():
		return stripes
	MatchBackdrop.make_stripes_only(stripes)
	var bd := make_rect(1.0)
	bd.z_index = stripes.z_index
	parent.add_child(bd)
	parent.move_child(bd, 0)   # behind the stripes (same z_index, so order decides)
	if intro_time >= 0.0:
		var secs: float = intro_time
		intro_time = -1.0
		if secs > 0.0:
			# Under the screen is the map (Escape menu) or the same screenshot un-zoomed
			# (a shop), so a transparent screen with its ground at progress 0 looks
			# exactly like the map: everything fades up and zooms in one beat.
			bd.material.set_shader_parameter("progress", 0.0)
			parent.modulate.a = 0.0
			var tw := (Engine.get_main_loop() as SceneTree).create_tween().bind_node(parent)
			tw.set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(bd.material, "shader_parameter/progress", 1.0, secs)
			tw.tween_property(parent, "modulate:a", 1.0, secs)
	return stripes

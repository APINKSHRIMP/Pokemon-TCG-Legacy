class_name UIKit
extends RefCounted

# ============================================================
# UIKit — the reusable UI components, skinned from UITheme
# ============================================================
# Static helpers on a RefCounted, the same shape as ShopChrome, which this sits
# alongside. Every screen is assembled from these; none of them should be
# hand-rolled a second time in a screen script.
#
#   Chrome      add_field() · add_header() · add_footer()
#   Content     make_panel() · make_chip() · make_slot() · make_meter()
#               make_damage_counters()
#   Feedback    add_selection_ring() · pulse()
#   Text        style_label() · set_label() · style_button()
#
# ── THE THREE THINGS CARRYING THE THEME ──────────────────────
# The gradient bars, the darkened field, and the chevrons scrolling across both
# in opposite directions. add_field() and add_header()/add_footer() are what
# put those on a screen; a screen that skips them will not look like the rest
# of the game however well it uses the rest of this file.
#
# ── REDUCED MOTION ───────────────────────────────────────────
# Every animated component asks UITheme.motion_reduced() at build time and
# re-checks it when the theme changes. Motion stops; nothing disappears. A
# frozen chevron field still reads as the design, an absent one does not.
# ============================================================

const SHADER_CHROME := "res://Scripts/Shaders/UI_Chrome_Bar.gdshader"
const SHADER_FIELD  := "res://Scripts/Shaders/UI_Field.gdshader"
const SHADER_RING   := "res://Scripts/Shaders/UI_Selection_Ring.gdshader"
const SHADER_SLOT   := "res://Scripts/Shaders/UI_Slot.gdshader"

# The DESIGN screen: the smallest canvas the game ever gets. Every absolute
# number in this file is a pixel in this space.
#
# ── THE CANVAS IS NOT ALWAYS 1920x1080 ───────────────────────
# project.godot stretches with aspect "expand": the canvas keeps 1920x1080 as a
# MINIMUM and grows to the screen's shape - 1920x1200 on 16:10, 2560x1080 on a
# 21:9 ultrawide, 3840x1080 on 32:9. Nothing is ever squeezed, only given more
# room. Anything placed at an absolute position must read screen_size() and pin
# itself to an edge or the centre; SCREEN_W / SCREEN_H are only for "how big is
# the design" questions (a minimum, a ratio), never for "where is the right edge".
const SCREEN_W := 1920.0
const SCREEN_H := 1080.0


## The live canvas size, in the same units as every position in the game.
## Never smaller than SCREEN_W x SCREEN_H.
static func screen_size() -> Vector2:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return Vector2(SCREEN_W, SCREEN_H)
	return tree.root.get_visible_rect().size


static func screen_w() -> float:
	return screen_size().x


static func screen_h() -> float:
	return screen_size().y


## How much bigger than the design screen the canvas is (both >= 0).
static func screen_extra() -> Vector2:
	return screen_size() - Vector2(SCREEN_W, SCREEN_H)


## The live content band between the header and the slim footer (CONTENT_TOP /
## CONTENT_BOTTOM / CONTENT_H are its 1920x1080 values).
static func content_bottom() -> float:
	return screen_h() - (SCREEN_H - CONTENT_BOTTOM)


static func content_h() -> float:
	return content_bottom() - CONTENT_TOP


## How much each extra screen-fraction grows a menu's main items (cards, coins,
## sleeves, costumes). TWEAKABLE: 0.2 = a 32:9 screen (twice as wide) shows items
## 20% bigger, 24:9 10% bigger, 4:3 (a third taller) ~7% bigger.
const ITEM_GROWTH := 0.2


## The size multiplier for a menu's main items on the live canvas. Never below 1:
## the canvas is never smaller than the design, so items never shrink. A grid takes
## its cell size from this and then fits as many rows / columns as the space holds
## (see fit_grid()).
static func item_scale() -> float:
	var e := screen_extra()
	return 1.0 + ITEM_GROWTH * (e.x / SCREEN_W + e.y / SCREEN_H)


## Lays out a grid of identical cells inside `area` (width, height). `cell` is the
## design (1920x1080) cell size, `gap` the design gap; both grow by item_scale().
## Returns {columns, rows, cell, gap}: as many columns/rows as fit, with the leftover
## width shared out into the gaps so the row spans the area instead of leaving a
## margin. `min_cols` keeps a design's column count as a floor.
static func fit_grid(area: Vector2, cell: Vector2, gap: Vector2, min_cols: int = 1) -> Dictionary:
	var s := item_scale()
	var c := cell * s
	var g := gap * s
	var cols := maxi(min_cols, int(floor((area.x + g.x) / maxf(c.x + g.x, 1.0))))
	var rows := maxi(1, int(floor((area.y + g.y) / maxf(c.y + g.y, 1.0))))
	# Spread what is left over into the column gaps, so the grid fills its width.
	if cols > 1:
		var used := c.x * cols + g.x * (cols - 1)
		g.x += maxf(0.0, area.x - used) / float(cols - 1)
	return {"columns": cols, "rows": rows, "cell": c, "gap": g}


## Nodes placed at an absolute position that must stay pinned to an edge when the
## window is RESIZED after they were built. `follow` is how much of the change in
## extra width / height the node moves by: (1, 0) = stays on the right edge,
## (1, 1) = bottom-right corner, (0.5, 0) = stays centred horizontally.
## A screen that lays itself out from screen_size() when it is built only needs
## this for live resizes - the first placement is already right.
static var _followers: Array = []
static var _follow_hooked := false

static func follow_screen(node: Control, follow: Vector2) -> void:
	node.set_meta("_follow", follow)
	node.set_meta("_follow_extra", screen_extra())
	_followers.append(node)
	if not _follow_hooked:
		_follow_hooked = true
		var tree := Engine.get_main_loop() as SceneTree
		if tree != null and tree.root != null:
			tree.root.size_changed.connect(_move_followers)


static func _move_followers() -> void:
	var extra := screen_extra()
	var alive: Array = []
	for n in _followers:
		if n == null or not is_instance_valid(n) or not (n as Node).is_inside_tree():
			continue
		var c := n as Control
		var before: Vector2 = c.get_meta("_follow_extra", extra)
		var f: Vector2 = c.get_meta("_follow", Vector2.ZERO)
		c.position += (extra - before) * f
		c.set_meta("_follow_extra", extra)
		alive.append(c)
	_followers = alive


## Calls `method` whenever the canvas changes size (window resized, display mode
## changed in Options). Bound to a method of a node, so it disconnects itself
## when that node is freed.
static func on_screen_resized(method: Callable) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	if not tree.root.size_changed.is_connected(method):
		tree.root.size_changed.connect(method)

# z bands. Chrome sits above content but below the selection ring, which must
# be visible over a card that overlaps its neighbour, and below anything modal.
const Z_FIELD  := -100
const Z_CHROME := 200
const Z_RING   := 60

# Minimum width of a footer action button, so Cancel and Save match. TWEAKABLE.
const FOOTER_BTN_W := 230.0
# Gap between the footer's action buttons.
const FOOTER_BTN_GAP := 20

# Shop-item drop shadow. TWEAKABLE — the illusion is that every item is a
# physical thing floating just above the screen, so keep the growth small and the
# alpha well under half or it reads as a second, dirtier copy of the item.
#
# ISSUE #198: EVERY NUMBER HERE IS A FRACTION OF THE ITEM, NOT A PIXEL COUNT.
# The first version dropped every shadow by a flat (11, 14) px. That is a couple
# of percent on a 430px booster pack — which is why the pack shop was the one
# screen that looked right — and better than a tenth of a 100px coin or a 90px
# sleeve, where it read as a second object lying beside the first. Anchor
# fractions also mean the shadow never has to know the item's size, which is not
# settled on the frame a container child is added.
#
# ISSUE #198 (retest 2): SAME SIZE as the item, offset RIGHT and DOWN. The
# same-size half stands - a shadow bigger than its caster reads as a second copy
# peeking out on every side at once, where an identically sized one displaced
# further reads as one object lifted off the page. Only the direction changed
# back: the light is above and to the left, so the shadow falls right and down.
const SHADOW_GROW  := 0.0                     # same size as the item
# ISSUE #198 (retest 4): ONE NUMBER, AND THE SAME NUMBER OF PIXELS IN BOTH
# DIRECTIONS. The light is above and to the left, so the shadow falls right and
# down, and it has to be EQUALLY visible right and down or it stops reading as a
# lift off the page.
#
# The old pair (0.030 right, 0.042 down) could not do that, because an anchor
# fraction is a fraction of that AXIS: on a square coin 3% and 4.2% are near
# enough the same few pixels — which is why the coins always looked right — but
# on a 300x430 pack they are 9px right against 18px down. Retest 3's
# SHADOW_DROP_TALL then pushed the x further out and made y NEGATIVE, which is
# the shadow the user saw poking out of the TOP of the pack. Both are gone.
#
# SHADOW_DROP is now a single fraction of the item's WIDTH, and the vertical
# anchor is scaled by the item's aspect at build time so it comes out as the same
# pixel count. See add_drop_shadow.
const SHADOW_DROP  := 0.032
const SHADOW_ALPHA := 0.38

# The content band left between the two 92px bars on a standard screen. Every
# converted screen lays its grid out inside this rather than re-deriving it.
const CONTENT_TOP    := 92.0
const CONTENT_BOTTOM := 988.0
const CONTENT_H      := CONTENT_BOTTOM - CONTENT_TOP


# ============================================================
# ShaderRect — a ColorRect that keeps its shader honest
# ============================================================
# The chrome and field shaders measure in real pixels so a 92px header and a
# 162px footer show the same stripe width. That only works if `rect_size` on
# the material tracks the node's actual size, which nothing does for free.
#
# It also owns the reduced-motion switch: `base_speed` is the authored scroll
# rate and `scroll_speed` on the material is either that or zero. Keeping the
# authored value here means turning motion back on does not need to know what
# the speed was.
class ShaderRect extends ColorRect:
	var base_speed: float = 0.0
	# False for the shapes that merely borrow this class for its rect_size
	# syncing — a slot outline has no scroll_speed uniform and nothing to stop.
	var tracks_motion: bool = true

	# ── HOW A SHADER RECT RECOLOURS ──────────────────────────
	# `painter` is the function that pushes this rect's colour uniforms onto its
	# material. It is stored rather than run once so a theme change can simply
	# run it again — the alternative was every screen rebuilding its chrome, and
	# the map sits behind the Options overlay without ever being rebuilt.
	#
	# Whoever builds the rect sets this. A rect with no painter still tracks its
	# size and motion; it just will not recolour.
	var painter: Callable = Callable()

	func _ready() -> void:
		resized.connect(_sync_size)
		_sync_size()
		refresh_motion()
		var ui := get_node_or_null("/root/UITheme")
		if ui != null and not ui.theme_changed.is_connected(_on_theme_changed):
			ui.theme_changed.connect(_on_theme_changed)

	func _sync_size() -> void:
		if material is ShaderMaterial:
			(material as ShaderMaterial).set_shader_parameter("rect_size", size)

	# Both halves of a theme change: the palette AND the reduce-motion state. The
	# signal carries both because Options emits it for a motion change too.
	func _on_theme_changed() -> void:
		refresh_colours()
		refresh_motion()

	func refresh_colours() -> void:
		if painter.is_valid() and material is ShaderMaterial:
			painter.call(material as ShaderMaterial)

	func refresh_motion() -> void:
		if not tracks_motion or not (material is ShaderMaterial):
			return
		# 2026-12-06: through the SceneTree root, not get_node - a backdrop built before it is added to the tree
		# (Card_Detail_Panel._init -> Match_Backdrop.add_field) raised "absolute paths from outside the active scene tree".
		var ui := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("UITheme")
		var stopped: bool = ui != null and ui.motion_reduced()
		(material as ShaderMaterial).set_shader_parameter(
			"scroll_speed", 0.0 if stopped else base_speed)


# ============================================================
# ChromeBar — a header or footer with three layout slots
# ============================================================
# `left`, `centre` and `right` are Controls the caller fills. The title stays
# optically centred whatever goes in the side slots, because left and right are
# equal-stretch expanders and the centre shrinks to its content — a plain
# "centre the label in the bar" would drift the moment one side got a button.
class ChromeBar extends ShaderRect:
	var left: Control
	var centre: Control
	var right: Control

	func _ready() -> void:
		super()
		_refresh_bar_paint()

	func _on_theme_changed() -> void:
		super()
		_refresh_bar_paint()

	# ── WHY THIS IS self_modulate AND NOT visible ────────────
	# The bar's title, chips and buttons are CHILDREN of this node. `visible =
	# false` would take them down with it, and `modulate` propagates to children
	# too — either one would empty the bar instead of un-painting it.
	#
	# `self_modulate` affects only the node's OWN drawing. The gradient and its
	# light bands disappear; every child keeps drawing in exactly the same place,
	# at the same size, in the same colour. The bar also keeps its height, so no
	# content anywhere on the screen moves. That is the whole of the feature: the
	# contents appear to float over the field.
	#
	# Do not "improve" this by hiding the node, collapsing the container,
	# reparenting the title into the field, or restyling anything for the
	# no-banner case. Hiding the paint is all it does.
	func _refresh_bar_paint() -> void:
		var ui := get_node_or_null("/root/UITheme")
		var hidden: bool = ui != null and ui.bars_hidden()
		self_modulate.a = 0.0 if hidden else 1.0


# ─── Chrome ──────────────────────────────────────────────────────────────────

## Pushes the field's colours onto a material. Kept apart from add_field() so a
## theme change can re-run it on a field that is already on screen — see
## ShaderRect.painter.
##
## The band GEOMETRY is pushed here too, even though no theme changes it. It
## costs nothing and it means one function is the whole answer to "what does the
## field shader need", rather than the colours living here and the geometry
## living at the call site where a later edit would miss it.
## ISSUE #601 TWEAKABLE: multiplier on the field rings' alpha (1.0 = the theme's own; 0.75 = 25% fainter).
## 2026-12-09 (user): 25% more transparent (0.75 -> 0.5625), then halved again to 0.3.
const FIELD_RING_ALPHA_MULT := 0.3
static var _issue601_logged := false

static func paint_field(mat: ShaderMaterial) -> void:
	var ui := _ui()
	mat.set_shader_parameter("base_color", ui.col("field"))
	mat.set_shader_parameter("wash_left", ui.col("field_glow_left"))
	mat.set_shader_parameter("wash_right", ui.col("field_glow_right"))
	mat.set_shader_parameter("tint_top", ui.col("field_glow_top"))
	mat.set_shader_parameter("tint_bottom", ui.col("field_glow_bottom"))
	# ISSUE #601 (user): the field's spinning rings ~25% less visible everywhere (menus, shops, the match backdrop).
	var ring_col: Color = ui.col("field_texture")
	ring_col.a *= FIELD_RING_ALPHA_MULT
	if not _issue601_logged:
		_issue601_logged = true
		print("ISSUE #601 FIX ACTIVE: field rings at ", FIELD_RING_ALPHA_MULT, "x alpha")
	mat.set_shader_parameter("stripe_color", ring_col)
	mat.set_shader_parameter("ring_cell", ui.RING_FIELD_CELL)
	mat.set_shader_parameter("ring_diameter", ui.RING_FIELD_DIAMETER)
	mat.set_shader_parameter("ring_spin_period", ui.RING_SPIN_PERIOD)


## The chrome bar equivalent of paint_field().
##
## `line_at_bottom` is not a theme value — it says which edge of THIS bar faces
## the content, so the header rules along its bottom and the footer along its top.
static func paint_bar(mat: ShaderMaterial, line_at_bottom: bool = true) -> void:
	var ui := _ui()
	# The BAR's own stops, not chrome_grad — some looks keep a near-flat bar
	# while their splash and selection use the bold gradient. See BAR_STOPS.
	var stops: Array = ui.bar_stops(ui.current)
	mat.set_shader_parameter("grad_a", stops[0])
	mat.set_shader_parameter("grad_b", stops[1])
	mat.set_shader_parameter("grad_c", stops[2])
	mat.set_shader_parameter("stripe_color", ui.col("chrome_pattern"))
	mat.set_shader_parameter("ring_cell", ui.RING_BAR_CELL)
	mat.set_shader_parameter("ring_diameter", ui.RING_BAR_DIAMETER)
	mat.set_shader_parameter("ring_spin_period", ui.RING_SPIN_PERIOD)
	mat.set_shader_parameter("line_color", ui.col("chrome_line"))
	mat.set_shader_parameter("line_px", ui.CHROME_LINE_PX)
	mat.set_shader_parameter("line_at_bottom", line_at_bottom)


## The dark ground a screen sits on. Add it FIRST — it anchors to the full rect
## and sits at Z_FIELD, so anything added afterwards draws over it.
static func add_field(parent: Control) -> ShaderRect:
	var rect := ShaderRect.new()
	rect.name = "ui_field"
	rect.color = Color.WHITE          # the shader replaces this entirely
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = Z_FIELD

	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_FIELD)
	var ui := _ui()
	rect.painter = paint_field
	rect.material = mat
	paint_field(mat)

	# Negative: the field scrolls LEFT while the bars scroll RIGHT. The
	# counter-motion is the point — it is what stops a static board feeling dead.
	rect.base_speed = -ui.PATTERN_FIELD_SPEED

	parent.add_child(rect)
	parent.move_child(rect, 0)
	return rect


## The top bar. `tall` gives the 140px variant, which exists only for screens
## needing a title AND a subtitle — the target-selection screens.
static func add_header(parent: Control, tall: bool = false) -> ChromeBar:
	var h: float = _ui().m("header_tall_h" if tall else "header_h")
	return _add_bar(parent, h, true)


## The bottom bar. `match_bar` gives the 162px variant, which is for the match
## board and NOTHING else — it exists to hold the hand. Every other screen takes
## the 92px slim footer, which is worth about two extra rows of content.
static func add_footer(parent: Control, match_bar: bool = false) -> ChromeBar:
	var h: float = _ui().m("footer_match_h" if match_bar else "footer_slim_h")
	return _add_bar(parent, h, false)


static func _add_bar(parent: Control, bar_h: float, at_top: bool) -> ChromeBar:
	var ui := _ui()

	var bar := ChromeBar.new()
	bar.name = "ui_header" if at_top else "ui_footer"
	bar.color = Color.WHITE
	bar.z_index = Z_CHROME
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE if at_top else Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 0.0
	bar.offset_right = 0.0
	if at_top:
		bar.offset_top = 0.0
		bar.offset_bottom = bar_h
	else:
		bar.offset_top = -bar_h
		bar.offset_bottom = 0.0

	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_CHROME)
	# The keyline goes on whichever edge faces the content, so the painter has to
	# remember which bar this is.
	bar.painter = func(m: ShaderMaterial) -> void: paint_bar(m, at_top)
	bar.material = mat
	paint_bar(mat, at_top)
	bar.base_speed = ui.PATTERN_BAR_SPEED   # positive: RIGHT

	# Three columns: left (1fr) | centre (auto) | right (1fr).
	#
	# The row is inset from both screen edges rather than padded per slot: an
	# HBoxContainer has no margin constants (margin_* belongs to MarginContainer),
	# so a per-slot override is silently ignored and the first chip ends up flush
	# against x = 0.
	var pad: float = ui.m("field_pad_h")
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = pad
	row.offset_right = -pad
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)

	bar.left = _bar_slot(row, HORIZONTAL_ALIGNMENT_LEFT)
	bar.centre = _bar_slot(row, HORIZONTAL_ALIGNMENT_CENTER)
	bar.right = _bar_slot(row, HORIZONTAL_ALIGNMENT_RIGHT)
	if not at_top:
		bar.centre.add_theme_constant_override("separation", FOOTER_BTN_GAP)

	parent.add_child(bar)
	return bar


## One of the header's three slots. An HBoxContainer so a slot can hold several
## things (a name field AND a count chip) without the caller building a box.
static func _bar_slot(row: HBoxContainer, align: int) -> HBoxContainer:
	var slot := HBoxContainer.new()
	# The two side slots expand equally and the centre takes only its content,
	# which is what keeps a title optically centred however lopsided the sides
	# are. Making all three expand would centre the title in the LEFTOVER space
	# instead, and it would drift the moment one side gained a button.
	slot.size_flags_horizontal = (Control.SIZE_SHRINK_CENTER
		if align == HORIZONTAL_ALIGNMENT_CENTER else Control.SIZE_EXPAND_FILL)
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.alignment = (BoxContainer.ALIGNMENT_BEGIN if align == HORIZONTAL_ALIGNMENT_LEFT
		else (BoxContainer.ALIGNMENT_END if align == HORIZONTAL_ALIGNMENT_RIGHT
		else BoxContainer.ALIGNMENT_CENTER))
	slot.add_theme_constant_override("separation", 12)
	# ISSUE #271: IGNORE, NOT PASS. A slot paints nothing, so it must never be
	# pickable — and PASS is pickable. Godot's picker returns the topmost control
	# whose filter is STOP *or PASS*, and PASS then forwards the event up the
	# PARENT chain; it never re-tries the siblings drawn behind it. The two side
	# slots are SIZE_EXPAND_FILL, so on the 162px match footer they span nearly the
	# full width at the height of whatever button they hold — straight across the
	# middle of the player's hand, which is exactly the band the user could not
	# click ("the same space the secondary button takes up").
	#
	# Children are unaffected: the picker recurses into a control's children before
	# considering the control itself, so the buttons and labels inside a slot are
	# still picked normally. Same rule as the retired footer containers in #246.
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(slot)
	return slot


## Swaps a legacy screen's chrome for the new one, in place.
##
## Every pre-overhaul menu is built the same way: a `BACKGROUND` Control holding
## a scrolling texture plus top and bottom border PNGs, a centred title Label,
## and its action buttons floating below the bottom border. This frees that
## BACKGROUND wholesale and lays in the field and the two bars, then hands the
## bars back so the caller can move its own controls into them.
##
## The old borders ate down to y=108 at the top and started again at y=977; the
## new bars are 92 each, so a converted screen gains ~27px of content height and
## a clean 92..988 band to lay out in — see CONTENT_TOP / CONTENT_BOTTOM.
##
## Returns { "header": ChromeBar, "footer": ChromeBar }.
static func convert_legacy_screen(root: Control, title: String) -> Dictionary:
	# THE ROOT IS USUALLY 40x40. Every legacy menu scene was authored with a
	# default-sized root Control and children pinned at absolute 1920x1080
	# offsets — which drew correctly only because a Control does not clip its
	# children. The new chrome is ANCHORED, so it would size itself to that 40x40
	# stub and put the footer at y = -52. Nothing else depends on the root's rect,
	# and the children keep their offsets from an unchanged top-left corner, so
	# widening it to the full screen is safe and fixes every converted screen.
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 0.0
	root.offset_top = 0.0
	root.offset_right = 0.0
	root.offset_bottom = 0.0

	# The screen root carries ui_base, so every Label, LineEdit and Button below it
	# picks up the new face without a per-node override. Anything that still
	# assigns its own Theme in the scene keeps winning, which is what the button
	# variants rely on.
	root.theme = base_theme()

	var old_bg := root.get_node_or_null("BACKGROUND")
	if old_bg != null:
		# free(), not queue_free(): the new field is added on this same frame and
		# deferred deletion would leave the old scrolling border drawing over it
		# until idle.
		root.remove_child(old_bg)
		old_bg.free()

	MenuBackdrop.add_field(root)   # the blurred overworld when opened from the map, else the plain field
	var header := add_header(root)
	var footer := add_footer(root)

	if title != "":
		var label := Label.new()
		set_label(label, "title", title, "chrome_fg")
		header.centre.add_child(label)

	return { "header": header, "footer": footer }


## Moves an existing Label into a chrome bar slot, restyled to a type role.
##
## For the screens whose title is set at runtime — a cosmetic shop names its
## seller, the pack shop names the set — where rebuilding the Label would mean
## finding and re-pointing every `header_label.text = ...` in the script.
static func adopt_label(label: Label, slot: Control, role: String = "title",
		colour_key: String = "chrome_fg") -> void:
	if label.get_parent() != null:
		label.get_parent().remove_child(label)
	label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	label.offset_left = 0.0
	label.offset_top = 0.0
	label.offset_right = 0.0
	label.offset_bottom = 0.0
	label.custom_minimum_size = Vector2.ZERO
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Drop any Theme the legacy scene assigned, so the label falls through to the
	# screen root's ui_base rather than to a Kenney variant.
	label.theme = null
	style_label(label, role, colour_key)
	slot.add_child(label)


## Moves an existing Button into a chrome bar slot, restyled. Legacy screens
## already own their Save/Cancel buttons with their signals wired, so they are
## reparented rather than rebuilt — rebuilding would mean re-connecting every
## handler and losing whatever enabled/disabled state the screen had set.
static func adopt_button(button: Button, slot: Control, variant: String,
		footer_width: bool = true) -> void:
	if button.get_parent() != null:
		button.get_parent().remove_child(button)
	# A legacy button carries absolute offsets AND a custom_minimum_size from its
	# old position; inside a container both fight the layout. custom_minimum_size
	# is the one that bites — a stepper arrow authored 90px tall stayed 90px tall
	# and filled the whole header bar. Cleared here; callers that want a specific
	# width set it after.
	button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	button.offset_left = 0.0
	button.offset_top = 0.0
	button.offset_right = 0.0
	button.offset_bottom = 0.0
	button.custom_minimum_size = Vector2.ZERO
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	style_button(button, on_chrome(variant))
	if footer_width:
		button.custom_minimum_size.x = FOOTER_BTN_W
	slot.add_child(button)


# ─── Content components ──────────────────────────────────────────────────────

## 2026-12-09 (user): THE GLASS LOOK IS GONE. Every surface that used to be a
## translucent white panel with a hairline is now a SOLID TILE (SolidTileStyle):
## opaque, the field lightened 10%, 12px radius, a 5px darker bottom edge like the
## buttons and a 1px lighter top lip - the Legacy UI Lab mockup's "Solid tile".
const TILE_LIGHTEN := 0.10
const TILE_RADIUS  := 12.0

## The tile colour for the current theme: color-mix(field, white 10%).
static func tile_fill() -> Color:
	var f: Color = _ui().col("field")
	return Color(f.r + (1.0 - f.r) * TILE_LIGHTEN, f.g + (1.0 - f.g) * TILE_LIGHTEN,
		f.b + (1.0 - f.b) * TILE_LIGHTEN, 1.0)


## A solid-tile StyleBox. `margin` is the content inset on all four sides; the
## default 1 matches the old 1px-bordered glass panel so no layout moves.
static func make_tile_style(margin: float = 1.0, radius: float = TILE_RADIUS) -> StyleBox:
	var sb := SolidTileStyle.new()
	sb.fill = tile_fill()
	sb.radius = radius
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	return sb


## The standard surface. Everything that groups content sits on one of these.
static func make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_tile_style())
	return p


## An OPAQUE panel, for modal dialogs — load deck, rename, the empty-deck confirm.
##
## make_panel() is a translucent surface for grouping content ON a screen, and it
## is the wrong thing for a dialog: at 6.5% white over a dimmed board the whole
## popup reads as a ghost and the screen behind it competes with the text. A
## dialog needs to sit ON TOP of the world, so this one is solid, with a thicker
## border and a bigger radius.
static func make_modal_panel() -> PanelContainer:
	var ui := _ui()
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	# Opaque, and a touch lighter than the field so it lifts off a dimmed screen.
	sb.bg_color = ui.col("field").lightened(0.10)
	sb.set_border_width_all(2)
	sb.border_color = ui.col_a("accent", 0.55)
	sb.set_corner_radius_all(ui.mi("panel_radius"))
	sb.anti_aliasing = true
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	return p


## The ONLY container for a count or a status. Three variants:
##   "on_chrome" — sits on a gradient bar, so it needs its own light fill
##   "on_field"  — sits on the dark field, so a border alone is enough
##   "status"    — a solid condition colour; pass the code as `status_code`
static func make_chip(text: String, variant: String = "on_field",
		status_code: String = "") -> PanelContainer:
	var ui := _ui()
	var chip := PanelContainer.new()

	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(ui.mi("corner_radius"))
	sb.anti_aliasing = true
	sb.content_margin_left = ui.m("chip_pad_h")
	sb.content_margin_right = ui.m("chip_pad_h")
	sb.content_margin_top = ui.m("chip_pad_v")
	sb.content_margin_bottom = ui.m("chip_pad_v")

	var fg: Color
	match variant:
		"on_chrome":
			# The tint and the ink both follow the bars: with the bars hidden this
			# chip is sitting on the field, so a white wash under white text would
			# be two invisible things stacked. See visible_colour().
			var on_light_field: bool = ui.bars_hidden() and ui.luminance(ui.col("field")) >= 0.5
			sb.bg_color = Color(0.0, 0.0, 0.0, 0.10) if on_light_field else Color(1.0, 1.0, 1.0, 0.10)
			fg = ui.col(visible_colour("chrome_fg"))
		"status":
			sb.bg_color = ui.status_colour(status_code if status_code != "" else text)
			fg = Color.WHITE
		_:
			sb.bg_color = ui.col("chip_bg")
			sb.set_border_width_all(1)
			sb.border_color = ui.col("chip_line")
			fg = ui.col("chip_fg")
	chip.add_theme_stylebox_override("panel", sb)
	if sb.bg_color.a < 1.0:
		FrostGlass.add_to(chip, ui.mi("corner_radius"))   # 2026-12-09 (user): translucent = frosted

	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	set_label(label, "chip", text)
	label.add_theme_color_override("font_color", fg)
	chip.add_child(label)
	return chip


## ISSUE #293 / #399: a character sprite cropped to its VISIBLE pixels.
##
## The sprite canvases are not padded alike (the Black/White sprites fill barely
## half of a 128px square), so fitting the whole canvas made those characters come
## out at half the height of everyone else. Fit the result of this instead and every
## character is the same size. Cached per texture path: get_image() is a CPU copy.
static var _visible_sprite_cache: Dictionary = {}

static func visible_sprite(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	var key: String = texture.resource_path
	if key != "" and _visible_sprite_cache.has(key):
		return _visible_sprite_cache[key]
	var used := Rect2i(Vector2i.ZERO, Vector2i(texture.get_size()))
	var img := texture.get_image()
	if img != null:
		var r := img.get_used_rect()
		if r.size.x > 0 and r.size.y > 0:
			used = r
	var cropped := AtlasTexture.new()
	cropped.atlas = texture
	cropped.region = Rect2(used)
	if key != "":
		_visible_sprite_cache[key] = cropped
	return cropped


## An empty position: 3px slot outline, 3% fill, 7px radius. Used for empty
## bench slots, empty deck-builder cells, empty discard piles and locked
## collection tiles.
##
## This is the replacement for the black voids the old screens drew. A slot the
## player can see is progress; a black rectangle is a bug they have to rule out.
## Drawn by UI_Slot.gdshader rather than a StyleBoxFlat — see that file for why.
## The short version: at the full-pill radius a circular slot needs, StyleBoxFlat's
## four corner arcs meet at the edge midpoints and double-blend their
## antialiasing, putting a white dot at north, east, south and west.
static func make_slot(slot_size: Vector2, circular: bool = false) -> ShaderRect:
	var ui := _ui()
	var s := ShaderRect.new()
	s.tracks_motion = false          # nothing here scrolls
	s.color = Color.WHITE            # the shader replaces this entirely
	s.custom_minimum_size = slot_size
	s.size = slot_size

	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_SLOT)
	# The shader clamps to half the short edge, so a big number is a circle. The
	# radius is captured here rather than re-derived by the painter, because
	# `circular` is the caller's choice and not a theme value.
	var radius: float = 9999.0 if circular else ui.m("slot_radius")
	s.painter = func(m: ShaderMaterial) -> void:
		var t := _ui()
		m.set_shader_parameter("fill_color", t.col("slot_fill"))
		m.set_shader_parameter("outline_color", t.col("slot"))
		m.set_shader_parameter("outline_px", t.m("slot_outline"))
		m.set_shader_parameter("corner_radius", radius)
	s.material = mat
	s.painter.call(mat)
	mat.set_shader_parameter("rect_size", slot_size)
	FrostGlass.add_to(s, minf(radius, minf(slot_size.x, slot_size.y) * 0.5))   # 2026-12-09 (user): frosted
	return s


## A fractional-progress bar. 12px tall, slot track, accent fill.
##
## ONLY for fractions. A whole number with no ceiling gets a box, because a bar
## with nothing to fill against is a progress track that does not exist — the
## same reason the "next unlock" panels were cut.
static func make_meter(value: float, maximum: float, width: float) -> Control:
	var ui := _ui()
	var h: float = ui.m("meter_h")

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, h)

	var track := Panel.new()
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	var track_sb := StyleBoxFlat.new()
	track_sb.bg_color = ui.col("slot")
	track_sb.set_corner_radius_all(ui.mi("meter_radius"))
	track_sb.anti_aliasing = true
	track.add_theme_stylebox_override("panel", track_sb)
	holder.add_child(track)

	var frac: float = 0.0 if maximum <= 0.0 else clampf(value / maximum, 0.0, 1.0)
	if frac > 0.0:
		var fill := Panel.new()
		fill.position = Vector2.ZERO
		# A meter at 2/419 must still be visible, so the fill never draws
		# narrower than its own corner diameter.
		fill.size = Vector2(maxf(width * frac, h), h)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = ui.col("accent")
		fill_sb.set_corner_radius_all(ui.mi("meter_radius"))
		fill_sb.anti_aliasing = true
		fill.add_theme_stylebox_override("panel", fill_sb)
		holder.add_child(fill)

	return holder


## Damage counters: ONE block per 10 HP, count fixed by the card's printed HP.
##
## NEVER a continuous bar. Attacks and effects in this game key off the NUMBER
## of counters ("this attack does 10 more damage for each damage counter on the
## Defending Pokemon"), so the blocks are load-bearing information, not
## decoration. Always shown alongside a numeric current/max.
##
## `bench` picks the smaller block size used under a benched Pokemon.
static func make_damage_counters(current_hp: int, max_hp: int, bench: bool = false, bonus_hp: int = 0) -> HBoxContainer:
	var ui := _ui()
	# 2026-12-04: every block is a CIRCLE now, so it is square - the width decides both sides.
	var bw: float = ui.m("dmg_bench_w" if bench else "dmg_active_w")
	var gap: int = ui.mi("dmg_bench_gap" if bench else "dmg_active_gap")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.set_meta(HP_BENCH_META, bench)

	var total: int = int(ceil(maxf(float(max_hp), 0.0) / 10.0))
	# Ceil the DAMAGE, not the remaining HP: a Pokemon on 5 of 50 has taken 45,
	# which is five counters' worth, and should read as one block left rather
	# than as an almost-full row.
	var damage: int = maxi(max_hp - current_hp, 0)
	var damaged: int = mini(int(ceil(float(damage) / 10.0)), total)
	# ISSUE #548: HP granted by an effect (Rocket's Hideout, Energy Root, a +HP match rule) is the
	# LAST blocks of the row, drawn in their own tint, so damage eats the bonus first.
	var bonus_blocks: int = clampi(int(floor(float(maxi(bonus_hp, 0)) / 10.0)), 0, total)
	row.set_meta(HP_BONUS_META, bonus_blocks)
	if bonus_blocks > 0:
		pass

	for i in total:
		var block := HPPip.new()
		block.custom_minimum_size = Vector2(bw, bw)
		block.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paint_hp_block(block, i, total, i >= (total - damaged), bonus_blocks, bench)
		row.add_child(block)

	if not bench:
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.tooltip_text = "Pale circles: HP left.
Red circles: damage counters - 10 damage each."
	return row


## 2026-12-04: ONE BLOCK'S LOOK, built or repainted (the HP-loss animation repaints them one at a time).
##
## Both states are the same circle, so the row reads as one set of tokens - but HP LEFT is a pale, see-through
## "glass" circle and a DAMAGE COUNTER is a solid, saturated red one. The damage is the thing that is drawn as a
## solid object, which is the right way round: the old look (bright green full, faint empty) read as "the green
## ones are the counters".
static func paint_hp_block(block: Panel, i: int, total: int, is_damaged: bool, bonus_blocks: int = 0,
		bench: bool = false) -> void:
	var fill: Color = hp_block_colour(i, total, is_damaged, bonus_blocks)
	var rim: Color = DMG_RIM
	if not is_damaged:
		rim = Color(HP_BONUS_FILL if i >= total - bonus_blocks else HP_FILL, HP_GLASS_RIM_ALPHA)
	# The rim is a fixed SHARE of the circle, so a bench circle's rim is as thin, relatively, as an Active one's.
	var rim_w: float = maxf(block.custom_minimum_size.x * HP_RIM_FRAC, 0.4)
	if block is HPPip:
		(block as HPPip).set_look(fill, rim, rim_w)
		return
	# Any plain Panel handed in still gets a circle-ish box.
	var sb := StyleBoxFlat.new()
	sb.anti_aliasing = true
	sb.set_corner_radius_all(int(floor(block.custom_minimum_size.x * 0.5)))
	sb.bg_color = fill
	block.add_theme_stylebox_override("panel", sb)


## ISSUE #548 / 2026-12-04 -- TWEAKABLE: the HP and damage-counter circles. HP left is the tint at
## HP_GLASS_ALPHA with a rim at HP_GLASS_RIM_ALPHA; bonus HP (Rocket's Hideout, Energy Root...) uses its own
## cyan tint the same way. A damage counter is DMG_FILL, fully opaque, with a darker DMG_RIM.
const HP_FILL := Color("90E09E")         # pale green, a touch of saturation (2026-12-07: a little greener, was 98DDAB)
const HP_BONUS_FILL := Color("9AD3E8")   # pale cyan-blue for effect-granted HP (2026-12-07: a little bluer, was 9FDCD5)
const HP_GLASS_ALPHA := 0.26
const HP_GLASS_RIM_ALPHA := 0.75
const HP_RIM_FRAC := 0.075              # rim thickness as a share of the circle's diameter (1.5px on an Active)
const DMG_FILL := Color("E8382B", 0.9)   # saturated red, a hair see-through
const DMG_RIM := Color("9E1C14")
const HP_BONUS_META := "hp_bonus_blocks"
const HP_BENCH_META := "hp_bench"

## The fill of block `i` in a row of `total` whose last `bonus_blocks` are effect-granted HP.
static func hp_block_colour(i: int, total: int, is_damaged: bool, bonus_blocks: int = 0) -> Color:
	# 2026-12-04: damage is a damage counter whatever HP it ate - bonus HP included.
	if is_damaged:
		return DMG_FILL
	return Color(HP_BONUS_FILL if i >= total - bonus_blocks else HP_FILL, HP_GLASS_ALPHA)


## Lifts a shop item off the screen with a drop shadow.
##
## The shadow is the item's OWN texture drawn black and semi-transparent, offset
## down and right — so it takes the item's exact silhouette. A coin casts a round
## shadow, a booster pack a rectangular one, and a card fan the shape of the fan.
## A generic blurred blob under everything would not.
##
## Mounted as a CHILD with show_behind_parent, deliberately, and this is the one
## place that differs from the price pills: a pill must NOT scale with the
## selection pulse, but a shadow must — an item that grows while its shadow stays
## put looks like the shadow came unstuck. Being a child also means it inherits
## any dim the screen applies to the item.
##
## Safe to call on an item other code walks: the shadow is a grandchild of the
## grid cell, so `for child in grid.get_children()` never sees it.
static func add_drop_shadow(item: TextureRect, grow: float = SHADOW_GROW,
		alpha: float = SHADOW_ALPHA, drop: float = SHADOW_DROP) -> TextureRect:
	if item == null or item.texture == null:
		return null

	var shadow := TextureRect.new()
	shadow.name = "drop_shadow"
	shadow.texture = item.texture
	# Match the item's own fitting exactly, or the silhouette will not line up.
	shadow.expand_mode = item.expand_mode
	shadow.stretch_mode = item.stretch_mode
	shadow.flip_h = item.flip_h
	shadow.flip_v = item.flip_v
	# ISSUE #198: sized and placed by ANCHORS, so it stays the same size as the
	# item and a fixed fraction right/down of it at every item size on every screen.
	# Setting a pixel size here would be inert anyway — a full-rect anchored
	# Control recomputes its rect from these fractions on the next layout pass.
	#
	# ISSUE #198 (retest 4): the vertical fraction is the horizontal one times the
	# item's ASPECT, so `drop` is the same number of PIXELS right as it is down on
	# a tall pack, a square coin and a wide banner alike. The aspect comes from the
	# texture rather than the rect, deliberately: the rect's size is not settled on
	# the frame a container child is added, and every item on these screens is
	# fitted to its own art anyway.
	var tex_size: Vector2 = item.texture.get_size()
	var aspect: float = 1.0
	if tex_size.y > 0.0:
		aspect = tex_size.x / tex_size.y
	var half: float = grow * 0.5
	shadow.anchor_left   = -half + drop
	shadow.anchor_right  = 1.0 + half + drop
	shadow.anchor_top    = -half + drop * aspect
	shadow.anchor_bottom = 1.0 + half + drop * aspect
	shadow.offset_left = 0.0
	shadow.offset_top = 0.0
	shadow.offset_right = 0.0
	shadow.offset_bottom = 0.0
	shadow.modulate = Color(0.0, 0.0, 0.0, alpha)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.show_behind_parent = true

	item.add_child(shadow)
	return shadow


# ─── Selection feedback ──────────────────────────────────────────────────────

## The rotating gradient ring. Mount it as a SIBLING of `target`, never a child.
##
## The selection tween scales the item; a ring parented to it would scale too
## and thicken as the item pulses. This is the same reason the shop price pills
## live on their own flat layer — see ShopChrome's "PILLS ARE NOT CHILDREN"
## note. Returns the ring so the caller can free it on deselect.
##
## `layer` is the flat Control the ring is added to; pass the same one every
## time so rings cannot end up interleaved with content.
static func add_selection_ring(layer: Control, target: Control,
		corner_radius: float = -1.0) -> ShaderRect:
	# Sized from the target's LIVE global rect, so this must be called with the
	# target at rest — mid-pulse it would bake the pulsed size in.
	return add_selection_ring_rect(layer, target.get_global_rect(), corner_radius)


## The same ring around a bare screen rect rather than a Control - for a cursor
## that hops between things that are not one node (a whole hand, a pile, a button).
## Move it afterwards with place_selection_ring(); the shader reads its own size,
## so resizing it every frame is free.
static func add_selection_ring_rect(layer: Node, r: Rect2,
		corner_radius: float = -1.0) -> ShaderRect:
	var ui := _ui()
	var inset: float = ui.SEL_RING_PX + 2.0

	var ring := ShaderRect.new()
	ring.color = Color.WHITE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = Z_RING

	ring.global_position = r.position - Vector2(inset, inset)
	ring.size = r.size + Vector2(inset, inset) * 2.0

	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_RING)
	mat.set_shader_parameter("grad_a", ui.col("chrome_grad_a"))
	mat.set_shader_parameter("grad_b", ui.col("chrome_grad_b"))
	mat.set_shader_parameter("grad_c", ui.col("chrome_grad_c"))
	mat.set_shader_parameter("ring_width", ui.SEL_RING_PX)
	mat.set_shader_parameter("inset", inset)
	mat.set_shader_parameter("corner_radius",
		ui.m("corner_radius") if corner_radius < 0.0 else corner_radius)
	ring.material = mat

	# Reduced motion freezes the gradient rather than removing the ring — the
	# outline is the selection cue, the spin is only flavour.
	var spin: float = TAU / ui.SEL_RING_PERIOD
	mat.set_shader_parameter("spin_speed", 0.0 if ui.motion_reduced() else spin)

	layer.add_child(ring)
	return ring


## ISSUE #451: the menu cursor / selection ring, made easy to see - thicker, spinning
## faster, and slowly breathing brighter and darker. TWEAKABLE: the four NAV_RING_* values.
const NAV_RING_PX        := 7.0    # was the theme's 4px
const NAV_RING_PERIOD    := 1.4    # seconds per revolution (theme: 3.0)
const NAV_RING_BRIGHT    := 1.6    # modulate at the bright end of the breath
const NAV_RING_DIM       := 0.65   # ...and at the dark end
const NAV_RING_BREATH    := 1.2    # seconds each way

static func strengthen_ring(ring: ShaderRect) -> void:
	if ring == null or not (ring.material is ShaderMaterial):
		return
	var mat := ring.material as ShaderMaterial
	mat.set_shader_parameter("ring_width", NAV_RING_PX)
	var reduced: bool = _ui().motion_reduced()
	mat.set_shader_parameter("spin_speed", 0.0 if reduced else TAU / NAV_RING_PERIOD)
	if reduced:
		return
	var tw := ring.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ring, "modulate", Color(NAV_RING_BRIGHT, NAV_RING_BRIGHT, NAV_RING_BRIGHT, 1.0), NAV_RING_BREATH)
	tw.tween_property(ring, "modulate", Color(NAV_RING_DIM, NAV_RING_DIM, NAV_RING_DIM, 1.0), NAV_RING_BREATH)


## Changes a ring's corner radius (the radius of its CENTRELINE, i.e. of the item's edge).
static func set_ring_radius(ring: Control, radius: float) -> void:
	if ring != null and ring.material is ShaderMaterial:
		(ring.material as ShaderMaterial).set_shader_parameter("corner_radius", radius)


## Moves a ring made by add_selection_ring_rect() onto another screen rect.
static func place_selection_ring(ring: Control, r: Rect2) -> void:
	var inset: float = _ui().SEL_RING_PX + 2.0
	ring.global_position = r.position - Vector2(inset, inset)
	ring.size = r.size + Vector2(inset, inset) * 2.0


## Where a TextureRect's picture ACTUALLY is on screen, including its own scale.
##
## A card node is often taller (or wider) than its art: a container stretches the
## rect, and STRETCH_KEEP_ASPECT draws the art at its top-left keeping the card's
## ratio, leaving empty space below. A ring sized from the node's rect then hangs
## off the bottom of the card. This measures the art itself, and runs it through
## the node's global transform so a pulsing card's ring grows and shrinks with it.
static func drawn_texture_rect(tr: TextureRect) -> Rect2:
	var local := Rect2(Vector2.ZERO, tr.size)
	if tr.texture != null and tr.stretch_mode in [TextureRect.STRETCH_KEEP_ASPECT,
			TextureRect.STRETCH_KEEP_ASPECT_CENTERED, TextureRect.STRETCH_KEEP_ASPECT_COVERED]:
		var ts: Vector2 = tr.texture.get_size()
		if ts.x > 0.0 and ts.y > 0.0 and tr.size.x > 0.0 and tr.size.y > 0.0:
			var s: float = minf(tr.size.x / ts.x, tr.size.y / ts.y)
			var drawn: Vector2 = ts * s
			var pos := Vector2.ZERO
			if tr.stretch_mode != TextureRect.STRETCH_KEEP_ASPECT:
				pos = (tr.size - drawn) * 0.5
			local = Rect2(pos, drawn)
	return transformed_rect(tr, local)


## A rect in `c`'s own coordinates, mapped to the canvas through its global
## transform (position, pivot and scale), so it follows a pulse.
static func transformed_rect(c: CanvasItem, local: Rect2) -> Rect2:
	var xf := c.get_global_transform()
	return Rect2(xf * local.position, local.size * xf.get_scale())


# ── Focus frame ──────────────────────────────────────────────────────────────
# The keyboard / pad cursor (and the mouse's pick-up): the selection ring, a light
# wash over whatever it frames so the framed cards read a little brighter, and an
# optional caption naming it ("Your Hand"). TWEAKABLE below.
const FOCUS_WASH := Color(1.0, 1.0, 1.0, 0.16)
const FOCUS_CAPTION_SIZE := 24
const FOCUS_CAPTION_OUTLINE := 10
## The caption may run wider than a small target (a discard pile) - at least this wide.
const FOCUS_CAPTION_MIN_W := 300.0


## One focus frame, hidden until placed. Put it in a screen-space layer.
static func add_focus_frame(layer: Node) -> Control:
	var frame := Control.new()
	frame.name = "FocusFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.visible = false
	layer.add_child(frame)

	var wash := ColorRect.new()
	wash.name = "Wash"
	wash.color = FOCUS_WASH
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(wash)

	var ring := add_selection_ring_rect(frame, Rect2(Vector2.ZERO, Vector2(10, 10)), 0.0)
	ring.name = "Ring"
	# The frame lives in its own screen layer, so it needs no z lift - and with one it
	# drew over a card being dragged onto it. Draw order is the layer's child order.
	ring.z_index = 0

	var caption := Label.new()
	caption.name = "Caption"
	style_label(caption, "name", "field_fg", FOCUS_CAPTION_SIZE)
	caption.add_theme_color_override("font_color", Color.WHITE)
	caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	caption.add_theme_constant_override("outline_size", FOCUS_CAPTION_OUTLINE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(caption)
	return frame


## Puts a focus frame on a screen rect. Square corners for cards and piles (card
## edges are straight); `rounded` for buttons, which have rounded corners.
static func place_focus_frame(frame: Control, r: Rect2, caption: String = "",
		rounded: bool = false) -> void:
	frame.visible = true
	frame.position = r.position
	frame.size = r.size
	var wash: ColorRect = frame.get_node("Wash")
	wash.position = Vector2.ZERO
	wash.size = r.size
	# A rounded button keeps its own face; the wash is for cards.
	wash.visible = not rounded
	var ring: Control = frame.get_node("Ring")
	var inset: float = _ui().SEL_RING_PX + 2.0
	ring.position = -Vector2(inset, inset)
	ring.size = r.size + Vector2(inset, inset) * 2.0
	var radius: float = _ui().m("corner_radius") if rounded else 0.0
	(ring.material as ShaderMaterial).set_shader_parameter("corner_radius", radius)
	var label: Label = frame.get_node("Caption")
	label.visible = caption != ""
	if caption != "":
		label.text = _ui().cased("name", caption)
		var w: float = maxf(r.size.x, FOCUS_CAPTION_MIN_W)
		label.position = Vector2((r.size.x - w) * 0.5, 0.0)
		label.size = Vector2(w, r.size.y)


## The grow half of the grow/shrink that has always meant "selected" here.
## Cards take the gentler scale, grid tiles the larger one.
## FLY IN WITH FRICTION. Moves `node` from `from` to `to` (local positions): it travels
## most of the way fast, slows as it goes, carries on a few px PAST the spot, then settles
## back -- as if thrown and falling back. Fades up from transparent alongside if `fade`.
## Returns the movement tween (bound to the node). TWEAKABLE: FLY_OVERSHOOT_PX, FLY_SETTLE_SHARE.
const FLY_OVERSHOOT_PX := 12.0
const FLY_SETTLE_SHARE := 0.25    # of the duration, spent falling back onto the spot

static func fly_in(node: Control, from: Vector2, to: Vector2, duration: float,
		delay: float = 0.0, fade: bool = true) -> Tween:
	node.position = from
	if fade:
		node.modulate.a = 0.0
	var dir: Vector2 = (to - from).normalized()
	var past: Vector2 = to + dir * FLY_OVERSHOOT_PX
	var move := node.create_tween()
	if delay > 0.0:
		move.tween_interval(delay)
	move.tween_property(node, "position", past, duration * (1.0 - FLY_SETTLE_SHARE)) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(node, "position", to, duration * FLY_SETTLE_SHARE) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if fade:
		var f := node.create_tween()
		if delay > 0.0:
			f.tween_interval(delay)
		f.tween_property(node, "modulate:a", 1.0, duration * 0.6)
	return move


static func pulse(target: Control, selected: bool, tile: bool = false) -> Tween:
	var ui := _ui()
	var to: float = 1.0
	if selected:
		to = ui.SEL_SCALE_TILE if tile else ui.SEL_SCALE_CARD

	target.pivot_offset = target.size * 0.5
	var tween := target.create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var time: float = 0.0 if ui.motion_reduced() else ui.SEL_SCALE_TIME
	tween.tween_property(target, "scale", Vector2(to, to), time)
	return tween


# ─── Text ────────────────────────────────────────────────────────────────────

## Applies a type role's face, size, tracking and colour to a Label.
##
## `colour_key` names a UITheme colour; the default suits the dark field.
## `size_px` overrides the role's size while keeping its face and casing — for
## the handful of places that want, say, a small_label's mono caps at a larger
## size. Leave it at -1 to take the role's own size, which is the normal case;
## a screen that overrides it everywhere is a screen that wants a different role.
static func style_label(label: Label, role: String, colour_key: String = "field_fg",
		size_px: int = -1) -> void:
	var ui := _ui()
	# Strip Kenney-era decoration. Legacy Labels carry outline and drop-shadow
	# overrides that were there to make a thin bevelled face readable on a busy
	# background; left in place they render the new font with a heavy black halo.
	for c in ["font_outline_color", "font_shadow_color"]:
		label.remove_theme_color_override(c)
	for k in ["outline_size", "shadow_offset_x", "shadow_offset_y", "shadow_outline_size"]:
		label.remove_theme_constant_override(k)

	label.add_theme_font_override("font", ui.font(role))
	label.add_theme_font_size_override("font_size", ui.size(role) if size_px < 0 else size_px)
	var ink: Color = ui.col(visible_colour(colour_key))
	# 2026-12-09 (user): a Sentence-case small label is "a little brighter" than the old mono
	# caps - the mockup's color-mix(field_fg 72%, field_mute) in place of plain field_mute.
	if role == "small_label" and colour_key == "field_mute":
		ink = ui.col("field_mute").lerp(ui.col("field_fg"), 0.72)
	label.add_theme_color_override("font_color", ink)
	var track: int = ui.tracking_px(role)
	if track != 0:
		label.add_theme_constant_override("font_spacing_glyph", track)


## Styles a Label AND sets its text with the role's casing applied.
##
## Use this rather than calling to_upper() at the call site. Titles, buttons,
## names and small labels come back uppercased; dialogue, attack text and card
## effects pass through untouched. Losing that distinction is losing the main
## win of leaving Kenney behind.
static func set_label(label: Label, role: String, text: String,
		colour_key: String = "field_fg", size_px: int = -1) -> void:
	style_label(label, role, colour_key, size_px)
	label.text = _ui().cased(role, text)


## Points a Button at one of the generated variant themes and applies the
## button role's casing to its text.
##
##   "primary"   the screen's one confirm action
##   "secondary" everything else, and the default
##   "selected"  the option currently in effect
##   "good"      a save with a pending change
##   "danger"    destructive
##   "warn"      a toggle that is currently on
##
## ── FIRES ON PRESS, NOT RELEASE ──────────────────────────────
## Godot's default is ACTION_MODE_BUTTON_RELEASE, which means nothing happens
## until the mouse comes back UP, and moving the pointer even slightly while
## held cancels the press outright. That reads as lag and as dropped clicks, and
## it is the single biggest thing making a menu feel sluggish. Every button
## styled through here fires the moment it is pressed.
##
## Anything destructive is behind a confirm dialog, so there is nothing here a
## press-to-fire button can do that a release-to-fire one could not.
## Translates a colour key for text that sits ON A CHROME BAR.
##
## With the bars hidden, anything painted in `chrome_fg` is no longer on a bar —
## it is on the FIELD, and `chrome_fg` is white in every theme, so on the light
## themes the screen title and every bar chip became invisible.
##
## Position, size, face and tracking are untouched. Only the ink changes, and
## only while the bars are hidden. That is the whole of it.
static func visible_colour(colour_key: String) -> String:
	if colour_key == "chrome_fg" and _ui().bars_hidden():
		return "field_fg"
	return colour_key


## Translates a button variant for a button that sits ON A CHROME BAR.
##
## Only `secondary` changes, and only because it is the one translucent variant:
## it has no colour of its own, so it is whatever it sits on, lightened or
## darkened. The theme keys it to the FIELD, which is right in the content area
## and wrong on a bar — and the two disagree on any theme pairing a pale field
## with a near-black bar, where a Cancel button came out black on black.
##
## Every other variant is an opaque fill and reads the same wherever it sits.
##
## Called by adopt_button() and make_footer_button(), which are the only two ways
## a button gets into a bar. No screen names the chrome variant itself.
## With the bars hidden the button is sitting on the FIELD, so the ordinary
## secondary face — which is keyed to the field — is the correct one again.
static func on_chrome(variant: String) -> String:
	if variant != "secondary":
		return variant
	return "secondary" if _ui().bars_hidden() else "secondary_chrome"


## The baked Theme for one button variant in the CURRENT theme.
##
## For the handful of places that assign `node.theme` themselves rather than
## calling style_button — a card tile that wants the secondary face as a panel,
## a popup built before UIKit existed. Those used to hardcode
## "res://UI_Themes/ui/ui_secondary.tres", which pinned them to whatever theme
## was baked last and would have left them un-themed forever. There is no path
## literal outside this file any more; keep it that way.
static func button_theme(variant: String = "secondary") -> Theme:
	var ui := _ui()
	var t: Theme = load("res://UI_Themes/ui/%s/ui_%s.tres" % [ui.current, variant])
	if t == null:
		push_error("UIKit: no button theme '%s' for theme '%s' — run Build_UI_Themes.gd"
			% [variant, ui.current])
	return t


## 2026-12-05 (user): EVERY FLOATING LABEL IS THE BOLD DISPLAY FACE (Baloo 2 ExtraBold since 2026-12-09) - "NO DAMAGE", "-10HP",
## "WEAK x2", "NEW!", "+1", the END TURN banner. They used to embolden the button theme's
## kenvector_future default font. One getter, so a floater can never drift back to it.
static func float_font() -> Font:
	return _ui().font_at(_ui().FONT_UI_BOLD)


## The screen-root Theme for the current theme: fonts, sizes and the neutral
## colours every Control inherits by walking up the tree.
static func base_theme() -> Theme:
	var ui := _ui()
	return load("res://UI_Themes/ui/%s/ui_base.tres" % ui.current)


## ── THE VARIANT IS REMEMBERED ────────────────────────────────
## The button's face is BAKED ART, one folder per theme, so it cannot recolour
## itself when the theme changes the way a shader-driven bar can — it has to be
## pointed at a different .tres. `set_meta` records which variant this button was
## last given so restyle_buttons() can repoint it without every caller having to
## remember. Never set a button's `theme` by hand; go through here.
static func style_button(button: Button, variant: String = "secondary") -> void:
	var ui := _ui()
	var path := "res://UI_Themes/ui/%s/ui_%s.tres" % [ui.current, variant]
	var t: Theme = load(path)
	if t == null:
		push_error("UIKit: no button theme '%s' for theme '%s' — run Build_UI_Themes.gd"
			% [variant, ui.current])
		return
	button.theme = t
	button.set_meta("ui_variant", variant)
	# 2026-12-09 (user): the translucent button is frosted glass; the solid ones are not.
	if variant == "secondary":
		FrostGlass.add_to(button, ui.m("btn_radius"))
	else:
		FrostGlass.remove_from(button)
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.text = ui.cased("button", button.text)


## 2026-12-09 (user): EVERY SCREEN HAS A WAY OUT ON SCREEN, even if it is only a bare [X] -
## touch play has no Escape key. Pinned to `parent`'s top-right corner; pressing it calls
## `on_press` (the screen's own Escape / back handler). Deliberately plain: screens that want
## a nicer back button will replace it one by one. FOCUS_NONE so the keyboard / pad cursor
## never lands on it - their Escape / B already does the same job.
const CLOSE_X_SIZE := 44.0

## ISSUE #607: show the touch-only buttons (Crouch, Undo, the fishing [X])? A touchscreen, a phone / tablet build,
## or force_touch_ui (set it from the debugger to try them with a mouse).
static var force_touch_ui := false

static func touch_ui() -> bool:
	return force_touch_ui or DisplayServer.is_touchscreen_available() or OS.has_feature("ios") or OS.has_feature("android")


static func add_close_x(parent: Control, on_press: Callable, margin: float = 12.0) -> Button:
	var b := Button.new()
	b.name = "CloseX"
	b.text = "X"
	style_button(b, "secondary")
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(CLOSE_X_SIZE, CLOSE_X_SIZE)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -margin - CLOSE_X_SIZE
	b.offset_right = -margin
	b.offset_top = margin
	b.offset_bottom = margin + CLOSE_X_SIZE
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## Repoints every Button under `root` at the current theme's baked art, keeping
## whichever variant each one already had. This is what a screen calls when the
## theme changes under it.
##
## A Button that never went through style_button() carries no variant meta and is
## left alone — that is deliberate, because the only such buttons are ones
## painting their own face for a reason (the boot splash's two).
static func restyle_buttons(root: Node) -> void:
	for node in _walk(root):
		if node is Button and node.has_meta("ui_variant"):
			var b := node as Button
			var was := b.text            # style_button re-cases, which is idempotent
			style_button(b, String(b.get_meta("ui_variant")))
			b.text = was


static func _walk(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_walk(child))
	return out


## ISSUE #254: hold a set of controls DEAD until the work they started is on
## screen, then hand them back.
##
## This is the shape that actually fixes "the button keeps firing after I stopped
## clicking". That symptom is a slow screen, not a fast player: when a press
## kicks off a few hundred ms of loading and redrawing, every click the player
## makes in the meantime is hundreds of ms apart and perfectly deliberate, so no
## global time-window debounce can tell them apart from intent (one was tried
## globally in GameState and reverted — see the note there). The screen is the
## only thing that knows it is not ready, so the screen says so, and a greyed
## control explains the pause instead of swallowing the click silently.
##
## Usage — await the slow half INSIDE the hold, or the lock releases immediately:
##     UIKit.hold_buttons([next_btn, prev_btn], true)
##     await _do_the_slow_thing()
##     UIKit.hold_buttons([next_btn, prev_btn], false)
static func hold_buttons(buttons: Array, held: bool) -> void:
	for b in buttons:
		if b is BaseButton and is_instance_valid(b):
			(b as BaseButton).disabled = held


## ISSUE #255: THE selection colour — the one "this is on" fill in the game.
##
## It is the `selected` button variant's own fill, so anything that has to paint
## a selected state by hand — a locked-on filter chip, a type chip that carries
## its own colour when idle — comes out the same colour as the Options buttons,
## and a theme swap moves every one of them together. Green is reserved for
## save/confirm and must not be used to mean "selected".
##
## Normally the header gradient's middle stop, but a theme with a dark or
## desaturated chrome bar falls back to its accent — UITheme.selection_for()
## owns that decision and Build_UI_Themes.gd bakes the button face from the same
## call, so the two can never disagree.
## Draws a small trash bin filling `c`: lid handle, lid, body outline and two slots. Hand-drawn
## because there is no bin icon in Image_Assets, and every measurement is a fraction of `c`, so
## it scales with whatever button it sits on. Connect it to a full-rect, MOUSE_FILTER_IGNORE
## child Control's `draw` signal. Used by the deck builder's delete-deck button and the Pokémon
## spawn editor's remove-species button.
static func draw_trash_icon(c: Control, colour: Color) -> void:
	var w := c.size.x
	var h := c.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var cx := w * 0.5
	var body_w := w * 0.44
	var body_h := h * 0.42
	var body_top := h * 0.34
	var thick := maxf(1.0, h * 0.055)

	# handle, then the lid just under it
	c.draw_rect(Rect2(cx - body_w * 0.20, body_top - h * 0.20, body_w * 0.40, h * 0.055), colour)
	c.draw_rect(Rect2(cx - body_w * 0.62, body_top - h * 0.13, body_w * 1.24, h * 0.065), colour)
	# body outline
	c.draw_rect(Rect2(cx - body_w * 0.5, body_top, body_w, body_h), colour, false, thick)
	# two slots down the body
	var slot_top := body_top + body_h * 0.20
	var slot_h := body_h * 0.60
	c.draw_rect(Rect2(cx - body_w * 0.20 - thick * 0.5, slot_top, thick, slot_h), colour)
	c.draw_rect(Rect2(cx + body_w * 0.20 - thick * 0.5, slot_top, thick, slot_h), colour)


static func selection_colour() -> Color:
	var ui := _ui()
	return ui.selection_for(ui.THEMES[ui.current])


## The text colour that reads on an arbitrary fill. Mirrors what the baked button
## art does for good / warn / danger / selected.
static func ink_on(fill: Color) -> Color:
	return _ui().ink_on(fill)


## A footer action button — Cancel, Save, Buy, Close, Confirm.
##
## Buttons autosize to their text, so "Save" came out visibly narrower than
## "Cancel" sitting next to it. Every footer action is at least FOOTER_BTN_W
## wide so a pair reads as a pair; longer labels still grow past it.
static func make_footer_button(text: String, variant: String = "secondary") -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, on_chrome(variant))
	b.custom_minimum_size.x = FOOTER_BTN_W
	return b


## A themed drop-down for game screens. The list is drawn on the screen itself and
## grows out of the box - see UIDropdown (UI_Dropdown.gd). Add items, then fit_width().
static func make_dropdown(min_w: float, text_role: String = "name") -> UIDropdown:
	return UIDropdown.new(min_w, text_role)


# ─── Controller / keyboard navigation for menu tiles ─────────────────────────
#
# Godot's own focus navigation already walks between Buttons with the arrows,
# D-pad and stick (see Input_Device.gd). What it can't reach are the TILES every
# collection screen is made of — deck builder cards, coins, sleeves, costumes,
# shop items — because those are plain TextureRects / Controls that take a mouse
# click through a gui_input handler, and a plain Control is never focusable.
#
# make_nav_tile() fixes that WITHOUT touching each screen's click logic:
#   - the tile becomes focusable, so the D-pad / arrows land on it and the menu
#     focus ring draws round it;
#   - Space / Enter / pad A while it has focus REPLAYS A LEFT CLICK into the
#     tile's own gui_input signal, and pad X / X / Delete replays a RIGHT click,
#     so the screen's existing "_on_X_clicked(event, ...)" handler runs exactly
#     as it does for the mouse (deck builder: left adds a copy, right removes one);
#   - focus arriving / leaving echoes mouse_entered / mouse_exited, so hover
#     effects (the pause menu's tile grow) follow the cursor too;
#   - the nearest ScrollContainer above it gets follow_focus, so moving onto a
#     tile scrolled out of view brings it into view.
# The hold-to-zoom previews find the tile through pointer_control() below.
const NAV_TILE_META := "nav_tile"
## ISSUE #530/#531: Delete only means "remove one" (right click) on tiles that have a
## right-click job (the deck builder). Everywhere else it is left alone, so the DEL
## debug menu / REPORT BUG still opens while a tile (a coin) holds focus. X still works.
const NAV_DELETE_META := "nav_tile_delete"

static func make_nav_tile(c: Control, hover_echo: bool = true, delete_is_secondary: bool = false) -> void:
	if c == null or c.has_meta(NAV_TILE_META):
		return
	c.set_meta(NAV_TILE_META, true)
	if delete_is_secondary:
		c.set_meta(NAV_DELETE_META, true)
	c.focus_mode = Control.FOCUS_ALL
	# A Button keeps its own focus face otherwise (drawn ON TOP of normal - see the
	# UI overhaul notes); the gradient ring is the focus cue for tiles.
	if c is BaseButton:
		c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	c.gui_input.connect(func(event: InputEvent) -> void: _nav_tile_input(event, c))
	if hover_echo:
		c.focus_entered.connect(func() -> void:
			if nav_active() and is_instance_valid(c):
				c.mouse_entered.emit())
		c.focus_exited.connect(func() -> void:
			if nav_active() and is_instance_valid(c):
				c.mouse_exited.emit())
	if c.get_parent() != null:
		_follow_focus_above(c)
	else:
		# Built before being added to its grid: catch the scroll box once it is.
		c.tree_entered.connect(_follow_focus_above.bind(c), CONNECT_ONE_SHOT)


## TOUCH RIGHT-CLICK (2026-12-09, user): a TWO-FINGER TAP whose first finger landed on a tile
## marked here is a right click on that tile (deck builder: remove a copy) instead of the usual
## Escape (Touch_Gestures). Godot's own GUI picking decides which tile the first finger pressed
## (top-most, clipped, nothing over it), so it is recorded from the tile's own gui_input.
## The tile's LEFT action must happen on release, not press: the first finger's release is
## swallowed by the gesture, so a press-time add would land and the right click undo it.
static var touch_secondary_tile: Control = null
static var touch_secondary_ms: int = -1

static func mark_touch_secondary(c: Control) -> void:
	c.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
				and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			touch_secondary_tile = c
			touch_secondary_ms = Time.get_ticks_msec())


## A one-press shortcut for a menu button: `pad` (a JOY_BUTTON_*, or -1) and `keys` (KEY_*s)
## press it while its screen is up - InputDevice._menu_shortcut() does the pressing, and only
## while the button is visible and enabled. See UIInput's MENU_PAD_* for what each pad button
## means across screens. Letter keys stand down while a text box or the on-screen keyboard is
## taking typing.
static func set_shortcut(btn: BaseButton, pad: int, keys: Array = []) -> void:
	if btn == null:
		return
	btn.set_meta("sc_pad", pad)
	btn.set_meta("sc_keys", keys)


## ISSUE #453: a screen opening on the player's current pick (their coin, sleeve, costume)
## puts the cursor ON it and scrolls it into view, so a pad player starts from there.
## Waits a frame for the grid to lay out first - before that every rect is at 0,0.
static func focus_and_reveal(c: Control) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return
	var tile: Control = c if c.has_meta(NAV_TILE_META) else null
	if tile == null:
		for ch in c.find_children("*", "Control", true, false):
			if ch.has_meta(NAV_TILE_META):
				tile = ch
				break
	if tile == null:
		return
	tile.grab_focus()
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
			break
		p = p.get_parent()


static func _follow_focus_above(c: Control) -> void:
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).follow_focus = true
			return
		p = p.get_parent()


static func _nav_tile_input(event: InputEvent, c: Control) -> void:
	if event is InputEventMouse:
		return
	if UIInput.is_accept(event):
		c.accept_event()
		synth_click(c, MOUSE_BUTTON_LEFT)
	elif UIInput.is_secondary(event):
		if event is InputEventKey and (event as InputEventKey).keycode == KEY_DELETE \
				and not c.has_meta(NAV_DELETE_META):
			return
		c.accept_event()
		synth_click(c, MOUSE_BUTTON_RIGHT)


## Sends a press + release of `button` into the Control's gui_input signal, as if the
## mouse had clicked its centre. Stops after the press if the handler freed the node.
static func synth_click(c: Control, button: int) -> void:
	for down in [true, false]:
		if not is_instance_valid(c) or not c.is_inside_tree():
			return
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = down
		ev.position = c.size * 0.5
		ev.global_position = c.get_global_rect().get_center()
		c.gui_input.emit(ev)


## True while the player is on the keyboard or a pad (the menu focus ring shows).
static func nav_active() -> bool:
	var dev: Node = Engine.get_main_loop().get_root().get_node_or_null("/root/InputDevice")
	return dev != null and dev.using_nav()


## The Control the "pointer" is on: the focused tile while the player is on the
## keyboard / pad, otherwise whatever the mouse is over. Every hold-to-zoom preview
## asks this instead of gui_get_hovered_control(), so the zoom key previews the
## tile under the focus ring as well as the one under the mouse.
static func pointer_control(node: Node) -> Control:
	var vp := node.get_viewport()
	if vp == null:
		return null
	if nav_active():
		var f: Control = vp.gui_get_focus_owner()
		if f != null and f.has_meta(NAV_TILE_META):
			return f
	return vp.gui_get_hovered_control()


static func _ui() -> Node:
	return Engine.get_main_loop().get_root().get_node("/root/UITheme")

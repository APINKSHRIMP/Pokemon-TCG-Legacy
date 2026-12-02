extends Control

## THE BAG — the player's things, opened from the Trainer card's "View Bag" button.
##
## SECTIONS (user, 2026-12-01): a row of tabs under the header splits the bag into
##   KEY ITEMS   the TCG Tracker Map, the Medal of the Elders, rods and fishing permits
##   FOOD        Pokémon foods with how many you carry (art: Image_Assets/Food)
##   BAIT        the fishing baits (foods with "Bait" in the name)
##   ITEMS       evolution items xN (Image_Assets/Evo_Items, EvoItems) -- more kinds later
##   FURNITURE   Pokémon beds ("Hay Bale Pokemon Bed"...): spares, then the ones placed in
##               your room. Home furniture will join them here later (user, 2026-12-01).
## Switch with a click on a tab, Q / E, Page Up / Page Down, Tab / Shift+Tab, or the pad's
## LB / RB or LT / RT. The last tab you looked at is remembered until the game closes.
##
## SELECTING: click a cell (or move onto it with the keys / pad) to pick it. The pick gets
## the costume screen's selection ring and its name + description under the grid; an entry
## with "spin": true (the evolution items) spins as a thin 3D cut-out ONLY while picked.
## USE (evolution items): when your FOLLOWER can evolve with the picked item right now, a USE
## button appears in the footer (Space / A on the item does the same). It closes the menus and
## asks, on the map, "Use [ITEM] and allow X to evolve into Y?" (PokemonEvolution.use_from_bag).
## Key items are KEY ITEMS in _section_entries; add a new one there.
## An entry may carry "art_path" (a full path) instead of "art" (an Assorted_Extras name).
## A section too tall for the screen scrolls.

## TWEAKABLE — grid shape and text.
## Live: the cells and art grow with UIKit.item_scale(), and a wider screen fits more
## columns (UIKit.fit_grid). The _BASE values are the 1920x1080 design.
const COLUMNS_BASE := 6
var COLUMNS       := COLUMNS_BASE
const CELL_SIZE_BASE := Vector2(280.0, 300.0)
var CELL_SIZE     := CELL_SIZE_BASE
const CELL_SEP    := 24
var ART_BOX       := 200.0 * UIKit.item_scale()  ## the most room the art gets, above the caption
const NAME_FONT   := 26
const GRID_INSET_Y := 30.0
## How fast the picked evolution item turns (radians a second, like the costume screen).
const EVO_SPIN_SPEED := 0.8
const INFO_FONT := 26
const INFO_H := 70.0
## The section tabs: the row's top inset in the content band, its height, the gap between
## tabs, a tab's narrowest width, and the room the row takes above the grid.
const TAB_Y := 18.0
const TAB_H := 56.0
const TAB_GAP := 14
const TAB_MIN_W := 190.0
const TAB_ROOM := 84.0
const EMPTY_SECTION_TEXT := "Nothing in here yet."
## The tabs, in order: [id, label].
const SECTIONS := [["key", "Key items"], ["food", "Food"], ["bait", "Bait"], ["items", "Items"], ["furniture", "Furniture"]]

## Each row: {"label", and either "item" (an item name) or "flag" (a progress key)}.
## Rods and permits are filled in from FishingRods so their names live in one place.
const FLAG_ITEMS := []

@onready var grid        : GridContainer = $"bag_grid_container"
@onready var cancel_btn  : Button        = $"bag_cancel_button"
@onready var audio_player = AudioStreamPlayer.new()

var _count_chip_holder : Control = null
var _count_chip : Control = null
var _selected : Control = null
var _info : Label = null
var _tabs : Array = []
var _shelf : Control = null       ## everything of the current section (grid / scroll / empty text)
var _use_btn : Button = null
## The section on show; remembered for the next time the bag opens (this run only).
static var _section : int = 0


func _ready() -> void:
	add_child(audio_player)
	var audio_stream = load(SoundManagerScript.menu_bgm())
	if audio_stream != null:
		audio_player.stream = audio_stream
		audio_player.bus = SoundManagerScript.MUSIC_BUS
		audio_player.stream.loop = true
		if not SoundManagerScript.play_menu_family_bgm():   # ISSUE #446
			audio_player.play()

	cancel_btn.pressed.connect(_on_cancel_pressed)
	var bars := UIKit.convert_legacy_screen(self, "Bag")
	_count_chip_holder = bars["header"].left
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")   # ISSUE #292: Cancel is the negative colour
	_use_btn = UIKit.make_footer_button("Use", "primary")
	_use_btn.visible = false
	_use_btn.pressed.connect(_on_use_pressed)
	bars["footer"].centre.add_child(_use_btn)

	var fit := UIKit.fit_grid(Vector2(UIKit.screen_w() - 120.0, UIKit.content_h() - TAB_ROOM), CELL_SIZE_BASE,
		Vector2(CELL_SEP, CELL_SEP))
	CELL_SIZE = (fit["cell"] as Vector2).floor()
	COLUMNS = int(fit["columns"])
	grid.visible = false   # the scene's grid is only a placeholder now: each section builds its own
	_build_info_line()
	_build_tabs()
	_show_section(_section)


## The first cell starts picked (keys / pad need somewhere to start). Waits a frame so the
## grid has laid out and the ring is sized from the cell's real rect.
func _pick_first(g: GridContainer) -> void:
	await get_tree().process_frame
	if is_instance_valid(g) and g.get_child_count() > 0:
		(g.get_child(0) as Control).grab_focus()


## What the player has in section `id` ("key", "food", "bait", "items", "furniture"), in display order.
func _section_entries(id: String) -> Array:
	var out: Array = []
	match id:
		"key":
			# The TCG Tracker App, from registering at the Town Hall (MapManager._handle_registration).
			if GameState.has_item(MapManager.TRACKER_ITEM):
				out.append({"label": MapManager.TRACKER_LABEL, "art": MapManager.TRACKER_ITEM})
			# Beating all three Town Hall Card Elders (GameState.mark_opponent_beaten).
			if GameState.has_item(GameState.MEDAL_OF_ELDERS_ITEM):
				out.append({"label": GameState.MEDAL_OF_ELDERS_LABEL, "art": GameState.MEDAL_OF_ELDERS_ITEM})
			for rod in FishingRods.ROD_ORDER:
				if GameState.has_item(rod):
					out.append({"label": FishingRods.label(rod), "art": rod})
			for permit in FishingRods.PERMIT_LABELS:
				if GameState.has_item(permit):
					out.append({"label": FishingRods.label(permit), "art": permit})
			for row in FLAG_ITEMS:
				if bool(GameState.progress.get(row["flag"], false)):
					out.append({"label": row["label"], "art": row["art"]})
		"food", "bait":
			# FOLLOWING POKÉMON foods, in the order the CSV names them (SUPER FOOD is debug, last).
			# A food with "Bait" in its name is a fishing bait and lives in BAIT.
			var foods := GameState.get_foods()
			var food_order: Array = FollowingPokemon.food_names()
			for food_name in foods.keys():
				if food_name not in food_order:
					food_order.append(food_name)
			for food_name in food_order:
				var n := int(foods.get(food_name, 0))
				if n <= 0 or _is_bait(str(food_name)) != (id == "bait"):
					continue
				out.append({"label": "%s x%d" % [food_name, n], "art_path": FollowingPokemon.food_art_path(str(food_name))})
		"items":
			# EVOLUTION ITEMS, in Evo_Items.json order.
			var evo := GameState.get_evo_items()
			for item in EvoItems.ids():
				var n := int(evo.get(item, 0))
				if n > 0:
					out.append({"label": "%s x%d" % [EvoItems.label(str(item)), n],
							"art_path": EvoItems.art_path(str(item)), "spin": true,
							"evo_item": str(item),
							"description": EvoItems.description(str(item))})
		"furniture":
			# POKÉMON BEDS: spares, then the ones placed in your room. (Home furniture later.)
			var spare := GameState.get_spare_beds()
			for bed_name in PokemonHome.bed_names():
				var n := int(spare.get(bed_name, 0))
				if n > 0:
					out.append({"label": "%s x%d" % [bed_name, n], "art_path": PokemonHome.bed_icon_path(str(bed_name))})
			for bed_name in PokemonHome.slots():
				if str(bed_name) != "":
					out.append({"label": "%s (in your room)" % bed_name, "art_path": PokemonHome.bed_icon_path(str(bed_name))})
	return out


static func _is_bait(food_name: String) -> bool:
	return food_name.to_lower().contains("bait")


# ---- the tabs ---------------------------------------------------------------

func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.name = "bag_tabs"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", TAB_GAP)
	row.position = Vector2(0.0, UIKit.CONTENT_TOP + TAB_Y)
	row.size = Vector2(UIKit.screen_w(), TAB_H)
	add_child(row)
	for i in SECTIONS.size():
		var b := Button.new()
		b.text = str(SECTIONS[i][1])
		b.custom_minimum_size = Vector2(TAB_MIN_W, TAB_H)
		b.focus_mode = Control.FOCUS_NONE   # the arrows stay in the grid; tabs switch with Q / E etc.
		b.pressed.connect(func() -> void: _switch_to(i))
		row.add_child(b)
		_tabs.append(b)


## The tab on show is the "selected" button art; the others plain. Each shows its count.
func _paint_tabs() -> void:
	for i in _tabs.size():
		var b: Button = _tabs[i]
		var n := _section_entries(str(SECTIONS[i][0])).size()
		b.text = str(SECTIONS[i][1]) + ("  %d" % n if n > 0 else "")
		UIKit.style_button(b, "selected" if i == _section else "secondary")


func _switch_to(index: int) -> void:
	index = posmod(index, SECTIONS.size())
	if index == _section:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_show_section(index)


## Swaps the shelf for section `index`: the old pick, grid and scroll go; a fresh grid is built.
func _show_section(index: int) -> void:
	_section = clampi(index, 0, SECTIONS.size() - 1)
	_clear_selection()
	if _shelf != null and is_instance_valid(_shelf):
		_shelf.queue_free()
	_shelf = Control.new()
	_shelf.name = "bag_shelf"
	_shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shelf)
	move_child(_shelf, _info.get_index())
	_paint_tabs()
	var entries := _section_entries(str(SECTIONS[_section][0]))
	if _count_chip != null and is_instance_valid(_count_chip):
		_count_chip.queue_free()
	if _count_chip_holder != null:
		_count_chip = UIKit.make_chip("%d %s" % [entries.size(), "item" if entries.size() == 1 else "items"], "on_chrome")
		_count_chip_holder.add_child(_count_chip)
	_build(entries)


# ---- the shelf --------------------------------------------------------------

## The picked item's name and description, at the foot of the content band.
func _build_info_line() -> void:
	_info = Label.new()
	UIKit.set_label(_info, "body", "", "field_fg", INFO_FONT)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.position = Vector2(60.0, UIKit.CONTENT_TOP + UIKit.content_h() - INFO_H)
	_info.size = Vector2(UIKit.screen_w() - 120.0, INFO_H)
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_info)


func _build(entries: Array) -> void:
	var top := UIKit.CONTENT_TOP + TAB_ROOM
	if entries.is_empty():
		var empty := Label.new()
		UIKit.set_label(empty, "body", EMPTY_SECTION_TEXT)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.position = Vector2(0.0, top + (UIKit.content_h() - TAB_ROOM) * 0.35)
		empty.size = Vector2(UIKit.screen_w(), 60.0)
		_shelf.add_child(empty)
		return

	var g := GridContainer.new()
	g.name = "bag_grid"
	g.columns = COLUMNS
	g.add_theme_constant_override("h_separation", CELL_SEP)
	g.add_theme_constant_override("v_separation", CELL_SEP)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf.add_child(g)
	for entry in entries:
		g.add_child(_make_cell(entry))

	# Centre the block in the content band: a GridContainer only lays out from its
	# own top-left, so the size is worked out from the cells.
	var cols: int = mini(entries.size(), COLUMNS)
	var rows: int = int(ceil(float(entries.size()) / float(COLUMNS)))
	var content := Vector2(cols * CELL_SIZE.x + (cols - 1) * CELL_SEP,
			rows * CELL_SIZE.y + (rows - 1) * CELL_SEP)
	g.size = content
	g.position = Vector2((UIKit.screen_w() - content.x) * 0.5, top + GRID_INSET_Y * 0.5)
	# Too tall for the content band (lots of foods): scroll it. The info line under the grid
	# takes its own strip.
	var room := UIKit.content_h() - TAB_ROOM - GRID_INSET_Y - INFO_H
	if content.y > room:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		scroll.position = g.position
		scroll.size = Vector2(content.x + 20.0, room)
		_shelf.add_child(scroll)
		g.reparent(scroll, false)
		g.position = Vector2.ZERO
		g.custom_minimum_size = content
	_pick_first.call_deferred(g)


func _make_cell(entry: Dictionary) -> Control:
	var cell := UIKit.make_panel()
	cell.custom_minimum_size = CELL_SIZE
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.focus_mode = Control.FOCUS_ALL
	cell.set_meta("entry", entry)
	cell.gui_input.connect(func(event: InputEvent) -> void:
		if UIInput.is_click(event):
			cell.grab_focus()
			_select(cell))
	cell.focus_entered.connect(func() -> void: _select(cell))

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(box)

	var art_path := str(entry.get("art_path", "res://Image_Assets/Assorted_Extras/%s.png" % str(entry.get("art", ""))))
	if art_path != "" and ResourceLoader.exists(art_path):
		var tex: Texture2D = load(art_path)
		# Pixel art: a whole-number enlargement (24px rods x8), or a plain fit when the
		# art is bigger than the box (the 200px permits fit at 1x).
		var tex_size := tex.get_size()
		var fit := minf(ART_BOX / tex_size.x, ART_BOX / tex_size.y)
		if fit >= 1.0:
			fit = floorf(fit)
		var rect := TextureRect.new()
		rect.texture = tex
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.custom_minimum_size = tex_size * fit
		rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(rect)
		cell.set_meta("art_node", rect)

	var name_label := Label.new()
	UIKit.set_label(name_label, "body", str(entry["label"]), "field_fg", NAME_FONT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size = Vector2(CELL_SIZE.x - 30.0, 0.0)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)
	return cell


## The old pick goes flat: no spin, no ring, no USE.
func _clear_selection() -> void:
	if _selected != null and is_instance_valid(_selected):
		# (get_meta with a null default still errors on a missing key: test first.)
		if _selected.has_meta("art_node"):
			var old_art = _selected.get_meta("art_node")
			if old_art != null and is_instance_valid(old_art):
				Spin3D.clear(old_art)
		if _selected.has_meta("select_ring"):
			var old_ring = _selected.get_meta("select_ring")
			if old_ring != null and is_instance_valid(old_ring):
				old_ring.queue_free()
			_selected.remove_meta("select_ring")
	_selected = null
	if _info != null:
		_info.text = ""
	if _use_btn != null:
		_use_btn.visible = false


## Picks `cell`: ring, info line, the 3D spin for a "spin" entry and USE when it can be used.
func _select(cell: Control) -> void:
	if cell == _selected:
		return
	_clear_selection()
	_selected = cell
	var ring := UIKit.add_selection_ring_rect(cell, cell.get_global_rect())
	var inset: float = UITheme.SEL_RING_PX + 2.0
	ring.position = -Vector2(inset, inset)
	ring.size = cell.size + Vector2(inset, inset) * 2.0
	UIKit.strengthen_ring(ring)
	cell.set_meta("select_ring", ring)
	var entry: Dictionary = cell.get_meta("entry", {})
	var art = cell.get_meta("art_node") if cell.has_meta("art_node") else null
	if bool(entry.get("spin", false)) and art is TextureRect:
		Spin3D.overlay_on(art, (art as TextureRect).texture, null, "darken").spin_speed = EVO_SPIN_SPEED
	var text := str(entry.get("label", ""))
	var desc := str(entry.get("description", ""))
	var use_note := _use_note(entry)
	if _info != null:
		_info.text = text + ("  -  " + desc if desc != "" else "") + use_note
	if _use_btn != null:
		_use_btn.visible = use_note != ""


## " Use it on Spike!" when the picked evolution item can evolve your follower right now (and
## the bag is open over the map, so there is a map to go back to); "" otherwise.
func _use_note(entry: Dictionary) -> String:
	var item := str(entry.get("evo_item", ""))
	if item == "" or GameState.menu_overlay_host == null or not is_instance_valid(GameState.menu_overlay_host):
		return ""
	if PokemonEvolution.bag_targets(item).is_empty():
		return ""
	return "  (Use it on %s!)" % PokemonHome.name_of(GameState.get_follower())


## USE: every menu closes and the map asks "Use [ITEM] and allow X to evolve into Y?".
func _on_use_pressed() -> void:
	if _selected == null or not is_instance_valid(_selected):
		return
	var item := str((_selected.get_meta("entry", {}) as Dictionary).get("evo_item", ""))
	if item == "" or PokemonEvolution.bag_targets(item).is_empty():
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var host: Node = GameState.menu_overlay_host
	if host == null or not is_instance_valid(host) or not host.has_method("_close_menu_overlay"):
		return
	host.call("_close_menu_overlay")
	PokemonEvolution.use_from_bag.call_deferred(item)


func _on_cancel_pressed() -> void:
	if GameState.close_sub_menu(): return   # map is still loaded behind us — just pop this overlay
	SceneCache.change_scene("res://Scenes/Main_Menu_Scenes/Main_Menu_Scene.tscn")


## -1 / +1 for "previous / next section" presses, 0 for anything else.
func _section_step(event: InputEvent) -> int:
	var page := UIInput.page_step(event)   # Page Up / Down, pad LT / RT
	if page != 0:
		return page
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_Q:
			return -1
		if k == KEY_E:
			return 1
		if k == KEY_TAB:
			return -1 if (event as InputEventKey).shift_pressed else 1
	if event is InputEventJoypadButton and event.pressed:
		var b := (event as InputEventJoypadButton).button_index
		if b == JOY_BUTTON_LEFT_SHOULDER:
			return -1
		if b == JOY_BUTTON_RIGHT_SHOULDER:
			return 1
	return 0


func _input(event: InputEvent) -> void:
	if UIInput.is_cancel(event):   # Escape, Backspace or pad B
		get_viewport().set_input_as_handled()
		_on_cancel_pressed()
		return
	var step := _section_step(event)
	if step != 0:
		get_viewport().set_input_as_handled()
		_switch_to(_section + step)
		return
	# Space / A on a usable evolution item = USE.
	if UIInput.is_accept(event) and _use_btn != null and _use_btn.visible:
		get_viewport().set_input_as_handled()
		_on_use_pressed()

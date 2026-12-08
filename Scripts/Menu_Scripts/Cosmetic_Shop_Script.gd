extends Control

# ============================================================
# COSMETIC SHOP — SLEEVE SELLERS, COSTUME SALESMEN AND GENERAL STORES
# ============================================================
# One screen for every NPC who sells a cosmetic. Structurally the Coin Shop's twin: a
# grid of buyable items, a cost/cash readout, buy + cancel, an "OWNED" stamp on anything
# the player already has, and a full-screen reveal after a purchase.
#
# THREE DIFFERENCES from the Coin Shop:
#   1. There is no "back" texture to flip from — a sleeve IS a card back and a costume is
#      a character sprite — so the reveal uses the COSTUME FADE-IN instead of the coin
#      flip: the image starts fully black and fades up over the dim overlay (mirrors
#      MapManager._play_costume_fadein).
#   2. The stock is per-NPC rather than global. GameState.current_shop_id picks the block
#      in cosmetic_shop_inventory.json, so another seller elsewhere in the world runs this
#      exact screen with different wares — no code changes, just a new block in the JSON
#      and a shop_id on the NPC.
#   3. NO SPARKLE PARTICLES on the selected cell. The glitter is reserved for things that
#      actually shine — holo cards and coins (Coin_Shop, Holo_Rare_Shop, Coin_Case,
#      Pack_Opening, and the coinflip/holo-gift reveals in MapManager). Selection here is
#      the pulse tween alone. Do not re-add it.
#
# WHAT is being sold is the "kind" field: where the art comes from, the shape of a grid
# cell, and which GameState collection the purchase is banked into. Four kinds —
# sleeve, costume, coin and item — and the block's kind is only its DEFAULT: every row
# may carry its own, which is how the Fish Shop sells a rod, two costumes and a coin off
# one shelf. Names are bare basenames exactly as the art folder and the player's progress
# array spell them ("Oricorio_Pink", "Fisher_M", "Zz Gyarados Blue", "Proto_Rod").
#
# An "item" is anything that is not a card, a coin or a cosmetic — the fishing rods are
# the first of them. A row whose art is missing, or is still the 1px stand-in, shows its
# name in the cell instead, so a shop is usable before its sprites are drawn.
#
# PAGES (the Fish Shop). A block may carry "pages": [{title, kind, columns, items}, ...]
# instead of one "items" list. The screen then shows one page at a time with < > arrows
# under the header, exactly like the Card Mart's set stepper. A page's kind/columns work
# as a block's do. Rows on a fish_coins shop may also carry:
#   "rod": true          a fishing rod -- owned once it or any BETTER rod is owned, priced
#                        with the best owned rod's discount (FishingRods), and buying it
#                        also banks every worse rod
#   "not_for_sale": true shown greyed as OWNED and never sold (the Celeste Harbour permit
#                        Olly hands over in the opening scene, so the page says permits exist)
# and a row whose item a keeper has not yet announced (FishShopDialogue.UNLOCKS) is
# hidden until they have.
#
# LEAGUE POINTS SHOPS. A block with "league_points": true charges each row's "lp_cost" in
# League Points (GameState.league_spend -- spending never lowers League Rank) and shows the
# LP wallet chip left of the cash one, with the LP icon on the price pills. In such a block
# a row's cash "cost" defaults to 0 (LP only); give it a "cost" to charge cash as well.
# It uses the same second-currency slot as Fish Coins, so a block is one or the other.
#
# PACKS. Kind "pack" sells a booster: "name" is the pack ART basename in Image_Assets/Packs
# ("base1_a", "gym2_c" -- the set id is everything before the last underscore). A pack is
# never OWNED; buying one opens it on the spot through PackOpeningManager, like the Card Mart.
#
# There is deliberately NO sold-out gate. A seller's shelf is finite and never restocks,
# so once the player owns the lot the shop simply opens with everything stamped OWNED
# rather than being replaced by a "come back later" line that would never come true.
# ============================================================


# ─── Constants ───────────────────────────────────────────────────────────────

const INVENTORY_PATH  := "res://NPC_and_Opponent_Data/cosmetic_shop_inventory.json"
const SLEEVE_FOLDER   := "res://Image_Assets/Sleeves"
const SLEEVE_SMALL    := "res://Image_Assets/Sleeves/small"
const COSTUME_FOLDER  := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const COIN_FOLDER     := "res://Image_Assets/Coins"
const ITEM_FOLDER     := "res://Image_Assets/Assorted_Extras"
const GYM_PLAZA       := "res://Scenes/Map_Scenes/Gym_Plaza.tscn"

const KIND_SLEEVE  := "sleeve"
const KIND_COSTUME := "costume"
const KIND_COIN    := "coin"
const KIND_ITEM    := "item"
const KIND_PACK    := "pack"
## EVOLUTION ITEMS (2026-12-01): "name" is the Evo_Items.json id ("fire-stone"). Consumable
## and stackable, so never OWNED -- buy as many as you like. Pixel art, spun in 3D like a costume.
const KIND_EVO_ITEM := "evo_item"
const EVO_ITEM_FOLDER := "res://Image_Assets/Evo_Items"
## FOOD (2026-12-01): "name" is a bag food's name ("Sardine Bait", "Apple (Red)"), art from
## FollowingPokemon.food_art_path. Consumable like an evo item: never OWNED, buy as many as you like.
const KIND_FOOD := "food"
const PACK_FOLDER  := "res://Image_Assets/Packs"

## TWEAKABLE — art this small in either direction is treated as a stand-in rather than a
## picture, and the cell shows the row's name instead. The placeholder rod art is 1x1.
const PLACEHOLDER_ART_SIZE := 8.0

## TWEAKABLE — fallback price for an inventory entry with no "cost" field. The real
## prices live in cosmetic_shop_inventory.json; keep this high enough that a malformed
## entry cannot quietly sell something at an out-of-date price.
const DEFAULT_ITEM_COST := 400

## TWEAKABLE — how far an item's ART is knocked back in each resting state. Both are applied
## with self_modulate on the art rect so the price pill, a sibling under the same wrapper,
## keeps its own colour. OWNED_DIM was 0.2 alongside the old centred "OWNED" stamp; with the
## grey pill carrying that message the item no longer has to be blacked out.
const OWNED_DIM      := Color(0.45, 0.45, 0.45)
const UNSELECTED_DIM := Color(0.8, 0.8, 0.8)

## The box the grid is laid out inside, in screen pixels. Grown from (260,190)/(1400,610)
## when the "Your money / Sleeve cost" label block was replaced by the wallet chip and
## per-item price pills (see ShopChrome) — that block used to reserve a 190px band across
## the bottom of the screen. Bottom edge is kept clear of the bottom border at y977 so the
## pills, which hang below their cells, still have somewhere to go.
const GRID_AREA_POS  := Vector2(160.0, 140.0)
const GRID_AREA_SIZE := Vector2(1600.0, 780.0)
## With pages, the stepper takes the band under the header, so the grid starts lower.
const PAGED_GRID_AREA_POS  := Vector2(160.0, 200.0)
const PAGED_GRID_AREA_SIZE := Vector2(1600.0, 720.0)

## TWEAKABLE — the page stepper, same measurements as Pack_Purchase's set stepper.
const STEPPER_ARROW_W := 78.0
const STEPPER_NAME_W  := 520.0
const STEPPER_GAP     := 24
const STEPPER_Y       := 112.0
const STEPPER_H       := 62.0

## TWEAKABLE — grid shape. Cells are sized to fit GRID_AREA_SIZE, so a seller stocking
## more items gets smaller cells rather than an overflowing grid. A block may override
## the column count with its own "columns" field (10 items at columns 5 = 2 rows of 5).
const MAX_COLUMNS  := 4
const CELL_SEP     := 60

## TWEAKABLE — per-kind cell shape. ASPECT is width/height; MAX_CELL_H caps the cell so a
## small stock list never upscales the source past its native size.
##   sleeve : the card-back box (432 x 594), thumbnails are 300 x 412
##   costume: the battle sprites are square, and are drawn at their native 160px
const SLEEVE_ASPECT   := 432.0 / 594.0
const SLEEVE_MAX_CELL := 412.0
## Everything that is not a sleeve is drawn in a square cell and aspect-fitted inside it,
## so a mixed shelf of costumes, coins and items lines up.
const COSTUME_ASPECT  := 1.0
const COSTUME_MAX_CELL := 320.0

## TWEAKABLE — the purchase reveal. A costume shares the sleeve's box: the aspect-fit
## below letterboxes a square sprite inside it, exactly as the overworld gift reveal does.
const REVEAL_SIZE      := Vector2(432.0, 594.0)
const REVEAL_FADE      := 1.0   # seconds to fade from black to full colour
const REVEAL_SLOW_SPIN := 0.3   # rad/s, a bought coin's turn once it has landed. TWEAKABLE.
const REVEAL_SPIN_SPEED := 0.8  # rad/s: a bought costume's slow 3D turn (Spin3D). TWEAKABLE.
const REVEAL_COIN_BACK  := "res://Image_Assets/Coins/Back Basic.png"

## ISSUE #163: TWEAKABLE - peak scale of the selected-item pulse. Raised from 1.02,
## which on a 400px sleeve was a 4px swell nobody could see. 1.10 grows a full-size
## cell by ~20px a side, still inside the 60px CELL_SEP so neighbours do not touch.
const SELECT_PULSE     := 1.10


# ─── State ───────────────────────────────────────────────────────────────────

var inventory       : Array = []
var shop_kind       : String = KIND_SLEEVE
var shop_title      : String = "Sleeve Shop"
var shop_columns    : int = 0        # 0 = let the grid pick; set from the block's "columns"
var player_cash     : int = 0
## Fish Coins: only a block with "fish_coins": true shows them or charges them (the Fish
## Shop). Its rows then carry a "fish_cost" on top of their cash "cost", and BOTH must be
## covered to buy.
var uses_fish_coins : bool = false
## League Points: a block with "league_points": true. Shares the Fish Coin slot below
## (player_fish_coins / fish_cost / fish_coin_chip all mean "the second currency").
var uses_league_points : bool = false
var player_fish_coins : int = 0
var _owned_items    : Dictionary = {}
## Every page of the block (one page when it has none), and which one is showing.
var _pages          : Array = []
var _page_index     : int = 0
var _page_label     : Label = null
var _prev_btn       : Button = null
var _next_btn       : Button = null

var selected_cell   : Control = null
var _active_tween   : Tween = null
var _in_purchase_seq : bool = false
## The reveal's OK button, held so _input() can press it from the keyboard.
var _reveal_ok_btn  : Button = null


# ─── Theme references ────────────────────────────────────────────────────────



# ─── Node references ─────────────────────────────────────────────────────────

@onready var grid              : GridContainer = $item_grid_container
@onready var buy_btn           : Button        = $item_buy_button
@onready var cancel_btn        : Button        = $buy_cancel_button
@onready var header_label      : Label         = $large_header_text_label

## The top-right cash pill, built at runtime by ShopChrome. Replaces the four font-61
## "Your money / Sleeve cost" Labels that used to sit bottom-right; each item now carries
## its own price on a pill in its bottom-right corner.
var wallet_chip : Control = null
## The Fish Coin chip left of the cash one -- null in every shop but a fish_coins block.
var fish_coin_chip : Control = null

## The flat layer every price pill is drawn on. Pills are NOT children of the cells: the
## selection tween scales a cell, and a nested pill would be scaled along with it instead of
## the item growing and shrinking behind a price that stays put.
var pill_layer  : Control = null


# ─── Lifecycle ───────────────────────────────────────────────────────────────

func _ready() -> void:
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_SHOP_2, true)

	_load_inventory()
	_load_player_data()

	header_label.text = shop_title

	grid.add_theme_constant_override("h_separation", CELL_SEP)
	grid.add_theme_constant_override("v_separation", CELL_SEP)

	_build_chrome()
	wallet_chip = ShopChrome.add_wallet_chip(self, player_cash)
	ShopChrome.token_icon = League.ICON_PATH if uses_league_points else ShopChrome.FISH_COIN_ICON
	if uses_fish_coins or uses_league_points:
		fish_coin_chip = ShopChrome.add_fish_coin_chip(self, player_fish_coins, wallet_chip)
	pill_layer  = ShopChrome.add_pill_layer(self)

	buy_btn.disabled = true
	buy_btn.pressed.connect(_on_buy_pressed)
	cancel_btn.pressed.connect(_on_cancel_pressed)

	await get_tree().process_frame
	_build_item_grid()


## Swaps the old bordered chrome for the Spectrum Night bars and moves this
## screen's controls into them. ShopChrome's wallet chip stays pinned top-right
## on its own layer (z 1000) so it draws over the header bar, which is exactly
## where the design wants the balance.
func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, "")
	# The title names the seller and is written at runtime, so the existing Label
	# moves into the header rather than being replaced.
	UIKit.adopt_label(header_label, bars["header"].centre)

	# Cancel first: the footer slot is an HBox, so insertion order is left-to-right.
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")   # ISSUE #292: Cancel is the negative colour
	UIKit.adopt_button(buy_btn, bars["footer"].centre, "primary")

	if _pages.size() > 1:
		_build_page_stepper()


## "<  Rods  >" under the header, as Pack_Purchase does for card sets.
func _build_page_stepper() -> void:
	var stepper := HBoxContainer.new()
	stepper.name = "page_stepper"
	stepper.add_theme_constant_override("separation", STEPPER_GAP)
	stepper.alignment = BoxContainer.ALIGNMENT_CENTER
	stepper.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stepper.offset_top = STEPPER_Y
	stepper.offset_bottom = STEPPER_Y + STEPPER_H
	add_child(stepper)

	_prev_btn = Button.new()
	_next_btn = Button.new()
	_page_label = Label.new()
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIKit.adopt_button(_prev_btn, stepper, "neutral", false)   # ISSUE #292
	UIKit.adopt_label(_page_label, stepper, "title", "field_fg")
	UIKit.adopt_button(_next_btn, stepper, "neutral", false)   # ISSUE #292
	_prev_btn.text = "<"
	_next_btn.text = ">"
	_prev_btn.custom_minimum_size.x = STEPPER_ARROW_W
	_next_btn.custom_minimum_size.x = STEPPER_ARROW_W
	_page_label.custom_minimum_size.x = STEPPER_NAME_W
	_page_label.text = String(_pages[_page_index].get("title", ""))
	_prev_btn.pressed.connect(_step_page.bind(-1))
	_next_btn.pressed.connect(_step_page.bind(1))


## Cursor onto the new page's first item (the old one was freed by the page swap).
func _focus_first_item() -> void:
	var first: Control = InputDevice.first_focusable_in(grid)
	if first == null:
		first = _next_btn   # a page of nothing but owned items has no tile to land on
	if first != null:
		first.grab_focus()


func _step_page(step: int) -> void:
	if _in_purchase_seq:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_show_page(_page_index + step)
	if UIKit.nav_active():
		_focus_first_item.call_deferred()   # cursor to the new page's first item, whatever turned it


## Swaps the shelf for page `index`: selection cleared, grid and pills rebuilt.
func _show_page(index: int) -> void:
	if _active_tween:
		_active_tween.kill()
		_active_tween = null
	selected_cell = null
	_update_buy_button()
	ShopChrome.clear_pills(pill_layer)
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	_apply_page(index)
	if _page_label != null:
		_page_label.text = String(_pages[_page_index].get("title", ""))
	_build_item_grid()



# ─── Data loading ────────────────────────────────────────────────────────────

## Stock is chosen by GameState.current_shop_id, which the seller NPC sets on its way in
## (MapManager._open_cosmetic_shop). An id with no block falls back to the first one in
## the file so a mistyped shop_id shows a working shop rather than an empty screen.
func _load_inventory() -> void:
	var file := FileAccess.open(INVENTORY_PATH, FileAccess.READ)
	if file == null:
		push_error("CosmeticShop: cannot open " + INVENTORY_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	if not data is Dictionary:
		push_error("CosmeticShop: inventory JSON did not parse to Dictionary")
		return

	var block = data.get(GameState.current_shop_id, null)
	if not block is Dictionary:
		push_warning("CosmeticShop: no stock block for shop_id '" + GameState.current_shop_id
				+ "' — falling back to the first block in the file")
		for key in data.keys():
			if data[key] is Dictionary and data[key].has("items"):
				block = data[key]
				break
	if not block is Dictionary:
		return

	shop_kind    = String(block.get("kind", KIND_SLEEVE))
	shop_title   = block.get("title", _default_title(shop_kind))
	shop_columns = int(block.get("columns", 0))
	uses_fish_coins = bool(block.get("fish_coins", false))
	uses_league_points = bool(block.get("league_points", false)) and not uses_fish_coins
	_pages = []
	if block.get("pages") is Array:
		for page in block["pages"]:
			if page is Dictionary:
				_pages.append(page)
	if _pages.is_empty():
		_pages.append({"title": "", "kind": shop_kind, "columns": shop_columns,
				"items": block.get("items", [])})
	_apply_page(0)


## Makes page `index` the current stock: its rows (those on sale yet), kind and columns.
func _apply_page(index: int) -> void:
	_page_index = posmod(index, _pages.size())
	var page: Dictionary = _pages[_page_index]
	shop_kind    = String(page.get("kind", shop_kind))
	shop_columns = int(page.get("columns", 0))
	inventory = []
	for entry in page.get("items", []):
		if entry is Dictionary and _row_on_sale(entry):
			inventory.append(entry)


## Hidden until a keeper has announced it (Fish Shop only).
func _row_on_sale(entry: Dictionary) -> bool:
	if not uses_fish_coins:
		return true
	return FishShopDialogue.item_unlocked(String(entry.get("name", "")))


func _default_title(kind: String) -> String:
	match kind:
		KIND_COSTUME: return "Costume Shop"
		KIND_COIN:    return "Coin Shop"
		KIND_ITEM:    return "Shop"
		KIND_PACK:    return "Pack Shop"
		KIND_EVO_ITEM: return "Evolution Items"
		KIND_FOOD:    return "Food"
	return "Sleeve Shop"


## A row's kind: its own if it states one, else the block's. This is the one thing that
## lets a single shelf hold four different sorts of thing.
func _item_kind(entry: Dictionary) -> String:
	return String(entry.get("kind", shop_kind))


func _load_player_data() -> void:
	player_cash = GameState.get_cash()
	player_fish_coins = GameState.league_lp() if uses_league_points else GameState.get_fish_coins()
	# Costume filenames are stored lower-cased and with the .png suffix; sleeves are stored
	# as bare basenames. _is_owned() does the per-kind lookup, so nothing is cached here for
	# costumes — GameState is already the single source of truth for both.
	# Loaded whatever the block's kind is: a mixed shelf may carry a sleeve row.
	for item_name in GameState.get_sleeves():
		_owned_items[String(item_name)] = true


## True when the player already has this item. Sleeves and costumes live in different
## progress arrays with different key formats, so the lookup goes through GameState rather
## than being open-coded here.
func _is_owned(item_name: String, kind: String) -> bool:
	match kind:
		KIND_COSTUME: return GameState.has_costume(item_name)
		KIND_COIN:    return GameState.has_coin(item_name)
		KIND_ITEM:    return GameState.has_item(item_name)
		KIND_PACK:    return false   # consumable: always on sale
		KIND_EVO_ITEM: return false  # consumable: always on sale
		KIND_FOOD:    return false   # consumable: always on sale
	return _owned_items.has(item_name)


func _grid_area_pos() -> Vector2:
	return PAGED_GRID_AREA_POS if _pages.size() > 1 else GRID_AREA_POS


## The shelf area grows with the screen: the full extra width and height.
func _grid_area_size() -> Vector2:
	return (PAGED_GRID_AREA_SIZE if _pages.size() > 1 else GRID_AREA_SIZE) + UIKit.screen_extra()


# ─── Texture resolution ──────────────────────────────────────────────────────

## Grid art. ISSUE #199: SLEEVES USE THE FULL-SIZE ORIGINAL, not the small/ copy.
##
## The thumbnails are 300x412 and SLEEVE_MAX_CELL is 412, so a shop stocking only a
## few sleeves drew each one at up to 1.37x its source and they visibly softened.
## A seller stocks a handful of items, not a whole collection wall, so the full-size
## art is affordable here — the collection screens, which show every sleeve at once,
## still use small/. Costume sprites are already small (160px square) and have only
## one file either way.
func _load_item_texture(item_name: String, kind: String) -> Texture2D:
	if kind != KIND_SLEEVE:
		return _load_flat_texture(item_name, kind)
	return _load_item_texture_full(item_name, kind)


## Same lookup at full size, for the purchase reveal. The reveal box is 432x594 and the
## sleeve thumbnails are only 300x412, so showing one there would upscale it by 1.44x. One
## full-size texture in a menu is cheap; a whole grid of them would not be, which is why
## the grid still uses small/. Costumes have no second copy — same file both times.
func _load_item_texture_full(item_name: String, kind: String) -> Texture2D:
	if kind != KIND_SLEEVE:
		return _load_flat_texture(item_name, kind)

	for ext in [".png", ".jpg"]:
		var full_path : String = SLEEVE_FOLDER + "/" + item_name + String(ext)
		if ResourceLoader.exists(full_path):
			var full_tex := load(full_path) as Texture2D
			if full_tex != null:
				return full_tex
	push_warning("CosmeticShop: no texture found for sleeve " + item_name)
	return null


## Costumes, coins and items are all one file in one folder, at one size — the only
## difference is which folder. A missing file is not fatal: the cell falls back to the
## row's name (see _build_item_grid), which is also how a not-yet-drawn item reads.
func _load_flat_texture(item_name: String, kind: String) -> Texture2D:
	var folder := COSTUME_FOLDER
	match kind:
		KIND_COIN: folder = COIN_FOLDER
		KIND_ITEM: folder = ITEM_FOLDER
		KIND_PACK: folder = PACK_FOLDER
		KIND_EVO_ITEM: folder = EVO_ITEM_FOLDER
		KIND_FOOD:
			var food_path := FollowingPokemon.food_art_path(item_name)
			return load(food_path) as Texture2D if food_path != "" else null
	# EXPORT 2026-11-24: match the file's real case (the PCK is case-sensitive; rows are hand-typed).
	var path := AssetLookup.resolve(folder, item_name, ".png")
	if path != "" and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	push_warning("CosmeticShop: no texture found for %s '%s' in %s" % [kind, item_name, folder])
	return null


# ─── Grid building ───────────────────────────────────────────────────────────

## One shared 1x1 transparent texture, for a row whose art is missing. The cell then
## shows its name (is_stand_in in _build_item_grid) rather than nothing at all.
static var _blank_tex: ImageTexture = null
func _blank_texture() -> Texture2D:
	if _blank_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_blank_tex = ImageTexture.create_from_image(img)
	return _blank_tex


## Cells are sized from the stock count rather than fixed, so a seller with three items
## gets big ones and a seller with ten still fits inside GRID_AREA_SIZE. The whole block
## is then re-centred inside that area — a GridContainer only lays out from its top-left.
func _build_item_grid() -> void:
	var count := inventory.size()
	if count == 0:
		return

	var columns : int = shop_columns if shop_columns > 0 else MAX_COLUMNS
	columns = min(count, columns)
	var rows    : int = int(ceil(float(count) / float(columns)))
	grid.columns = columns

	# One cell shape for the whole shelf, from the BLOCK's kind: a mixed shop is square and
	# each row's art is aspect-fitted inside it. Only an all-sleeve shop gets the tall box.
	var aspect   : float = SLEEVE_ASPECT if shop_kind == KIND_SLEEVE else COSTUME_ASPECT
	var max_cell : float = SLEEVE_MAX_CELL if shop_kind == KIND_SLEEVE else COSTUME_MAX_CELL

	var area_size := _grid_area_size()
	# Width: the whole screen, CELL_SEP at least between items and at each edge -- the row
	# is spread evenly across it below rather than packed into the middle.
	var fit_w : float = (UIKit.screen_w() - float(columns + 1) * CELL_SEP) / float(columns)
	var fit_h : float = (area_size.y - float(rows - 1) * CELL_SEP) / float(rows)
	# Height is the binding dimension: pick whichever of the two limits is tighter once
	# the item's aspect is applied, and never upscale past the source's native height.
	var cell_h : float = min(fit_h, fit_w / aspect, max_cell * UIKit.item_scale())
	var cell_size := Vector2(cell_h * aspect, cell_h)

	for entry in inventory:
		var item_name : String = String(entry.get("name", ""))
		var cost      : int    = int(entry.get("cost", 0 if uses_league_points else DEFAULT_ITEM_COST))
		var fish_cost : int    = 0
		if uses_fish_coins:
			fish_cost = int(entry.get("fish_cost", 0))
		elif uses_league_points:
			fish_cost = int(entry.get("lp_cost", 0))
		var is_rod    : bool   = bool(entry.get("rod", false))
		var kind      : String = _item_kind(entry)
		# A rod is priced with the best owned rod's discount; the full price is kept
		# for the struck-out "was" pill.
		var full_cost      : int = cost
		var full_fish_cost : int = fish_cost
		if is_rod:
			cost      = FishingRods.discounted(full_cost, item_name)
			fish_cost = FishingRods.discounted(full_fish_cost, item_name)
		var label     : String = String(entry.get("label", _format_item_name(item_name)))
		if kind == KIND_EVO_ITEM and not entry.has("label"):
			label = EvoItems.label(item_name)
		if item_name == "":
			continue

		# A row with no art yet still gets a cell: it is a real thing on sale, and hiding
		# it would make a missing sprite look like a missing item.
		var tex := _load_item_texture(item_name, kind)
		var tex_wide : float = 0.0 if tex == null else tex.get_size().x
		var tex_high : float = 0.0 if tex == null else tex.get_size().y
		var is_stand_in : bool = tex_wide < PLACEHOLDER_ART_SIZE or tex_high < PLACEHOLDER_ART_SIZE
		if tex == null:
			tex = _blank_texture()

		var is_owned : bool = _is_owned(item_name, kind)
		if is_rod:
			is_owned = FishingRods.owned_or_superseded(item_name)
		if bool(entry.get("not_for_sale", false)):
			is_owned = true

		# Wrapper carries the cell geometry and the metadata; the TextureRect inside is
		# aspect-fitted so an item whose source is off-aspect is letterboxed, not squashed.
		var wrapper := Control.new()
		wrapper.custom_minimum_size = cell_size
		wrapper.size                = cell_size
		# NOT clipped: the price pill deliberately overhangs the cell's bottom-right corner
		# and a clipping wrapper would slice it in half. The art below is aspect-fitted to
		# the cell, so nothing else can spill out.
		wrapper.clip_contents       = false
		wrapper.set_meta("item_name",  item_name)
		wrapper.set_meta("item_cost",  cost)
		wrapper.set_meta("item_fish_cost", fish_cost)
		wrapper.set_meta("item_full_cost", full_cost)
		wrapper.set_meta("item_full_fish_cost", full_fish_cost)
		wrapper.set_meta("is_rod", is_rod)
		# Name over the art: rods and permits only (FishingRods knows both).
		wrapper.set_meta("show_name", is_rod or FishingRods.PERMIT_LABELS.has(item_name))
		wrapper.set_meta("is_owned",   is_owned)
		wrapper.set_meta("item_kind",  kind)
		wrapper.set_meta("item_label", label)

		var tex_size := tex.get_size()
		var s : float = minf(cell_size.x / tex_size.x, cell_size.y / tex_size.y)
		# Item art (rods, permits) is pixel art: snap an enlargement to a whole number so
		# every pixel stays the same size. Stand-ins are left alone (they are hidden).
		if (kind == KIND_ITEM or kind == KIND_EVO_ITEM or kind == KIND_FOOD) and s >= 1.0 and not is_stand_in:
			s = floorf(s)
		var disp_size := Vector2(tex_size.x * s, tex_size.y * s)

		var rect := TextureRect.new()
		rect.texture             = tex
		rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode        = TextureRect.STRETCH_SCALE
		if kind == KIND_EVO_ITEM or kind == KIND_FOOD:
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.custom_minimum_size = disp_size
		rect.size                = disp_size
		rect.position            = (cell_size - disp_size) / 2.0
		rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		wrapper.add_child(rect)

		# Stand-in art: the name goes in the cell so the shelf reads while the sprite is
		# still to be drawn. It is a child of the wrapper, so it pulses with the selection.
		if is_stand_in and not (is_rod or FishingRods.PERMIT_LABELS.has(item_name)):
			var name_label := Label.new()
			name_label.text                 = label
			name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
			name_label.autowrap_mode        = TextServer.AUTOWRAP_WORD_SMART
			name_label.size                 = cell_size
			name_label.custom_minimum_size  = cell_size
			name_label.mouse_filter         = Control.MOUSE_FILTER_IGNORE
			name_label.add_theme_font_size_override("font_size", 36)
			wrapper.add_child(name_label)

		if is_owned:
			_mark_cell_owned(wrapper)
		else:
			# self_modulate on the ART, never modulate on the wrapper: modulate propagates
			# into the price pill and would dim that along with the item.
			rect.self_modulate = UNSELECTED_DIM
			wrapper.gui_input.connect(_on_item_clicked.bind(wrapper))
			UIKit.make_nav_tile(wrapper)   # D-pad / arrows land on it, A / Space picks it

		grid.add_child(wrapper)
		UIKit.add_drop_shadow(rect)

	# Re-centre the block inside the grid area. The content size is computed from the cells
	# rather than read back off the container: a GridContainer only lays out from its own
	# top-left, and its size is not settled on the frame the children are added. Rows are
	# recomputed from what actually went in, in case an item's texture failed to load.
	var placed : int = grid.get_child_count()
	if placed == 0:
		return
	var placed_cols : int = min(placed, columns)
	var placed_rows : int = int(ceil(float(placed) / float(placed_cols)))
	# Columns spread evenly across the screen: the gap between items equals the gap to the
	# screen edges, so a short shelf is spaced out rather than huddled in the middle.
	var h_gap : int = int(ShopChrome.spread_gap(UIKit.screen_w(), placed_cols, cell_size.x, CELL_SEP))
	grid.add_theme_constant_override("h_separation", h_gap)
	var content := Vector2(
		float(placed_cols) * cell_size.x + float(placed_cols - 1) * h_gap,
		float(placed_rows) * cell_size.y + float(placed_rows - 1) * CELL_SEP
	)
	grid.size     = content
	grid.position = Vector2(
		ShopChrome.spread_left(UIKit.screen_w(), placed_cols, cell_size.x, h_gap),
		_grid_area_pos().y + (_grid_area_size().y - content.y) / 2.0)

	# After the re-centre, never before: pills anchor to each cell's global rect and the whole
	# block has just moved.
	_refresh_pills()


## Knocks the item back and lets its pill carry the OWNED message. The centred font-40
## "OWNED" stamp this used to add is gone — the grey pill says it now, in the same corner
## every other shop puts a price. Dimming is done with self_modulate on the ART rect so the
## pill, which is also a child of the wrapper, keeps its own colour.
func _mark_cell_owned(wrapper: Control) -> void:
	Spin3D.clear(_art_rect(wrapper))   # back to flat before the OWNED dim
	wrapper.set_meta("is_owned", true)
	wrapper.modulate     = Color(1, 1, 1, 1)
	wrapper.scale        = Vector2(1.0, 1.0)
	wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrapper.focus_mode   = Control.FOCUS_NONE   # the menu cursor skips owned items too

	var art := _art_rect(wrapper)
	if art != null:
		art.self_modulate = OWNED_DIM


# ─── Price pills ─────────────────────────────────────────────────────────────

## The art rect inside a cell wrapper — the thing that gets dimmed and pulsed.
func _art_rect(wrapper: Control) -> TextureRect:
	for child in wrapper.get_children():
		if child is TextureRect:
			return child
	return null


## Rebuilds the whole set of pills. Called after the grid is laid out and after any purchase —
## not just for the item bought: spending puts the rest of the shelf out of reach, and those
## pills have to turn red to say so. An item's pill reads grey OWNED once it is in the
## collection, replacing the centred font-40 stamp.
##
## Deferred a frame so the GridContainer has actually placed its children; each pill anchors to
## its cell's global rect. Every caller reaches this with selection cleared and scales back at
## 1, which is what keeps those rects the resting ones.
func _refresh_pills() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# Lay the grid out NOW. A Container sorts its children in a deferred call, and a
	# rebuild started from a button press (a page arrow, a purchase) reaches this point
	# before that call has run -- every cell still reported the first cell's rect, so
	# every pill stacked on the first item until the next page change.
	grid.notification(Container.NOTIFICATION_SORT_CHILDREN)

	ShopChrome.clear_pills(pill_layer)
	for child in grid.get_children():
		if not (child is Control) or not is_instance_valid(child) or child.is_queued_for_deletion():
			continue
		var cost : int = int(child.get_meta("item_cost", DEFAULT_ITEM_COST))
		var fish_cost : int = int(child.get_meta("item_fish_cost", 0))
		var full_cost : int = int(child.get_meta("item_full_cost", cost))
		var full_fish : int = int(child.get_meta("item_full_fish_cost", fish_cost))
		var on_sale : bool = full_cost != cost or full_fish != fish_cost
		# Each currency coloured on its own: the $ pill by cash, the Fish Coin pill by
		# Fish Coins (a fish_coins shop draws them as two pills; elsewhere fish_cost is 0
		# and the cash state is the whole story).
		var state : int
		var fish_state : int
		if child.get_meta("is_owned", false):
			state = ShopChrome.OWNED
			fish_state = ShopChrome.OWNED
		else:
			state = _price_state(player_cash >= cost, full_cost != cost)
			fish_state = _price_state(player_fish_coins >= fish_cost, full_fish != fish_cost)
		# The struck-out full price sits above a discounted rod, like the weighted packs.
		var old_cost : int = full_cost if on_sale and state != ShopChrome.OWNED else 0
		var old_fish : int = full_fish if on_sale and state != ShopChrome.OWNED else 0
		var pills_top := ShopChrome.add_price_pill(pill_layer, child.get_global_rect(), state,
				cost, old_cost, fish_cost, old_fish, fish_state)
		# Rods and permits carry their name over the art, above the pills.
		if bool(child.get_meta("show_name", false)):
			ShopChrome.add_name_label(pill_layer, child.get_global_rect(), pills_top,
					String(child.get_meta("item_label", "")))


## One currency's pill state: red when it is not covered, gold when it is on sale.
func _price_state(covered: bool, on_sale: bool) -> int:
	if not covered:
		return ShopChrome.UNAFFORDABLE
	return ShopChrome.DISCOUNTED if on_sale else ShopChrome.AFFORDABLE


## Cash AND Fish Coins both covered. fish_cost is always 0 outside a fish_coins shop.
func _can_afford(cost: int, fish_cost: int) -> bool:
	return player_cash >= cost and player_fish_coins >= fish_cost


# ─── Click / selection ───────────────────────────────────────────────────────

func _on_item_clicked(event: InputEvent, cell: Control) -> void:
	if _in_purchase_seq:
		return
	# UIInput.is_click() rather than a raw button test — a mouse wheel notch is also an
	# InputEventMouseButton and would otherwise register as a click.
	if not UIInput.is_click(event):
		return

	if selected_cell and selected_cell != cell:
		_deselect_item(selected_cell)

	if selected_cell == cell:
		_deselect_item(cell)
		selected_cell = null
		_update_buy_button()
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		return

	_select_item(cell)
	_update_buy_button()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)


## Selection is the pulse tween alone. There are deliberately NO sparkle particles here:
## the glitter is reserved for the holo-rare and coin shops, where the shine is the point.
func _select_item(cell: Control) -> void:
	selected_cell = cell
	_apply_selected_animation(cell)


func _deselect_item(cell: Control) -> void:
	if _active_tween:
		_active_tween.kill()
		_active_tween = null
	if is_instance_valid(cell):
		Spin3D.clear(_art_rect(cell))   # 3D (2026-11-30): the old pick stops spinning
	if is_instance_valid(cell) and not cell.get_meta("is_owned", false):
		var art := _art_rect(cell)
		if art != null:
			art.self_modulate = UNSELECTED_DIM
		cell.scale        = Vector2(1.0, 1.0)
		cell.pivot_offset = cell.size / 2.0


func _apply_selected_animation(cell: Control) -> void:
	if _active_tween:
		_active_tween.kill()
	cell.pivot_offset = cell.size / 2.0
	var art := _art_rect(cell)
	if art == null:
		return
	art.self_modulate = Color.WHITE
	# 3D COINS/COSTUMES (user, 2026-11-30): a picked coin or costume spins slowly on the spot
	# (Spin3D) instead of growing and shrinking, as in the Coin Case / Costume screen. The
	# glow pulses on the overlay (the art's self_modulate is what hides its flat drawing).
	var kind := String(cell.get_meta("item_kind", shop_kind))
	if (kind == KIND_COIN or kind == KIND_COSTUME or kind == KIND_EVO_ITEM or kind == KIND_FOOD) and art.texture != null:
		var spin := Spin3D.overlay_on(art, art.texture,
				load(REVEAL_COIN_BACK) as Texture2D if kind == KIND_COIN else null,
				"average" if kind == KIND_COIN else "darken")
		spin.spin_speed = REVEAL_SPIN_SPEED
		cell.scale = Vector2.ONE
		var glow := create_tween()
		glow.set_loops()
		_active_tween = glow
		glow.tween_property(spin, "modulate", Color.WHITE * 1.1, 0.2)
		glow.tween_property(spin, "modulate", Color.WHITE * 1.0, 0.2)
		return
	var tween := create_tween()
	tween.set_loops()
	_active_tween = tween
	# The brightness pulse runs on the ART's self_modulate so it cannot reach the price pill;
	# the scale pulse stays on the wrapper on purpose, so the pill grows with its item.
	tween.tween_property(art, "self_modulate", Color.WHITE * 1.1, 0.2)
	tween.parallel().tween_property(cell, "scale", Vector2(SELECT_PULSE, SELECT_PULSE), 0.2)
	tween.tween_property(art, "self_modulate", Color.WHITE * 1.0, 0.2)
	tween.parallel().tween_property(cell, "scale", Vector2(1.0, 1.0), 0.2)


# ─── Buy button ──────────────────────────────────────────────────────────────

func _update_buy_button() -> void:
	var can_buy := false
	if selected_cell != null and is_instance_valid(selected_cell):
		var is_owned : bool = selected_cell.get_meta("is_owned", true)
		var cost     : int  = int(selected_cell.get_meta("item_cost", DEFAULT_ITEM_COST))
		var fish_cost : int = int(selected_cell.get_meta("item_fish_cost", 0))
		can_buy = not is_owned and _can_afford(cost, fish_cost)
	buy_btn.disabled = not can_buy
	UIKit.style_button(buy_btn, "good" if can_buy else "primary")


# ─── Purchase ────────────────────────────────────────────────────────────────

func _on_buy_pressed() -> void:
	if selected_cell == null or not is_instance_valid(selected_cell):
		return
	var item_name : String = String(selected_cell.get_meta("item_name", ""))
	var cost      : int    = int(selected_cell.get_meta("item_cost", DEFAULT_ITEM_COST))
	var fish_cost : int    = int(selected_cell.get_meta("item_fish_cost", 0))
	var kind      : String = String(selected_cell.get_meta("item_kind", shop_kind))
	if item_name == "" or not _can_afford(cost, fish_cost):
		return

	player_cash -= cost
	GameState.add_cash(-cost)
	if fish_cost > 0:
		player_fish_coins -= fish_cost
		if uses_league_points:
			GameState.league_spend(fish_cost)
		else:
			GameState.add_fish_coins(-fish_cost)
	if kind == KIND_PACK:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
		_open_bought_pack(item_name)
		return
	# Each kind banks into its own collection; GameState is the only place that knows how
	# each one is stored (costumes lower-cased with .png, coins with .png, the rest bare).
	match kind:
		KIND_COSTUME: GameState.add_costume_to_collection(item_name)
		KIND_COIN:    GameState.add_coin_to_collection(item_name)
		KIND_EVO_ITEM: GameState.add_evo_item(item_name)
		KIND_FOOD:    GameState.add_food(item_name, 1)
		KIND_ITEM:
			if bool(selected_cell.get_meta("is_rod", false)):
				FishingRods.grant(item_name)   # and every worse rod with it
			else:
				GameState.add_item_to_collection(item_name)
		_:
			GameState.add_sleeve_to_collection(item_name)
			_owned_items[item_name] = true
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)

	_show_purchase_display(item_name, kind, String(selected_cell.get_meta("item_label", item_name)))


## A bought pack opens straight away (PackOpeningManager, as the Card Mart does), then the
## shelf comes back with the wallets and pills updated. The pack cell stays on sale.
func _open_bought_pack(art: String) -> void:
	_in_purchase_seq    = true
	buy_btn.disabled    = true
	cancel_btn.disabled = true
	if selected_cell != null and is_instance_valid(selected_cell):
		_deselect_item(selected_cell)
	selected_cell = null
	PackOpeningManager.open_packs([art])
	await PackOpeningManager.all_packs_opened
	if not is_inside_tree():
		return
	ShopChrome.set_wallet_cash(wallet_chip, player_cash)
	ShopChrome.set_wallet_cash(fish_coin_chip, player_fish_coins)
	_refresh_pills()
	cancel_btn.disabled = false
	_in_purchase_seq    = false
	_update_buy_button()


## The reveal. Same overlay furniture as the Coin Shop's, but the item fades up from black
## instead of flipping — neither a card back nor a costume has a back to flip from.
func _show_purchase_display(item_name: String, kind: String, display_name: String) -> void:
	_in_purchase_seq = true
	buy_btn.disabled    = true
	cancel_btn.disabled = true

	var item_tex := _load_item_texture_full(item_name, kind)

	# Full-screen overlay layer above everything
	var overlay_layer := CanvasLayer.new()
	overlay_layer.layer = 10
	add_child(overlay_layer)

	# Dim background
	var dim := ColorRect.new()
	dim.color         = Color(0, 0, 0, 0.8)
	dim.anchor_right  = 1.0
	dim.anchor_bottom = 1.0
	dim.mouse_filter  = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(dim)

	# Item aspect-fitted into the reveal box and centred on screen
	var vp_size : Vector2 = get_viewport_rect().size
	var disp_size := REVEAL_SIZE
	if item_tex != null:
		var t_size := item_tex.get_size()
		if t_size.x > 0.0 and t_size.y > 0.0:
			var s : float = minf(REVEAL_SIZE.x / t_size.x, REVEAL_SIZE.y / t_size.y)
			if (kind == KIND_EVO_ITEM or kind == KIND_FOOD) and s >= 1.0:
				s = floorf(s)   # pixel art: whole-number enlargement
			disp_size = Vector2(t_size.x * s, t_size.y * s)

	# Centre the art inside the full REVEAL_SIZE box rather than on its own size, so a
	# square costume sits where a portrait sleeve does and the caption never jumps up.
	var item_pos := Vector2(
		vp_size.x / 2.0 - disp_size.x / 2.0,
		vp_size.y / 2.0 - REVEAL_SIZE.y / 2.0 - 80.0 + (REVEAL_SIZE.y - disp_size.y) / 2.0
	)
	var caption_y : float = vp_size.y / 2.0 + REVEAL_SIZE.y / 2.0 - 80.0 + 20.0

	var item_rect := TextureRect.new()
	item_rect.texture             = item_tex
	item_rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
	item_rect.stretch_mode        = TextureRect.STRETCH_SCALE
	item_rect.custom_minimum_size = disp_size
	item_rect.size                = disp_size
	item_rect.position            = item_pos
	item_rect.pivot_offset        = disp_size / 2.0
	item_rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
	if kind == KIND_EVO_ITEM or kind == KIND_FOOD:
		item_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay_layer.add_child(item_rect)

	# Text label below the item
	var label := Label.new()
	label.text                 = _purchase_caption(display_name, kind)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position             = Vector2((vp_size.x - 1600.0) / 2.0, caption_y)
	label.size                 = Vector2(1600.0, 80.0)
	label.add_theme_font_size_override("font_size", 50)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.modulate             = Color(1, 1, 1, 0)   # fades up with the item
	overlay_layer.add_child(label)

	# OK button — hidden until the fade finishes
	var ok_btn := Button.new()
	ok_btn.text     = "OK"
	ok_btn.size     = Vector2(400.0, 60.0)
	ok_btn.position = Vector2(vp_size.x / 2.0 - 200.0, label.position.y + 90.0)
	ok_btn.visible  = false
	UIKit.style_button(ok_btn, "good")
	overlay_layer.add_child(ok_btn)

	await _play_fadein(item_rect, label, kind)
	ok_btn.visible = true
	_reveal_ok_btn = ok_btn   # _input() presses this from the keyboard

	# Wait for the player to dismiss
	await ok_btn.pressed
	_reveal_ok_btn = null
	overlay_layer.queue_free()

	# Stamp the purchased item as owned in the grid
	var purchased_cell := selected_cell
	if purchased_cell != null and is_instance_valid(purchased_cell):
		if _active_tween:
			_active_tween.kill()
			_active_tween = null
		if String(purchased_cell.get_meta("item_kind", shop_kind)) in [KIND_EVO_ITEM, KIND_FOOD]:
			_deselect_item(purchased_cell)   # consumable: stays on sale
		else:
			_mark_cell_owned(purchased_cell)

	selected_cell = null
	ShopChrome.set_wallet_cash(wallet_chip, player_cash)
	ShopChrome.set_wallet_cash(fish_coin_chip, player_fish_coins)
	# Every pill, not just the one bought: the item just purchased flips to grey OWNED and
	# anything the remaining balance no longer covers flips green -> red. A rod changes
	# other CELLS too (worse rods owned, better ones discounted), so a paged shop rebuilds
	# the whole page instead.
	if _pages.size() > 1:
		_show_page(_page_index)
	else:
		_refresh_pills()
	cancel_btn.disabled    = false
	_in_purchase_seq       = false
	_update_buy_button()


## Costume-style reveal, from MapManager._play_costume_fadein: black up to full colour over
## the dim overlay. Duration runs through GameState.item_time so the Options screen's
## item-animation speed applies here too.
##
## The overworld version holds fully black for half a second before starting, which on a
## black dim overlay is just half a second of nothing — the item is invisible until the
## fade begins. Dropped here: the tween starts on the same frame the rect is spawned.
func _play_fadein(rect: TextureRect, label: Label, kind: String = "") -> void:
	if rect == null or not is_instance_valid(rect):
		return
	# 3D COINS/COSTUMES (user, 2026-11-30): match the gift/reward screens. A coin flips as a
	# solid coin from its back; a costume fades up from black while spinning as a thin cut-out.
	if kind == KIND_COIN and rect.texture != null:
		label.modulate = Color(1, 1, 1, 0)
		var spin := Spin3D.overlay_on(rect, rect.texture, load(REVEAL_COIN_BACK) as Texture2D)
		spin.angle = PI
		var flip := create_tween()
		spin.turn_to(flip, 9, true, GameState.item_time(1.48)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		if is_instance_valid(label):
			flip.parallel().tween_property(label, "modulate", Color(1, 1, 1, 1), GameState.item_time(REVEAL_FADE))
		await flip.finished
		if is_instance_valid(spin):
			spin.spin_speed = REVEAL_SLOW_SPIN   # lands face up, then turns sloooowly
		return
	if (kind == KIND_COSTUME or kind == KIND_EVO_ITEM or kind == KIND_FOOD) and rect.texture != null:
		Spin3D.overlay_on(rect, rect.texture, null, "darken").spin_speed = REVEAL_SPIN_SPEED
	rect.modulate  = Color(0, 0, 0, 1)   # fully black, opaque
	label.modulate = Color(1, 1, 1, 0)

	var fade := GameState.item_time(REVEAL_FADE)
	var tween := create_tween()
	tween.tween_property(rect, "modulate", Color(1, 1, 1, 1), fade)
	if is_instance_valid(label):
		tween.parallel().tween_property(label, "modulate", Color(1, 1, 1, 1), fade)
	await tween.finished


func _purchase_caption(label: String, kind: String) -> String:
	match kind:
		KIND_COSTUME: return "You got the " + _format_item_name(label) + " Costume"
		KIND_COIN:    return "You got the " + _format_item_name(label) + " Coin"
		KIND_ITEM:    return "You got the " + _format_item_name(label)
		KIND_EVO_ITEM: return "You got " + EvoItems.phrase(label)
		KIND_FOOD:    return "You got 1 " + label
	return "You got the " + _format_item_name(label) + " Sleeve"


## Basename -> readable name. Same rule as MapManager._format_sleeve_name: swap
## underscores for spaces and keep the file's own capitalisation, so the name reads as it
## does in the sleeve/costume menu ("Oricorio_Pink" -> "Oricorio Pink").
func _format_item_name(raw: String) -> String:
	return raw.get_basename().replace("_", " ").strip_edges()


# ─── Cancel / Escape ─────────────────────────────────────────────────────────

func _on_cancel_pressed() -> void:
	if _in_purchase_seq:
		return
	SoundManagerScript.stop_bgm()
	var target : String = GameState.menu_return_scene_path if GameState.has_menu_return_state \
		else GYM_PLAZA
	MenuTransition.return_to_scene(target)   # un-zooms back into the map


## The second-currency icon is a ShopChrome static: put the Fish Coin back for the next shop.
func _exit_tree() -> void:
	ShopChrome.token_icon = ShopChrome.FISH_COIN_ICON


func _input(event: InputEvent) -> void:
	# The reveal takes the same keyboard handling as the Coin Shop's: Space / Enter /
	# Escape press OK. Consumed so the press cannot also fire ui_accept on a focused button.
	if _reveal_ok_btn != null and is_instance_valid(_reveal_ok_btn):
		if UIInput.is_advance(event):
			get_viewport().set_input_as_handled()
			_reveal_ok_btn.pressed.emit()
		return
	if _in_purchase_seq:
		return
	# Controller audit 2026-11-20: PgUp / PgDn and pad LT / RT turn the page (Rods / Bait / ...) like the
	# deck builder's sets, without hunting for the < > buttons.
	var page_dir := UIInput.page_step(event)
	if page_dir != 0:
		if _pages.size() > 1:
			get_viewport().set_input_as_handled()
			_step_page(page_dir)
		return
	if UIInput.is_cancel(event):
		_on_cancel_pressed()

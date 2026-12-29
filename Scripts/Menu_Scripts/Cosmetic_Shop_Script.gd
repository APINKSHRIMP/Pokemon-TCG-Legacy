extends Control

# ============================================================
# COSMETIC SHOP — SLEEVE, COSTUME, FOOD AND BED SELLERS AND GENERAL STORES
# ============================================================
# One screen for every NPC who sells a cosmetic.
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
# cell, and which GameState collection the purchase is banked into.
#
# An "item" is anything that is not a card, a coin or a cosmetic — the fishing rods are
# the first of them.
#
# PAGES (the Fish Shop). Rows on a fish_coins shop may also carry: "rod": true a fishing rod --
# owned once it or any BETTER rod is owned, priced with the best owned rod's discount
# (FishingRods), and buying it also banks every worse rod "not_for_sale": true shown greyed as
# OWNED and never sold (the Celeste Harbour permit Olly hands over in the opening scene, so the
# page says permits exist) and a row whose item a keeper has not yet announced
# (FishShopDialogue.UNLOCKS) is hidden until they have.
#
# CART. A block or page with "cart": true (the food shops and FISH's bait, foods only) is bought like a deck is
# built: left click adds one, right click takes one out, across every page. Buying one thing goes
# straight through; more opens Cart_Review first, and Cancel there comes back with the cart intact.
# On a shop's other pages Buy takes the picked item, or the cart when nothing is picked.
#
# Holding Shift over a food or a bed shows its description: a hint at which Pokémon like it. An evolution item
# says what it works on.
#
# A page or block with "show_names": true writes each row's name over its art.
#
# LEAGUE POINTS SHOPS.
#
# PACKS.
#
# A page with "set": "<set id>" stays hidden until that set's packs are unlocked, one with
# "flag": "<story flag>" until that flag is set.
#
# There is deliberately NO sold-out gate. A seller's shelf is finite and never restocks,
# so once the player owns the lot the shop simply opens with everything stamped OWNED
# rather than being replaced by a "come back later" line that would never come true.
# ============================================================


# ─── Constants ───────────────────────────────────────────────────────────────

const INVENTORY_PATH  := "res://NPC_and_Opponent_Data/cosmetic_shop_inventory.json"
const SLEEVE_FOLDER   := "res://Image_Assets/Sleeves"
const COSTUME_FOLDER  := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const COIN_FOLDER     := "res://Image_Assets/Coins"
const ITEM_FOLDER     := "res://Image_Assets/Assorted_Extras"
const GYM_PLAZA       := "res://Scenes/Map_Scenes/Gym_Plaza.tscn"

const KIND_SLEEVE  := "sleeve"
const KIND_COSTUME := "costume"
const KIND_COIN    := "coin"
const KIND_ITEM    := "item"
const KIND_PACK    := "pack"
## Consumable and stackable, so never OWNED -- buy as many as you like.
const KIND_EVO_ITEM := "evo_item"
const EVO_ITEM_FOLDER := "res://Image_Assets/Evo_Items"
## Consumable like an evo item: never OWNED, buy as many as you like.
const KIND_FOOD := "food"
## Pokémon beds, banked as spare beds. PokemonHome.MAX_PER_BED of each.
const KIND_BED := "bed"
## Dolls for the player's house (Dolls), one of each.
const KIND_DOLL := "doll"
const CART_REVIEW := preload("res://Scripts/Menu_Scripts/Cart_Review.gd")
## A double click on Buy must not also confirm the review it opens.
const REVIEW_GRACE_MS := 400
## A boxed 60-card deck, named "<set id>_<Deck Name>" as its box art is (ThemeDecks). Its cards
## are banked and the deck is saved to the player's deck list; never OWNED.
const KIND_THEME_DECK := "theme_deck"
## Can be bought more than once, and drawn as spinning pixel art.
const STACKABLE_KINDS := [KIND_EVO_ITEM, KIND_FOOD, KIND_BED]
const BED_NAME_SUFFIX := " Pokemon Bed"
const PACK_FOLDER  := "res://Image_Assets/Packs"

## The placeholder rod art is 1x1.
const PLACEHOLDER_ART_SIZE := 8.0

## The real prices live in cosmetic_shop_inventory.json; keep this high enough that a
## malformed entry cannot quietly sell something at an out-of-date price.
const DEFAULT_ITEM_COST := 400

## Both are applied with self_modulate on the art rect so the price pill, a sibling under the
## same wrapper, keeps its own colour.
const OWNED_DIM      := Color(0.45, 0.45, 0.45)
const UNSELECTED_DIM := Color(0.8, 0.8, 0.8)

## The box the grid is laid out inside, in screen pixels.
const GRID_AREA_POS  := Vector2(160.0, 140.0)
const GRID_AREA_SIZE := Vector2(1600.0, 780.0)
## With pages, the stepper takes the band under the header, so the grid starts lower.
const PAGED_GRID_AREA_POS  := Vector2(160.0, 200.0)
const PAGED_GRID_AREA_SIZE := Vector2(1600.0, 720.0)

const STEPPER_ARROW_W := 78.0
const STEPPER_NAME_W  := 520.0
const STEPPER_GAP     := 24
const STEPPER_Y       := 112.0
const STEPPER_H       := 62.0

## Cells are sized to fit GRID_AREA_SIZE, so a seller stocking more items gets smaller
## cells rather than an overflowing grid.
const MAX_COLUMNS  := 4
const CELL_SEP     := 60

## ASPECT is width/height; MAX_CELL_H caps the cell so a small stock list never upscales
## the source past its native size. sleeve: the card-back box (432 x 594). costume: the battle sprites are square, and are drawn at their native 160px
const SLEEVE_ASPECT   := 432.0 / 594.0
const SLEEVE_MAX_CELL := 412.0
## Everything that is not a sleeve is drawn in a square cell and aspect-fitted inside it,
## so a mixed shelf of costumes, coins and items lines up.
const COSTUME_ASPECT  := 1.0
const COSTUME_MAX_CELL := 320.0

## A costume shares the sleeve's box: the aspect-fit below letterboxes a square sprite
## inside it, exactly as the overworld gift reveal does.
const REVEAL_SIZE      := Vector2(432.0, 594.0)
const REVEAL_FADE      := 1.0   # seconds to fade from black to full colour
const REVEAL_SPIN_SPEED := 0.8
const REVEAL_COIN_BACK  := "res://Image_Assets/Coins/Back Basic.webp"

## Raised from 1.02, which on a 400px sleeve was a 4px swell nobody could see. 1.10
## grows a full-size cell by ~20px a side, still inside the 60px CELL_SEP so
## neighbours do not touch.
const SELECT_PULSE     := 1.10
const BOX_NODE         := "ThemeDeckBox"
const BOX_VIEW         := 1.45


# ─── State ───────────────────────────────────────────────────────────────────

var inventory       : Array = []
var shop_kind       : String = KIND_SLEEVE
var shop_title      : String = "Sleeve Shop"
var _show_names     : bool = false
var shop_columns    : int = 0        # 0 = let the grid pick; set from the block's "columns"
var player_cash     : int = 0
## Fish Coins: only a block with "fish_coins": true shows them or charges them (the Fish
## Shop).
var uses_fish_coins : bool = false
## League Points: a block with "league_points": true.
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
## item name -> {"count", "cost", "label", "kind"}, in the order they were added.
## Any page sells by the cart / the page on show does.
var _uses_cart      : bool = false
var _page_cart      : bool = false
var _cart           : Dictionary = {}
var _review         : Control = null
var _review_open_ms : int = 0
var _empty_btn      : Button = null
var _cart_chip_holder : Control = null
var _page_stepper   : Control = null
var _zoom           : HoldZoomPreview = null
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

## The top-right cash pill, built at runtime by ShopChrome.
var wallet_chip : Control = null
## The Fish Coin chip left of the cash one -- null in every shop but a fish_coins block.
var fish_coin_chip : Control = null

## The flat layer every price pill is drawn on.
var pill_layer  : Control = null
## What the picked evolution item does, under the shelf.
var _note       : Label = null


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
	ShopChrome.token_icon = League.icon_path() if uses_league_points else ShopChrome.FISH_COIN_ICON
	if uses_fish_coins or uses_league_points:
		fish_coin_chip = ShopChrome.add_fish_coin_chip(self, player_fish_coins, wallet_chip)
	pill_layer  = ShopChrome.add_pill_layer(self)

	buy_btn.disabled = true
	buy_btn.pressed.connect(_on_buy_pressed)
	cancel_btn.pressed.connect(_on_cancel_pressed)
	_zoom = HoldZoomPreview.for_info(self, "item_name", _zoom_info)

	await get_tree().process_frame
	_build_item_grid()
	_first_cart_help()


## Swaps the old bordered chrome for the Spectrum Night bars and moves this
## screen's controls into them.
func _build_chrome() -> void:
	var bars := UIKit.convert_legacy_screen(self, "")
	# The title names the seller and is written at runtime, so the existing Label
	# moves into the header rather than being replaced.
	UIKit.adopt_label(header_label, bars["header"].centre)

	# Cancel first: the footer slot is an HBox, so insertion order is left-to-right.
	UIKit.adopt_button(cancel_btn, bars["footer"].centre, "negative")
	UIKit.adopt_button(buy_btn, bars["footer"].centre, "primary")

	_note = Label.new()
	UIKit.set_label(_note, "body", "", "field_fg", NOTE_FONT)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.position = Vector2(60.0, UIKit.CONTENT_TOP + UIKit.content_h() - NOTE_H)
	_note.size = Vector2(UIKit.screen_w() - 120.0, NOTE_H)
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)

	if _pages.size() > 1:
		_build_page_stepper()
	if _uses_cart:
		_cart_chip_holder = bars["header"].left
		_empty_btn = Button.new()
		_empty_btn.text = "Empty cart"
		_empty_btn.disabled = true
		_empty_btn.pressed.connect(_on_empty_cart_pressed)
		UIKit.adopt_button(_empty_btn, bars["footer"].left, "secondary")


## "<  Rods  >" under the header, as Pack_Purchase does for card sets.
func _build_page_stepper() -> void:
	var stepper := HBoxContainer.new()
	_page_stepper = stepper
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
	UIKit.adopt_button(_prev_btn, stepper, "neutral", false)
	UIKit.adopt_label(_page_label, stepper, "title", "field_fg")
	UIKit.adopt_button(_next_btn, stepper, "neutral", false)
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
	if _in_purchase_seq or _review != null:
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
	_first_cart_help()


# ─── Data loading ────────────────────────────────────────────────────────────

## Stock is chosen by GameState.current_shop_id, which the seller NPC sets on its way in
## (MapManager._open_cosmetic_shop).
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
	var block_cart := bool(block.get("cart", false))
	_pages = []
	if block.get("pages") is Array:
		for page in block["pages"]:
			if page is Dictionary and SecondPlayer.sells(String(page.get("kind", shop_kind))) and (not page.has("set") or GameState.is_set_unlocked(String(page["set"]))) \
					and (not page.has("flag") or GameState.has_flag(String(page["flag"]))):
				_pages.append(page)
	if _pages.is_empty():
		_pages.append({"title": "", "kind": shop_kind, "columns": shop_columns,
				"show_names": block.get("show_names", false), "items": block.get("items", [])})
	for page in _pages:
		page["cart"] = bool(page.get("cart", block_cart))
		_uses_cart = _uses_cart or page["cart"]
	_apply_page(0)


## Makes page `index` the current stock: its rows (those on sale yet), kind and columns.
func _apply_page(index: int) -> void:
	_page_index = posmod(index, _pages.size())
	var page: Dictionary = _pages[_page_index]
	shop_kind    = String(page.get("kind", shop_kind))
	shop_columns = int(page.get("columns", 0))
	_show_names  = bool(page.get("show_names", false))
	_page_cart   = bool(page.get("cart", false))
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
		KIND_BED:     return "Pokémon Beds"
		KIND_DOLL:    return "Pokémon Dolls"
		KIND_THEME_DECK: return "Theme Decks"
	return "Sleeve Shop"


## A row's kind: its own if it states one, else the block's.
func _item_kind(entry: Dictionary) -> String:
	return String(entry.get("kind", shop_kind))


func _load_player_data() -> void:
	player_cash = GameState.get_cash()
	player_fish_coins = GameState.league_lp() if uses_league_points else GameState.get_fish_coins()
	# Costume filenames are stored lower-cased and with the .webp suffix; sleeves are stored
	# as bare basenames. _is_owned() does the per-kind lookup, so nothing is cached here for
	# costumes — GameState is already the single source of truth for both.
	for item_name in GameState.get_sleeves():
		_owned_items[String(item_name)] = true


## True when the player already has this item.
func _is_owned(item_name: String, kind: String) -> bool:
	match kind:
		KIND_COSTUME: return GameState.has_costume(item_name)
		KIND_COIN:    return GameState.has_coin(item_name)
		KIND_ITEM:    return GameState.has_item(item_name)
		KIND_PACK:    return false   # consumable: always on sale
		KIND_EVO_ITEM: return false  # consumable: always on sale
		KIND_FOOD:    return false   # consumable: always on sale
		KIND_THEME_DECK: return false
		KIND_BED:     return PokemonHome.owned_beds(item_name) >= PokemonHome.MAX_PER_BED
		KIND_DOLL:    return Dolls.has(item_name)
	return _owned_items.has(item_name)


func _grid_area_pos() -> Vector2:
	return PAGED_GRID_AREA_POS if _pages.size() > 1 else GRID_AREA_POS


## The shelf area grows with the screen: the full extra width and height.
func _grid_area_size() -> Vector2:
	return (PAGED_GRID_AREA_SIZE if _pages.size() > 1 else GRID_AREA_SIZE) + UIKit.screen_extra()


# ─── Texture resolution ──────────────────────────────────────────────────────

func _load_item_texture(item_name: String, kind: String) -> Texture2D:
	if kind != KIND_SLEEVE:
		return _load_flat_texture(item_name, kind)

	var full_path : String = SLEEVE_FOLDER + "/" + item_name + ".webp"
	if ResourceLoader.exists(full_path):
		var full_tex := load(full_path) as Texture2D
		if full_tex != null:
			return full_tex
	push_warning("CosmeticShop: no texture found for sleeve " + item_name)
	return null


## Costumes, coins and items are all one file in one folder, at one size — the only
## difference is which folder.
func _load_flat_texture(item_name: String, kind: String) -> Texture2D:
	var folder := COSTUME_FOLDER
	match kind:
		KIND_COIN: folder = COIN_FOLDER
		KIND_ITEM: folder = ITEM_FOLDER
		KIND_PACK: folder = PACK_FOLDER
		KIND_EVO_ITEM: folder = EVO_ITEM_FOLDER
		KIND_THEME_DECK:
			var box_path := ThemeDeckBox3D.art_path(ThemeDecks.set_of(item_name), ThemeDecks.deck_of(item_name))
			return load(box_path) as Texture2D if box_path != "" else null
		KIND_FOOD:
			var food_path := FollowingPokemon.food_art_path(item_name)
			return load(food_path) as Texture2D if food_path != "" else null
		KIND_DOLL:
			return Dolls.texture(item_name)
		KIND_BED:
			var bed_path := PokemonHome.bed_icon_path(item_name)
			return load(bed_path) as Texture2D if bed_path != "" else null
	var path := AssetLookup.resolve(folder, item_name, ".webp" if kind in [KIND_COIN, KIND_COSTUME, KIND_PACK] else ".png")
	if path != "" and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			return tex
	push_warning("CosmeticShop: no texture found for %s '%s' in %s" % [kind, item_name, folder])
	return null


# ─── Grid building ───────────────────────────────────────────────────────────

## One shared 1x1 transparent texture, for a row whose art is missing.
static var _blank_tex: ImageTexture = null
func _blank_texture() -> Texture2D:
	if _blank_tex == null:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		_blank_tex = ImageTexture.create_from_image(img)
	return _blank_tex


## Cells are sized from the stock count rather than fixed, so a seller with three items
## gets big ones and a seller with ten still fits inside GRID_AREA_SIZE.
func _build_item_grid() -> void:
	var count := inventory.size()
	if count == 0:
		return

	var columns : int = shop_columns if shop_columns > 0 else MAX_COLUMNS
	columns = min(count, columns)
	var rows    : int = int(ceil(float(count) / float(columns)))
	grid.columns = columns

	# One cell shape for the whole shelf, from the BLOCK's kind: a mixed shop is square and
	# each row's art is aspect-fitted inside it.
	var portrait : bool = shop_kind in [KIND_SLEEVE, KIND_THEME_DECK]
	var aspect   : float = SLEEVE_ASPECT if portrait else COSTUME_ASPECT
	var max_cell : float = SLEEVE_MAX_CELL if portrait else COSTUME_MAX_CELL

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
		if kind == KIND_THEME_DECK:
			label = ThemeDecks.deck_of(item_name)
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
		# and a clipping wrapper would slice it in half.
		wrapper.clip_contents       = false
		wrapper.set_meta("item_name",  item_name)
		wrapper.set_meta("item_cost",  cost)
		wrapper.set_meta("item_fish_cost", fish_cost)
		wrapper.set_meta("item_full_cost", full_cost)
		wrapper.set_meta("item_full_fish_cost", full_fish_cost)
		wrapper.set_meta("is_rod", is_rod)
		# Name over the art: rods, permits (FishingRods knows both) and "show_names" pages.
		wrapper.set_meta("show_name", _show_names or is_rod or FishingRods.PERMIT_LABELS.has(item_name))
		wrapper.set_meta("is_owned",   is_owned)
		wrapper.set_meta("item_kind",  kind)
		wrapper.set_meta("item_label", label)

		var tex_size := tex.get_size()
		var s : float = minf(cell_size.x / tex_size.x, cell_size.y / tex_size.y)
		# Item art (rods, permits) is pixel art: snap an enlargement to a whole number so
		# every pixel stays the same size.
		if (kind == KIND_ITEM or kind in STACKABLE_KINDS) and s >= 1.0 and not is_stand_in:
			s = floorf(s)
		var disp_size := Vector2(tex_size.x * s, tex_size.y * s)

		var rect := TextureRect.new()
		rect.texture             = tex
		rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode        = TextureRect.STRETCH_SCALE
		if kind in STACKABLE_KINDS or kind == KIND_DOLL:
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.custom_minimum_size = disp_size
		rect.size                = disp_size
		rect.position            = (cell_size - disp_size) / 2.0
		rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
		wrapper.add_child(rect)

		# Stand-in art: the name goes in the cell so the shelf reads while the sprite is
		# still to be drawn.
		if is_stand_in and not bool(wrapper.get_meta("show_name")):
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
			if _page_cart:
				wrapper.gui_input.connect(_on_cart_item_input.bind(wrapper))
				UIKit.make_nav_tile(wrapper, true, true)   # A / Space adds one, X / Delete takes one out
				UIKit.mark_touch_secondary(wrapper)        # two-finger tap takes one out
			else:
				wrapper.gui_input.connect(_on_item_clicked.bind(wrapper))
				UIKit.make_nav_tile(wrapper)   # D-pad / arrows land on it, A / Space picks it

		grid.add_child(wrapper)
		UIKit.add_drop_shadow(rect)
		if _cart.has(item_name):
			_show_in_cart(wrapper, true)

	# Re-centre the block inside the grid area.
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


## Knocks the item back and lets its pill carry the OWNED message.
func _mark_cell_owned(wrapper: Control) -> void:
	Spin3D.clear(_art_rect(wrapper))   # back to flat before the OWNED dim
	wrapper.set_meta("is_owned", true)
	wrapper.modulate     = Color(1, 1, 1, 1)
	wrapper.scale        = Vector2(1.0, 1.0)
	if String(wrapper.get_meta("item_kind", "")) == KIND_BED:
		UIKit.make_nav_tile(wrapper)   # its description can still be read
	else:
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


## Rebuilds the whole set of pills.
##
## Deferred a frame so the GridContainer has actually placed its children; each pill anchors to
## its cell's global rect.
func _refresh_pills() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# Lay the grid out NOW.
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
			state = _price_state(player_cash - _cart_total() >= cost, full_cost != cost)
			fish_state = _price_state(player_fish_coins >= fish_cost, full_fish != fish_cost)
		# The struck-out full price sits above a discounted rod, like the weighted packs.
		var old_cost : int = full_cost if on_sale and state != ShopChrome.OWNED else 0
		var old_fish : int = full_fish if on_sale and state != ShopChrome.OWNED else 0
		var pills_top := ShopChrome.add_price_pill(pill_layer, child.get_global_rect(), state,
				cost, old_cost, fish_cost, old_fish, fish_state)
		child.set_meta(UIKit.RING_UNDER_META, pill_layer)
		var count_text := _count_text(child)
		if count_text != "":
			ShopChrome.add_count_pill(pill_layer, child.get_global_rect(), count_text, true)
		# The name over the art, above the pills.
		if bool(child.get_meta("show_name", false)):
			ShopChrome.add_name_label(pill_layer, child.get_global_rect(), pills_top,
					String(child.get_meta("item_label", "")).trim_suffix(BED_NAME_SUFFIX))


## The corner pill: "x2" for what is in the cart, "1 / 3" for a bed the player has some of.
func _count_text(cell: Control) -> String:
	var item_name := String(cell.get_meta("item_name", ""))
	if _cart.has(item_name):
		return "x%d" % int(_cart[item_name]["count"])
	if String(cell.get_meta("item_kind", "")) == KIND_BED:
		var owned := PokemonHome.owned_beds(item_name)
		if owned > 0:
			return "%d / %d" % [owned, PokemonHome.MAX_PER_BED]
	return ""


## One currency's pill state: red when it is not covered, gold when it is on sale.
func _price_state(covered: bool, on_sale: bool) -> int:
	if not covered:
		return ShopChrome.UNAFFORDABLE
	return ShopChrome.DISCOUNTED if on_sale else ShopChrome.AFFORDABLE


## Cash AND Fish Coins both covered. fish_cost is always 0 outside a fish_coins shop.
func _can_afford(cost: int, fish_cost: int) -> bool:
	return player_cash - _cart_total() >= cost and player_fish_coins >= fish_cost


# ─── Click / selection ───────────────────────────────────────────────────────

func _on_item_clicked(event: InputEvent, cell: Control) -> void:
	if _in_purchase_seq or cell.get_meta("is_owned", false):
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


## Selection is the pulse tween alone.
func _select_item(cell: Control) -> void:
	selected_cell = cell
	_apply_selected_animation(cell)


func _deselect_item(cell: Control) -> void:
	if _active_tween:
		_active_tween.kill()
		_active_tween = null
	if is_instance_valid(cell):
		Spin3D.clear(_art_rect(cell))
	if is_instance_valid(cell) and not cell.get_meta("is_owned", false):
		var art := _art_rect(cell)
		if art != null:
			_clear_box(art)
			art.self_modulate = UNSELECTED_DIM
		cell.scale        = Vector2(1.0, 1.0)
		cell.pivot_offset = cell.size / 2.0


## The deck's box, turning, in place of its flat front.
func _show_box(art: TextureRect, item_name: String) -> void:
	var box := ThemeDeckBox3D.new()
	box.name = BOX_NODE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The box is drawn smaller than its view so the turning corners stay inside it.
	box.size = art.size.y * Vector2.ONE * BOX_VIEW
	box.position = (art.size - box.size) / 2.0
	art.add_child(box)
	_set_flat_shadow(art, false)
	art.self_modulate = Color(1, 1, 1, 0)
	box.show_deck(ThemeDecks.set_of(item_name), ThemeDecks.deck_of(item_name))


func _clear_box(art: TextureRect) -> void:
	var box := art.get_node_or_null(NodePath(BOX_NODE)) if art != null else null
	if box != null:
		box.free()
		_set_flat_shadow(art, true)


func _set_flat_shadow(art: TextureRect, on: bool) -> void:
	var shadow := art.get_node_or_null("drop_shadow") as Control
	if shadow != null:
		shadow.visible = on


func _apply_selected_animation(cell: Control) -> void:
	if _active_tween:
		_active_tween.kill()
	cell.pivot_offset = cell.size / 2.0
	var art := _art_rect(cell)
	if art == null:
		return
	art.self_modulate = Color.WHITE
	# The glow pulses on the overlay (the art's self_modulate is what hides its flat drawing).
	var kind := String(cell.get_meta("item_kind", shop_kind))
	if kind == KIND_THEME_DECK:
		_show_box(art, String(cell.get_meta("item_name", "")))
		return
	if (kind == KIND_COIN or kind == KIND_COSTUME or kind in STACKABLE_KINDS) and art.texture != null:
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


# ─── Description preview ──────────────────────────────────────────────────────

const INFO_ART_MAX := 560.0
const NOTE_FONT := 26
const NOTE_H := 56.0

## What holding Shift over `tile` shows; {} for anything there is nothing to say about.
func _zoom_info(tile: Control) -> Dictionary:
	var item_name := String(tile.get_meta("item_name"))
	var kind := String(tile.get_meta("item_kind", ""))
	var text := ""
	match kind:
		KIND_FOOD: text = FollowingPokemon.food_description(item_name)
		KIND_BED:  text = PokemonHome.bed_description(item_name)
		KIND_THEME_DECK: text = ThemeDecks.contents_text(item_name)
		KIND_EVO_ITEM: text = EvoItems.about(item_name)
		KIND_ITEM: text = FishingRods.about(item_name)
	if text == "":
		return {}
	if kind == KIND_THEME_DECK:
		return {"texture": _load_item_texture(item_name, kind), "max": Vector2.ONE * INFO_ART_MAX,
				"title": String(tile.get_meta("item_label", item_name)), "text": text}
	return {"texture": _load_item_texture(item_name, kind), "max": Vector2.ONE * INFO_ART_MAX,
			"filter": CanvasItem.TEXTURE_FILTER_NEAREST,
			"title": String(tile.get_meta("item_label", item_name)), "text": text}


# ─── Controls help ────────────────────────────────────────────────────────────

## DOCUMENTATION, NOT BINDINGS - change a binding and its line here by hand.
const HELP_TITLE := "Food Shop Controls"
const HELP_FLAG := "help_food_cart_seen"
const HELP_ROWS_KM := [
	["Left click", "Add one to your cart"],
	["Right click", "Take one out of your cart"],
	["Shift", "See who likes it (hold over an item)"],
	["PgUp|PgDn", "Previous / next page"],
	["Arrows", "Move the cursor"],
	["Space|Enter", "Add one (cursor)"],
	["X|Delete", "Take one out (cursor)"],
	["Q", "Jump to Buy"],
	["Esc|Backspace", "Back, close"],
	["Caps Lock", "Show / hide this help"],
]
const HELP_ROWS_PAD := [
	["lstick|dpad", "Move the cursor"],
	["a", "Add one to your cart"],
	["x", "Take one out of your cart"],
	["lb", "See who likes it (hold)"],
	["lt|rt", "Previous / next page"],
	["y", "Jump to Buy"],
	["b", "Back, close"],
	["l3", "Show / hide this help"],
]


## Opens on its own once ever, on the first page with a cart the player sees in any shop.
func _first_cart_help() -> void:
	if _page_cart:
		MenuHelp.first_time(self, HELP_FLAG, _open_help.bind(true))


func _open_help(first_time: bool = false) -> void:
	_zoom.close()
	MenuHelp.open_controls(self, HELP_TITLE, HELP_ROWS_KM, HELP_ROWS_PAD, first_time)


# ─── Cart ────────────────────────────────────────────────────────────────────

## Left click adds one (on release, as in the deck builder), right click takes one out.
func _on_cart_item_input(event: InputEvent, cell: Control) -> void:
	if _in_purchase_seq or _review != null or not (event is InputEventMouseButton):
		return
	var click := event as InputEventMouseButton
	if click.button_index == MOUSE_BUTTON_LEFT:
		if not click.pressed and Rect2(Vector2.ZERO, cell.size).has_point(click.position):
			_change_cart(cell, 1)
	elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		_change_cart(cell, -1)


## Refused when the cash left after the rest of the cart can't cover one more.
func _change_cart(cell: Control, step: int) -> void:
	var item_name := String(cell.get_meta("item_name", ""))
	var cost := int(cell.get_meta("item_cost", DEFAULT_ITEM_COST))
	var count := int(_cart[item_name]["count"]) if _cart.has(item_name) else 0
	if count + step < 0 or (step > 0 and player_cash - _cart_total() < cost):
		return
	count += step
	if count == 0:
		_cart.erase(item_name)
	elif _cart.has(item_name):
		_cart[item_name]["count"] = count
	else:
		_cart[item_name] = {"count": count, "cost": cost,
				"label": String(cell.get_meta("item_label", item_name)),
				"kind": String(cell.get_meta("item_kind", shop_kind))}
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select if step > 0
			else SoundManagerScript.SFX_minus_select)
	if count == 0 or (count == 1 and step > 0):
		_show_in_cart(cell, count > 0)
	_refresh_cart()


func _cart_total() -> int:
	var total := 0
	for item_name in _cart:
		total += int(_cart[item_name]["count"]) * int(_cart[item_name]["cost"])
	return total


func _cart_copies() -> int:
	var copies := 0
	for item_name in _cart:
		copies += int(_cart[item_name]["count"])
	return copies


## An item in the cart is lit up and turning.
func _show_in_cart(cell: Control, on: bool) -> void:
	var art := _art_rect(cell)
	if art == null:
		return
	Spin3D.clear(art)
	art.self_modulate = Color.WHITE if on else UNSELECTED_DIM
	if on:
		Spin3D.overlay_on(art, art.texture, null, "darken").spin_speed = REVEAL_SPIN_SPEED


## The header chip, the buttons and every pill, after the cart changed.
func _refresh_cart() -> void:
	var copies := _cart_copies()
	UIKit.set_count_chip(_cart_chip_holder, "" if copies == 0
			else "%d %s - $%d" % [copies, "item" if copies == 1 else "items", _cart_total()])
	_empty_btn.disabled = copies == 0
	_update_buy_button()
	_refresh_pills()


func _empty_cart() -> void:
	_cart.clear()
	if _page_cart:
		for cell in grid.get_children():
			_show_in_cart(cell, false)
	_refresh_cart()


func _on_empty_cart_pressed() -> void:
	if _in_purchase_seq or _review != null:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	_empty_cart()


## One thing in the cart is bought on the spot; more than one is shown on the review first.
func _on_cart_buy_pressed() -> void:
	if _cart.is_empty():
		return
	if _review != null:
		if Time.get_ticks_msec() - _review_open_ms >= REVIEW_GRACE_MS:
			_buy_cart()
			_close_review()
	elif _cart_copies() > 1:
		_open_review()
	else:
		var item_name := String(_cart.keys()[0])
		var row: Dictionary = _cart[item_name]
		_buy_cart()
		_show_purchase_display(item_name, String(row["kind"]), String(row["label"]))


## Takes the cash, banks everything in the cart and empties it.
func _buy_cart() -> void:
	var total := _cart_total()
	var foods := {}
	for item_name in _cart:
		foods[item_name] = int(_cart[item_name]["count"])
	player_cash -= total
	GameState.add_cash(-total)
	GameState.add_foods(foods)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	ShopChrome.set_wallet_cash(wallet_chip, player_cash)
	_empty_cart()


func _open_review() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	var rows: Array = []
	for item_name in _cart:
		var row: Dictionary = (_cart[item_name] as Dictionary).duplicate()
		row["name"] = item_name
		row["texture"] = _load_item_texture(item_name, String(row["kind"]))
		rows.append(row)
	_review = CART_REVIEW.new()
	add_child(_review)
	_review.show_cart(rows, player_cash)
	_review_open_ms = Time.get_ticks_msec()
	_set_shelf_visible(false)
	header_label.text = "Confirm purchase"


func _close_review() -> void:
	_review.queue_free()
	_review = null
	_set_shelf_visible(true)
	header_label.text = shop_title


func _set_shelf_visible(on: bool) -> void:
	grid.visible = on
	pill_layer.visible = on
	_empty_btn.visible = on
	if _page_stepper != null:
		_page_stepper.visible = on


# ─── Buy button ──────────────────────────────────────────────────────────────

func _update_buy_button() -> void:
	var can_buy := not _cart.is_empty()
	if selected_cell != null and is_instance_valid(selected_cell):
		var is_owned : bool = selected_cell.get_meta("is_owned", true)
		var cost     : int  = int(selected_cell.get_meta("item_cost", DEFAULT_ITEM_COST))
		var fish_cost : int = int(selected_cell.get_meta("item_fish_cost", 0))
		can_buy = not is_owned and _can_afford(cost, fish_cost)
	buy_btn.disabled = not can_buy
	UIKit.style_button(buy_btn, "good" if can_buy else "primary")
	_note.text = ""
	if is_instance_valid(selected_cell) and str(selected_cell.get_meta("item_kind", "")) == KIND_EVO_ITEM:
		_note.text = EvoItems.about(str(selected_cell.get_meta("item_name")))


# ─── Purchase ────────────────────────────────────────────────────────────────

func _on_buy_pressed() -> void:
	if _review != null or selected_cell == null or not is_instance_valid(selected_cell):
		_on_cart_buy_pressed()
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
	# each one is stored (costumes lower-cased with .webp, coins with .webp, the rest bare).
	match kind:
		KIND_COSTUME: GameState.add_costume_to_collection(item_name)
		KIND_COIN:    GameState.add_coin_to_collection(item_name)
		KIND_EVO_ITEM: GameState.add_evo_item(item_name)
		KIND_FOOD:    GameState.add_food(item_name, 1)
		KIND_BED:     PokemonHome.add_bed(item_name)
		KIND_DOLL:    Dolls.add(item_name)
		KIND_THEME_DECK: ThemeDecks.grant(item_name)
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
## shelf comes back with the wallets and pills updated.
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


## The reveal.
func _show_purchase_display(item_name: String, kind: String, display_name: String) -> void:
	_in_purchase_seq = true
	buy_btn.disabled    = true
	cancel_btn.disabled = true
	get_viewport().gui_release_focus()

	var item_tex := _load_item_texture(item_name, kind)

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
			if kind in STACKABLE_KINDS and s >= 1.0:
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
	item_rect.set_meta("item_name", item_name)
	item_rect.mouse_filter        = Control.MOUSE_FILTER_IGNORE
	if kind in STACKABLE_KINDS or kind == KIND_DOLL:
		item_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay_layer.add_child(item_rect)

	# Text label below the item
	var label := Label.new()
	label.text                 = _purchase_caption(item_name, display_name, kind)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position             = Vector2((vp_size.x - 1600.0) / 2.0, caption_y)
	label.size                 = Vector2(1600.0, 80.0)
	ShopChrome.style_caption(label)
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
	ShopChrome.show_ok(ok_btn)
	_reveal_ok_btn = ok_btn   # _input() presses this from the keyboard

	# Wait for the player to dismiss
	await ok_btn.pressed
	_reveal_ok_btn = null
	overlay_layer.queue_free()

	# Stamp the purchased item as owned in the grid
	var purchased_cell := selected_cell
	var bought_at := purchased_cell.get_index() if is_instance_valid(purchased_cell) else -1
	if purchased_cell != null and is_instance_valid(purchased_cell):
		if _active_tween:
			_active_tween.kill()
			_active_tween = null
		if _is_owned(item_name, kind):
			_mark_cell_owned(purchased_cell)
		else:
			_deselect_item(purchased_cell)   # stays on sale

	selected_cell = null
	ShopChrome.set_wallet_cash(wallet_chip, player_cash)
	ShopChrome.set_wallet_cash(fish_coin_chip, player_fish_coins)
	# A rod changes other CELLS too (worse rods owned, better ones discounted), so a paged
	# shop rebuilds the whole page instead.
	if _pages.size() > 1:
		_show_page(_page_index)
	else:
		_refresh_pills()
	cancel_btn.disabled    = false
	_in_purchase_seq       = false
	_update_buy_button()
	ShopChrome.cursor_back(grid, bought_at)


## Costume-style reveal, from MapManager._play_costume_fadein: black up to full colour over
## the dim overlay.
##
## The overworld version holds fully black for half a second before starting, which on a
## black dim overlay is just half a second of nothing — the item is invisible until the
## fade begins.
func _play_fadein(rect: TextureRect, label: Label, kind: String = "") -> void:
	if rect == null or not is_instance_valid(rect):
		return
	# A coin flips as a solid coin from its back; a costume fades up from black while spinning
	# as a thin cut-out.
	if kind == KIND_COIN and rect.texture != null:
		label.modulate = Color(1, 1, 1, 0)
		create_tween().tween_property(label, "modulate", Color.WHITE, GameState.item_time(REVEAL_FADE))
		await Spin3D.flip_reveal(rect, load(REVEAL_COIN_BACK) as Texture2D, rect.texture, "average",
				GameState.item_time(1.48))
		return
	if kind == KIND_THEME_DECK:
		_show_box(rect, rect.get_meta("item_name", ""))
	if (kind == KIND_COSTUME or kind in STACKABLE_KINDS) and rect.texture != null:
		Spin3D.overlay_on(rect, rect.texture, null, "darken").spin_speed = REVEAL_SPIN_SPEED
	rect.modulate  = Color(0, 0, 0, 1)   # fully black, opaque
	label.modulate = Color(1, 1, 1, 0)

	var fade := GameState.item_time(REVEAL_FADE)
	var tween := create_tween()
	tween.tween_property(rect, "modulate", Color(1, 1, 1, 1), fade)
	if is_instance_valid(label):
		tween.parallel().tween_property(label, "modulate", Color(1, 1, 1, 1), fade)
	await tween.finished


func _purchase_caption(item_name: String, label: String, kind: String) -> String:
	match kind:
		KIND_COSTUME: return "You got the " + CosmeticName.costume(item_name) + " Costume"
		KIND_COIN:    return "You got the " + CosmeticName.coin(item_name)
		KIND_ITEM:    return "You got the " + _format_item_name(label)
		KIND_EVO_ITEM: return "You got " + EvoItems.phrase(label)
		KIND_FOOD:    return "You got 1 " + label
		KIND_BED:     return "You got the " + label
		KIND_DOLL:    return "You got the %s doll! Your phone's Dolls app puts it out at home." % label
		KIND_THEME_DECK: return "You got the %s theme deck! It's in your deck list." % label
	return "You got the " + CosmeticName.sleeve(item_name) + " Sleeve"


## Basename -> readable name.
func _format_item_name(raw: String) -> String:
	return raw.get_basename().replace("_", " ").strip_edges()


# ─── Cancel / Escape ─────────────────────────────────────────────────────────

func _on_cancel_pressed() -> void:
	if _in_purchase_seq:
		return
	if _review != null:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		_close_review()
		return
	SoundManagerScript.stop_bgm()
	var target : String = GameState.menu_return_scene_path if GameState.has_menu_return_state \
		else GYM_PLAZA
	MenuTransition.return_to_scene(target)   # un-zooms back into the map


## The second-currency icon is a ShopChrome static: put the Fish Coin back for the next shop.
func _exit_tree() -> void:
	ShopChrome.token_icon = ShopChrome.FISH_COIN_ICON


func _input(event: InputEvent) -> void:
	# The reveal takes the same keyboard handling as the Coin Shop's: Space / Enter / Escape
	# press OK.
	if _reveal_ok_btn != null and is_instance_valid(_reveal_ok_btn):
		if UIInput.is_advance(event):
			get_viewport().set_input_as_handled()
			_reveal_ok_btn.pressed.emit()
		return
	if _in_purchase_seq or _zoom.handle(event):
		return
	if _uses_cart and UIInput.is_help_toggle(event):
		get_viewport().set_input_as_handled()
		_open_help()
		return
	var page_dir := UIInput.page_step(event)
	if page_dir != 0:
		if _pages.size() > 1:
			get_viewport().set_input_as_handled()
			_step_page(page_dir)
		return
	if UIInput.is_cancel(event) and not _zoom.close_if_open():
		_on_cancel_pressed()

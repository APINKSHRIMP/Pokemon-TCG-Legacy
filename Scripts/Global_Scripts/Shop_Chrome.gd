class_name ShopChrome
extends RefCounted

# ============================================================
# SHOP CHROME — THE WALLET CHIP AND THE ITEM PRICE PILLS
# ============================================================
# One place where every shop screen gets its money furniture, so the five of them
# (Coin, Cosmetic, Holo Rare, Pack Purchase, Bulk Sell) cannot drift apart again.
#
# WHAT IT REPLACES.
#
#       Your money:   1250
#       Sleeve cost:   400
#
# The words were most of the pixels and none of the information, and the block
# reserved a 190px band across the bottom that the item grid could never use.
#
# EVERYTHING HERE IS DRAWN WITH Rounded_Message_Panel.gdshader — the same shader the
# overworld message box draws its chip row with (Dynamic_Message_Box._build_chip).
#
# THE FOUR PILL STATES
#   AFFORDABLE   green   "$50"      player can buy it
#   UNAFFORDABLE red     "$100"     player cannot
#   OWNED        grey    "OWNED"    already in the collection
#   DISCOUNTED   gold    "$50"      sale price actually charged
#
# `old_price` is ORTHOGONAL to the state.
#
# SIZING.
#
# PILLS ARE NOT CHILDREN OF THE ITEMS.
# ============================================================


const SHADER_PATH := "res://Scripts/Shaders/Rounded_Message_Panel.gdshader"
## The UI face.
##
## NOTE THIS FORKS FROM THE OVERWORLD MESSAGE BOX.
static func _font_path() -> String:
	return UITheme.FONT_UI_BOLD
const CASH_ICON   := "res://Image_Assets/Icons/Reward_Icons/pokedollar_icon.png"
const FISH_COIN_ICON := "res://Image_Assets/Icons/Reward_Icons/FishCoin.png"
## The SECOND currency's icon (the chip left of the cash one, and the lower price pill).
static var token_icon: String = FISH_COIN_ICON

const SCREEN_W : float = 1920.0

## Pill states.
enum { AFFORDABLE, UNAFFORDABLE, OWNED, DISCOUNTED }


# ─── TWEAKABLE: wallet chip (top right, on the header border) ─────────────────

const WALLET_H          : float = 54.0    # pill height
const WALLET_CENTRE_Y   : float = 46.0    # pill's vertical centre = the 92px header's midline
const WALLET_MARGIN_R   : float = 30.0    # pill's right edge, in from the screen edge
const WALLET_FONT_SIZE  : int   = 30
const WALLET_PAD_L      : float = 12.0    # pill's left edge -> icon
const WALLET_GAP        : float = 6.0     # icon -> digits
const WALLET_PAD_R      : float = 24.0    # digits -> pill's right edge
const WALLET_ICON_H     : float = 42.0    # icon is drawn at this height, aspect kept
const WALLET_Z          : int   = 1000    # above the header label (999) and border (200)
## Translucent white, matching UIKit.make_chip("on_chrome") — the wallet sits ON the
## header gradient, where a solid fill would fight it.
const WALLET_COL_L      := Color(1.0, 1.0, 1.0, 0.14)
const WALLET_COL_R      := Color(1.0, 1.0, 1.0, 0.18)
const WALLET_TEXT_COL   := Color(1, 1, 1, 1)
## Seconds the figure takes to count from the old balance to the new one after a purchase.
## 0.0 snaps instantly.
const WALLET_COUNT_TIME : float = 0.56
## Gap between the cash chip and a second chip (the Fish Shop's Fish Coins) to its left.
const WALLET_PAIR_GAP   : float = 14.0


# ─── TWEAKABLE: item price pills ─────────────────────────────────────────────

## Pill height as a fraction of the cell's SHORT edge, then clamped.
const PILL_HEIGHT_RATIO : float = 0.17
const PILL_MIN_H        : float = 28.0
const PILL_MAX_H        : float = 60.0

## Everything below is a ratio OF THE PILL HEIGHT, so a pill stays in proportion at
## any size rather than needing a second set of numbers per shop.
const PILL_FONT_RATIO   : float = 0.52   # font size
const PILL_PAD_RATIO    : float = 0.46   # padding each side of the text
const PILL_STACK_GAP    : float = 0.10   # gap between the "was" pill and the main one
const PILL_OLD_SCALE    : float = 0.86   # the "was" pill is this much of the main one
const PILL_ICON_RATIO   : float = 0.72   # Fish Coin icon height on a two-currency pill
const PILL_ICON_GAP_RATIO : float = 0.18 # gap either side of that icon
## The white "+" left of the Fish Coin pill: its size against the pill text, and the gap
## to the pill as a fraction of the pill height.
const PLUS_FONT_SCALE   : float = 1.25
const PLUS_GAP_RATIO    : float = 0.12
const PLUS_COL          := Color(1, 1, 1, 1)

## Font is the pill text size times NAME_FONT_SCALE; NAME_GAP is the space above the
## pills.
const NAME_FONT_SCALE   : float = 0.95
const NAME_GAP          : float = 6.0
const NAME_MAX_LINES    : int   = 2
const NAME_OUTLINE      : int   = 6
const NAME_OUTLINE_COL  := Color(0, 0, 0, 0.85)

## How far the pill breaks out of the cell it belongs to.
const PILL_OVERHANG_X   : float = 0.25
const PILL_OVERHANG_Y   : float = 0.15

## z_index of the whole pill layer.
const PILL_LAYER_Z      : int = 60

const PILL_TEXT_COL     := Color(1, 1, 1, 1)
const PILL_SHADOW_COL   := Color(0, 0, 0, 0.55)
const PILL_SHADOW_OFF   : int = 2
## How much lighter the right-hand end of a pill is than its left, matching the soft
## horizontal gradient the message box gives its chips.
const PILL_GRADIENT_LIFT : float = 0.10

## The four pill states, from the theme.
static func _col_affordable() -> Color:   return UITheme.col("good")
static func _col_unaffordable() -> Color: return UITheme.col("danger")
static func _col_owned() -> Color:        return UITheme.col("field_mute").darkened(0.45)
static func _col_count() -> Color:        return UITheme.col("accent")
static func _col_discount() -> Color:     return UITheme.col("warn")
static func _col_old_price() -> Color:    return UITheme.col("field_mute").darkened(0.45)

## The line through the old price.
static func _strike_col() -> Color: return UITheme.col("danger")
const STRIKE_THICK_RATIO  : float = 0.11
const STRIKE_OVERHANG     : float = 5.0

const PILL_LAYER_NAME := "ShopChromePills"


# ============================================================
# WALLET CHIP
# ============================================================

## Adds the cash pill to `parent` (normally the shop's root Control) and returns it.
##
## `icon_path` / `prefix` make the same chip show another currency; see
## add_fish_coin_chip(), the only other caller.
static func add_wallet_chip(parent: Node, cash: int, icon_path: String = CASH_ICON,
		prefix: String = "$") -> Control:
	var holder := Control.new()
	holder.name         = "WalletChip"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.z_index      = WALLET_Z
	parent.add_child(holder)

	var pill := _make_pill(Vector2(WALLET_H, WALLET_H), WALLET_COL_L, WALLET_COL_R)
	pill.name = "pill"
	holder.add_child(pill)

	var icon := TextureRect.new()
	icon.name           = "icon"
	icon.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode   = TextureRect.STRETCH_SCALE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter   = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path)
	# The Fish Coin art is 170 px drawn at 42: nearest filtering would shred it.
	if icon_path != CASH_ICON:
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	holder.add_child(icon)

	var label := _make_label("", WALLET_FONT_SIZE, WALLET_TEXT_COL)
	label.name                 = "amount"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	holder.add_child(label)

	holder.set_meta("shown_cash", cash)
	holder.set_meta("prefix", prefix)
	_layout_wallet(holder, cash)
	return holder


## The Fish Shop's second chip: Fish Coins, sat immediately LEFT of `wallet` (the cash
## chip) and kept there as the cash figure grows and shrinks.
static func add_fish_coin_chip(parent: Node, fish_coins: int, wallet: Control) -> Control:
	var chip := add_wallet_chip(parent, fish_coins, token_icon, "")
	if wallet != null and is_instance_valid(wallet):
		chip.set_meta("follows", wallet)
		wallet.set_meta("follower", chip)
		_layout_wallet(chip, fish_coins)
	return chip


##
## add_wallet_chip returns a bare holder Control that is never sized or positioned:
## the pill, the icon and the figure are children placed at absolute coordinates
## inside it, so the holder's rect stays (0,0) 0x0 forever.
##
## Returns an empty Rect2 if the pill has not been laid out yet.
static func wallet_pill_rect(chip: Control) -> Rect2:
	if chip == null or not is_instance_valid(chip):
		return Rect2()
	var pill: ColorRect = chip.get_node_or_null("pill")
	if pill == null or pill.size.x <= 1.0:
		return Rect2()
	return Rect2(pill.global_position, pill.size)


## Updates the pill.
static func set_wallet_cash(chip: Control, cash: int, animate: bool = true) -> void:
	if chip == null or not is_instance_valid(chip):
		return
	var from : int = int(chip.get_meta("shown_cash", cash))
	chip.set_meta("shown_cash", cash)
	if not animate or WALLET_COUNT_TIME <= 0.0 or from == cash:
		_layout_wallet(chip, cash)
		return
	# Counting is done by re-laying out on every step, so the pill grows and shrinks
	# with the number instead of snapping to its final width at the end.
	var tw := chip.create_tween()
	tw.tween_method(
		func(v: float) -> void: _layout_wallet(chip, int(round(v))),
		float(from), float(cash), WALLET_COUNT_TIME
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Sizes the pill to whatever the figure currently is and pins its RIGHT edge, so the
## chip grows leftwards and never drifts away from the screen edge.
static func _layout_wallet(chip: Control, cash: int) -> void:
	var pill  : ColorRect   = chip.get_node_or_null("pill")
	var icon  : TextureRect = chip.get_node_or_null("icon")
	var label : Label       = chip.get_node_or_null("amount")
	if pill == null or label == null:
		return

	chip.set_meta("laid_out", cash)
	label.text = String(chip.get_meta("prefix", "$")) + str(cash)
	var text_w := _text_width(label.text, WALLET_FONT_SIZE)

	var icon_w := 0.0
	if icon != null and icon.texture != null:
		var tex_size := icon.texture.get_size()
		if tex_size.y > 0.0:
			icon_w = tex_size.x * (WALLET_ICON_H / tex_size.y)

	var pill_w := WALLET_PAD_L + icon_w + WALLET_GAP + text_w + WALLET_PAD_R
	# A chip that follows another ends where that one's pill starts, less the gap.
	var right  := UIKit.screen_w() - WALLET_MARGIN_R
	var leader = chip.get_meta("follows") if chip.has_meta("follows") else null
	if leader is Control and is_instance_valid(leader):
		var lead_rect := wallet_pill_rect(leader)
		if lead_rect.size.x > 1.0:
			right = lead_rect.position.x - WALLET_PAIR_GAP
	var left   := right - pill_w
	var top    := WALLET_CENTRE_Y - WALLET_H * 0.5

	pill.position = Vector2(left, top)
	_resize_pill(pill, Vector2(pill_w, WALLET_H))

	if icon != null:
		icon.size     = Vector2(icon_w, WALLET_ICON_H)
		icon.position = Vector2(left + WALLET_PAD_L, WALLET_CENTRE_Y - WALLET_ICON_H * 0.5)

	label.size     = Vector2(text_w, WALLET_H)
	label.position = Vector2(left + WALLET_PAD_L + icon_w + WALLET_GAP, top)

	# This chip moved or resized: drag the one pinned to its left along with it.
	var follower = chip.get_meta("follower") if chip.has_meta("follower") else null
	if follower is Control and is_instance_valid(follower):
		_layout_wallet(follower, int(follower.get_meta("laid_out", 0)))


# ============================================================
# ITEM PRICE PILLS
# ============================================================

## The layer every price pill is drawn on. Pills live HERE and not inside the item cells,
## for two reasons:
##
##   1. The selection tween scales the item. A pill parented to it would be scaled too —
##      the item has to grow and shrink BEHIND a price that stays put.
##   2. The sparkle emitters are added to the shop root at z 50 (Coin) and z 5 (Holo). A
##      pill nested inside a cell can only reach z 3-ish, so the glitter drew over it.
##
## Size is irrelevant: children of a Control draw outside its rect unless it clips, and
## nothing here clips.
static func add_pill_layer(parent: Node) -> Control:
	var layer := Control.new()
	layer.name         = PILL_LAYER_NAME
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index      = PILL_LAYER_Z
	layer.position     = Vector2.ZERO
	parent.add_child(layer)
	return layer


## Drops every pill on the layer.
static func clear_pills(layer: Control) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()


## Draws one price pill anchored to the bottom-right of `anchor`.
##
## `anchor` is the box the pill hangs off, in GLOBAL screen coordinates.
##
## CALL THIS ONLY WHILE THE ITEM IS AT REST (scale 1).
##
## `old_price` > 0 stacks a smaller grey pill with a red line through it directly
## above the main pill.
##
## `fish_price` > 0 (the Fish Shop) draws TWO identical pills stacked on the item: "$500"
## on top in `state`'s colour, the Fish Coin icon and "250" underneath in `fish_state`'s,
## with a white "+" to the left of the lower one.
static func add_price_pill(layer: Control, anchor: Rect2, state: int,
						   price: int, old_price: int = 0, fish_price: int = 0,
						   old_fish_price: int = 0, fish_state: int = -1) -> float:
	if layer == null or not is_instance_valid(layer):
		return anchor.end.y

	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(holder)

	# Global -> layer-local.
	var origin : Vector2 = layer.get_global_transform().affine_inverse() * anchor.position
	var cell_origin : Vector2 = origin
	var cell_size   : Vector2 = anchor.size

	var h         : float = clampf(minf(cell_size.x, cell_size.y) * PILL_HEIGHT_RATIO,
								   PILL_MIN_H, PILL_MAX_H)
	var font_size : int   = maxi(int(round(h * PILL_FONT_RATIO)), 8)
	var pad       : float = h * PILL_PAD_RATIO

	var main_col  : Color
	var main_text : String
	match state:
		OWNED:
			main_col  = _col_owned()
			main_text = "OWNED"
		UNAFFORDABLE:
			main_col  = _col_unaffordable()
			main_text = "$" + str(price)
		DISCOUNTED:
			main_col  = _col_discount()
			main_text = "$" + str(price)
		_:
			main_col  = _col_affordable()
			main_text = "$" + str(price)

	# ── Main pill. Right edge overhangs the cell; bottom edge dips just below it.
	if fish_price > 0 and state != OWNED and price <= 0:
		# Second currency ONLY (a League Points shop: no cash price), so one icon pill, no
		# "$0 +" above it.
		var only_st : int    = fish_state if fish_state >= 0 else state
		var only_tx : String = str(fish_price)
		var only_ih : float  = h * PILL_ICON_RATIO
		var only_gp : float  = h * PILL_ICON_GAP_RATIO
		var only_w  : float  = _fish_icon_width(only_ih) + only_gp + _text_width(only_tx, font_size) + pad * 2.0
		var only_x  : float  = cell_origin.x + cell_size.x + only_w * PILL_OVERHANG_X - only_w
		var only_y  : float  = cell_origin.y + cell_size.y + h * PILL_OVERHANG_Y - h
		_add_icon_pill_row(holder, Vector2(only_x, only_y), Vector2(only_w, h),
				_state_col(only_st), only_tx, font_size, only_ih, only_gp)
		return _holder_top(holder)
	if fish_price > 0 and state != OWNED:
		var fish_st   : int    = fish_state if fish_state >= 0 else state
		var fish_text : String = str(fish_price)
		var icon_h    : float  = h * PILL_ICON_RATIO
		var icon_w    : float  = _fish_icon_width(icon_h)
		var gap       : float  = h * PILL_ICON_GAP_RATIO
		# Both pills the width of the wider figure, so the pair reads as one column.
		var pair_w : float = maxf(_text_width(main_text, font_size),
				icon_w + gap + _text_width(fish_text, font_size)) + pad * 2.0
		var pair_x : float = cell_origin.x + cell_size.x + pair_w * PILL_OVERHANG_X - pair_w
		var fish_y : float = cell_origin.y + cell_size.y + h * PILL_OVERHANG_Y - h
		var cash_y : float = fish_y - h * PILL_STACK_GAP - h
		_add_pill_row(holder, Vector2(pair_x, cash_y), Vector2(pair_w, h),
				_state_col(state), main_text, font_size, false)
		_add_icon_pill_row(holder, Vector2(pair_x, fish_y), Vector2(pair_w, h),
				_state_col(fish_st), fish_text, font_size, icon_h, gap)

		# "+" to the left of the Fish Coin pill: $500, + 250 FC.
		var plus_font : int   = maxi(int(round(font_size * PLUS_FONT_SCALE)), 8)
		var plus_w    : float = _text_width("+", plus_font)
		var plus := _make_label("+", plus_font, PLUS_COL)
		plus.size     = Vector2(plus_w, h)
		plus.position = Vector2(pair_x - h * PLUS_GAP_RATIO - plus_w, fish_y)
		holder.add_child(plus)

		if old_price > 0 or old_fish_price > 0:
			var o_h     : float = h * PILL_OLD_SCALE
			var o_font  : int   = maxi(int(round(o_h * PILL_FONT_RATIO)), 8)
			var o_pad   : float = o_h * PILL_PAD_RATIO
			var o_gap   : float = o_h * PILL_ICON_GAP_RATIO
			var o_icon  : float = o_h * PILL_ICON_RATIO
			var o_cash  : String = "$" + str(old_price)
			var o_fish  : String = str(old_fish_price)
			var o_w : float = _text_width(o_cash, o_font) + o_gap * 2.0 + _fish_icon_width(o_icon) \
					+ _text_width(o_fish, o_font) + o_pad * 2.0
			var o_pos := Vector2(pair_x + pair_w - o_w, cash_y - h * PILL_STACK_GAP - o_h)
			_add_dual_pill_row(holder, o_pos, Vector2(o_w, o_h), _col_old_price(),
					o_cash, o_fish, o_font, o_pad, o_gap, o_icon)
			# One red bar through the whole figure, padding excluded.
			var thick := maxf(o_h * STRIKE_THICK_RATIO, 2.0)
			var bar := ColorRect.new()
			bar.color        = _strike_col()
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.size     = Vector2(o_w - o_pad * 2.0 + STRIKE_OVERHANG * 2.0, thick)
			bar.position = Vector2(o_pos.x + o_pad - STRIKE_OVERHANG, o_pos.y + (o_h - thick) * 0.5)
			holder.add_child(bar)
		return _holder_top(holder)

	var main_w : float = _text_width(main_text, font_size) + pad * 2.0
	var main_x : float = cell_origin.x + cell_size.x + main_w * PILL_OVERHANG_X - main_w
	var main_y : float = cell_origin.y + cell_size.y + h * PILL_OVERHANG_Y - h
	_add_pill_row(holder, Vector2(main_x, main_y), Vector2(main_w, h),
				  main_col, main_text, font_size, false)

	# ── "Was" pill, stacked directly above and right-aligned with the main one.
	if old_price > 0:
		var old_h    : float  = h * PILL_OLD_SCALE
		var old_font : int    = maxi(int(round(old_h * PILL_FONT_RATIO)), 8)
		var old_text : String = "$" + str(old_price)
		var old_w    : float  = _text_width(old_text, old_font) + old_h * PILL_PAD_RATIO * 2.0
		var old_x    : float  = main_x + main_w - old_w
		var old_y    : float  = main_y - h * PILL_STACK_GAP - old_h
		_add_pill_row(holder, Vector2(old_x, old_y), Vector2(old_w, old_h),
					  _col_old_price(), old_text, old_font, true)
	return _holder_top(holder)


## An "x3" / "1 / 3" pill on the bottom-right corner of `anchor` (the top-right with `at_top`).
## `anchor` is in global coordinates. Returns the pill's top edge (layer-local y).
static func add_count_pill(layer: Control, anchor: Rect2, text: String, at_top: bool = false) -> float:
	var h         : float = clampf(minf(anchor.size.x, anchor.size.y) * PILL_HEIGHT_RATIO,
								   PILL_MIN_H, PILL_MAX_H)
	var font_size : int   = maxi(int(round(h * PILL_FONT_RATIO)), 8)
	var w         : float = _text_width(text, font_size) + h * PILL_PAD_RATIO * 2.0
	var origin    : Vector2 = anchor.position
	if layer.is_inside_tree():
		origin = layer.get_global_transform().affine_inverse() * anchor.position
	var pos := Vector2(origin.x + anchor.size.x + w * PILL_OVERHANG_X - w,
			origin.y - h * PILL_OVERHANG_Y if at_top else origin.y + anchor.size.y + h * PILL_OVERHANG_Y - h)
	_add_pill_row(layer, pos, Vector2(w, h), _col_count(), text, font_size, false)
	return pos.y


## The top edge (layer-local y) of everything one add_price_pill() call drew -- what a
## name label above the pills stands on.
static func _holder_top(holder: Control) -> float:
	var top := INF
	for child in holder.get_children():
		if child is Control:
			top = minf(top, (child as Control).position.y)
	return top


# ============================================================
# ITEM NAME LABEL (rods and permits)
# ============================================================

## The item's name over its art, centred on the item, its last line sitting NAME_GAP above
## `bottom_y` (the top of the price pills, from add_price_pill).
static func add_name_label(layer: Control, anchor: Rect2, bottom_y: float, text: String) -> void:
	if layer == null or not is_instance_valid(layer) or text == "":
		return
	var h : float = clampf(minf(anchor.size.x, anchor.size.y) * PILL_HEIGHT_RATIO, PILL_MIN_H, PILL_MAX_H)
	var font_size : int = maxi(int(round(h * PILL_FONT_RATIO * NAME_FONT_SCALE)), 10)
	var origin : Vector2 = anchor.position
	if layer.is_inside_tree():
		origin = layer.get_global_transform().affine_inverse() * anchor.position
	var label := _make_label(text, font_size, PILL_TEXT_COL)
	label.add_theme_color_override("font_outline_color", NAME_OUTLINE_COL)
	label.add_theme_constant_override("outline_size", NAME_OUTLINE)
	label.autowrap_mode      = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var box_h : float = font_size * NAME_MAX_LINES * 1.3
	label.size     = Vector2(anchor.size.x, box_h)
	label.position = Vector2(origin.x, bottom_y - NAME_GAP - box_h)
	layer.add_child(label)


# ============================================================
# TOTALS PANEL
# ============================================================

const TOTALS_PAD     := 18
const TOTALS_ROW_GAP := 14

## A sale's arithmetic: one line per [name, figure, colour key] in `rows`, and `note` under them.
static func make_totals_panel(width: float, rows: Array, note: String = "") -> PanelContainer:
	var panel := UIKit.make_panel()
	panel.custom_minimum_size = Vector2(width, 0.0)
	panel.size = Vector2(width, 0.0)

	var pad := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, TOTALS_PAD)
	panel.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", TOTALS_ROW_GAP)
	pad.add_child(col)

	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var key := Label.new()
		UIKit.set_label(key, "small_label", String(r[0]), "field_mute")
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
		var val := Label.new()
		UIKit.set_label(val, "hp", String(r[1]), String(r[2]))
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		col.add_child(row)

	if note != "":
		var note_label := Label.new()
		UIKit.set_label(note_label, "attack_name", note, "field_mute")
		note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note_label.custom_minimum_size.x = width - TOTALS_PAD * 2.0
		col.add_child(note_label)
	return panel


# ============================================================
# GRID SPREAD
# ============================================================

## The gap that spreads `cols` items `cell_w` wide evenly across `width`: the same space
## between neighbours as between the outer items and the screen edges. Never below
## `min_gap`.
static func spread_gap(width: float, cols: int, cell_w: float, min_gap: float) -> float:
	if cols <= 0:
		return min_gap
	return maxf(min_gap, (width - cols * cell_w) / float(cols + 1))


## The left edge of a row spread with spread_gap(), centred on `width`.
static func spread_left(width: float, cols: int, cell_w: float, gap: float) -> float:
	return (width - (cols * cell_w + (cols - 1) * gap)) * 0.5


## The pill colour for a state (OWNED never reaches the two-pill branch).
## "You got the ..." under a purchase reveal.
static func style_caption(label: Label) -> void:
	label.add_theme_font_override("font", _font())
	label.add_theme_font_size_override("font_size", 50)
	label.add_theme_color_override("font_color", Color.WHITE)


## A purchase reveal's OK button, with the menu cursor on it.
static func show_ok(ok_btn: Button) -> void:
	ok_btn.visible = true
	if UIKit.nav_active():
		ok_btn.grab_focus()


## The menu cursor once a reveal has closed: back on item number `at` of the shelf, or the first one that can still be bought.
static func cursor_back(shelf: Control, at: int = -1) -> void:
	await shelf.get_tree().process_frame
	if not is_instance_valid(shelf) or not UIKit.nav_active():
		return
	var item: Control = shelf.get_child(at) if at >= 0 and at < shelf.get_child_count() else null
	if item == null or item.focus_mode == Control.FOCUS_NONE:
		item = InputDevice.first_focusable_in(shelf)
	if item != null:
		item.grab_focus()


static func _state_col(state: int) -> Color:
	match state:
		OWNED:        return _col_owned()
		UNAFFORDABLE: return _col_unaffordable()
		DISCOUNTED:   return _col_discount()
	return _col_affordable()


## The Fish Coin pill: icon then figure, centred together in the pill.
static func _add_icon_pill_row(holder: Control, pos: Vector2, size: Vector2, col: Color,
							   text: String, font_size: int, icon_h: float, gap: float) -> void:
	var pill := _make_pill(size, col, col.lerp(Color.WHITE, PILL_GRADIENT_LIFT))
	pill.position = pos
	holder.add_child(pill)

	var icon_w := _fish_icon_width(icon_h)
	var text_w := _text_width(text, font_size)
	var content : float = text_w + (icon_w + gap if icon_w > 0.0 else 0.0)
	var x : float = pos.x + (size.x - content) * 0.5
	if icon_w > 0.0:
		var icon := TextureRect.new()
		icon.texture        = load(token_icon)
		icon.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode   = TextureRect.STRETCH_SCALE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter   = Control.MOUSE_FILTER_IGNORE
		icon.size     = Vector2(icon_w, icon_h)
		icon.position = Vector2(x, pos.y + (size.y - icon_h) * 0.5)
		holder.add_child(icon)
		x += icon_w + gap

	var label := _make_label(text, font_size, PILL_TEXT_COL)
	label.position = Vector2(x, pos.y)
	label.size     = Vector2(text_w, size.y)
	holder.add_child(label)


## A two-currency pill: "$500  [fish coin] 50".
static func _add_dual_pill_row(holder: Control, pos: Vector2, size: Vector2, col: Color,
							   cash_text: String, fish_text: String, font_size: int,
							   pad: float, gap: float, icon_h: float) -> void:
	var pill := _make_pill(size, col, col.lerp(Color.WHITE, PILL_GRADIENT_LIFT))
	pill.position = pos
	holder.add_child(pill)

	var x := pos.x + pad
	var cash_w := _text_width(cash_text, font_size)
	var cash := _make_label(cash_text, font_size, PILL_TEXT_COL)
	cash.position = Vector2(x, pos.y)
	cash.size     = Vector2(cash_w, size.y)
	holder.add_child(cash)
	x += cash_w + gap

	var icon_w := _fish_icon_width(icon_h)
	if icon_w > 0.0:
		var icon := TextureRect.new()
		icon.texture        = load(token_icon)
		icon.expand_mode    = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode   = TextureRect.STRETCH_SCALE
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		icon.mouse_filter   = Control.MOUSE_FILTER_IGNORE
		icon.size     = Vector2(icon_w, icon_h)
		icon.position = Vector2(x, pos.y + (size.y - icon_h) * 0.5)
		holder.add_child(icon)
	x += icon_w + gap

	var fish := _make_label(fish_text, font_size, PILL_TEXT_COL)
	fish.position = Vector2(x, pos.y)
	fish.size     = Vector2(_text_width(fish_text, font_size), size.y)
	holder.add_child(fish)


static func _fish_icon_width(icon_h: float) -> float:
	if not ResourceLoader.exists(token_icon):
		return 0.0
	var tex: Texture2D = load(token_icon)
	if tex == null or tex.get_height() <= 0:
		return 0.0
	return icon_h * tex.get_width() / float(tex.get_height())


## One pill: the rounded rect, its centred label, and — when `strike` — a red bar across
## the digits.
static func _add_pill_row(holder: Control, pos: Vector2, size: Vector2, col: Color,
						  text: String, font_size: int, strike: bool) -> void:
	var pill := _make_pill(size, col, col.lerp(Color.WHITE, PILL_GRADIENT_LIFT))
	pill.position = pos
	holder.add_child(pill)

	var label := _make_label(text, font_size, PILL_TEXT_COL)
	label.position = pos
	label.size     = size
	holder.add_child(label)

	if strike:
		var text_w := _text_width(text, font_size)
		var thick  := maxf(size.y * STRIKE_THICK_RATIO, 2.0)
		var bar := ColorRect.new()
		bar.color        = _strike_col()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size     = Vector2(text_w + STRIKE_OVERHANG * 2.0, thick)
		bar.position = Vector2(
			pos.x + (size.x - text_w) * 0.5 - STRIKE_OVERHANG,
			pos.y + (size.y - thick) * 0.5
		)
		holder.add_child(bar)


# ============================================================
# SHARED DRAWING HELPERS
# ============================================================

## A pill is Rounded_Message_Panel.gdshader with its edge falloff pushed past the far
## edge, so the whole rect stays solid colour — exactly how the message box builds a
## chip.
static func _make_pill(size: Vector2, col_l: Color, col_r: Color) -> ColorRect:
	var rect := ColorRect.new()
	var mat  := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH)
	rect.material     = mat
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resize_pill(rect, size)
	mat.set_shader_parameter("color_left",  col_l)
	mat.set_shader_parameter("color_right", col_r)
	mat.set_shader_parameter("fill_color",  col_l)
	mat.set_shader_parameter("edge_solid",  Vector2(9999.0, 9999.0))
	mat.set_shader_parameter("edge_fade",   Vector2(1.0, 1.0))
	return rect


## The shader works in pixels, so rect_size and the corner radius have to be pushed
## every time the rect changes size or the pill stretches instead of staying round.
static func _resize_pill(rect: ColorRect, size: Vector2) -> void:
	rect.size = size
	var mat: ShaderMaterial = rect.material
	if mat == null:
		return
	mat.set_shader_parameter("rect_size",     size)
	mat.set_shader_parameter("corner_radius", size.y * 0.5)


static func _make_label(text: String, font_size: int, col: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", col)
	label.add_theme_color_override("font_shadow_color", PILL_SHADOW_COL)
	label.add_theme_constant_override("shadow_offset_x", PILL_SHADOW_OFF)
	label.add_theme_constant_override("shadow_offset_y", PILL_SHADOW_OFF)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter         = Control.MOUSE_FILTER_IGNORE
	return label


static func _font() -> Font:
	return load(_font_path()) as Font


static func _text_width(text: String, font_size: int) -> float:
	var font := _font()
	if font == null:
		return float(text.length() * font_size)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

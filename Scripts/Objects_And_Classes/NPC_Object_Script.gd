extends WorldObjectBase

# ============================================================
# NPC OBJECT SCRIPT
# ============================================================
# Gift NPCs are detected automatically: if gift_type != "" the
# NPC is treated as a gift NPC.
#
# Gift types: "card"           - gift_value = comma-separated card IDs
# "coin"           - gift_value = coin filename e.g.
# ============================================================

var npc_name: String = ""
# Display name for message boxes. npc_name is the unique tracking key (it encodes
# the days/times this NPC appears, so gifts and met-flags stay per-instance) and is
# never shown to the player. friendly_name is what the message box header reads.
var friendly_name: String = ""
# Message box colour theme for this NPC — a key from MessageBoxTheme.THEMES, set on their entry
# in All_NPC_Constant_Data.json.
var message_colour: String = ""
var npc_type: String = "text_only"   # kept for bubble icon: "text_only" | "shop"
var meet_text: String = ""
var repeat_text: String = ""
var gift_type: String = ""
var gift_value: String = ""
# Which block of stock a service NPC sells, for the types whose wares are data-driven
# (SHELF_SELLER_TYPES).
var shop_id: String = ""

var reactions: Array = []
# A card trade offered with no IF: {"give": {card_id: n}, "receive": {card_id: n}} -- "give" is
# what the PLAYER hands over. meet_text is said (with the trade screen) until it is done.
var trade: Dictionary = {}

func _ready():
	add_to_group("npcs")
	super._ready()

##
## Every service NPC added since — the coin flipper, the card buyer, the weighed-
## pack seller, the sleeve and costume sellers, the juice vendor — has its own
## npc_type, so they all fell through to the plain talk bubble and looked like
## ordinary townsfolk.
const SHOP_NPC_TYPES := ["shop", "juice_vendor", "coin_flipper", "card_buyer",
	"weighted_pack_seller"]

func _get_bubble_texture() -> Texture2D:
	if npc_type in SHOP_NPC_TYPES or npc_type in SHELF_SELLER_TYPES:
		if _shop_has_nothing_left():
			return load(SHOP_EMPTY_BUBBLE)
		return load("res://Image_Assets/Icons/Message_Icons/shop_talk.png")
	var already_interacted = has_gift_been_given() if is_gift_npc() else has_been_met()
	if has_open_trade():
		already_interacted = false   # a trade still on offer keeps the "new" bubble
	if already_interacted:
		return load("res://Image_Assets/Icons/Message_Icons/old_talk.png")
	else:
		return load("res://Image_Assets/Icons/Message_Icons/new_talk.png")

const SHOP_EMPTY_BUBBLE := "res://Image_Assets/Icons/Message_Icons/shop_talk_empty.png"
const COSMETIC_INVENTORY_PATH := "res://NPC_and_Opponent_Data/cosmetic_shop_inventory.json"
const _JUICE_COINS := ["Munchlax Silver", "Munchlax Gold", "Zz Munchlax Blue"]
static var _cosmetic_inventory: Dictionary = {}

## (The Card Mart's closed day is Shopkeeper_Script's.)
func _shop_has_nothing_left() -> bool:
	match npc_type:
		"juice_vendor":
			return _JUICE_COINS.all(func(c): return GameState.has_coin(c))
		"coin_flipper":
			return bool(GameState.progress.get(MapManager.COINFLIP_WON_FLAG, false))
	if npc_type in SHELF_SELLER_TYPES:
		return _cosmetic_sold_out(shop_id)
	return false


static func _cosmetic_sold_out(id: String) -> bool:
	if _cosmetic_inventory.is_empty():
		var f := FileAccess.open(COSMETIC_INVENTORY_PATH, FileAccess.READ)
		if f == null:
			return false
		var parsed = JSON.parse_string(f.get_as_text())
		f.close()
		if not parsed is Dictionary:
			return false
		_cosmetic_inventory = parsed
	var block = _cosmetic_inventory.get(id, null)
	if not block is Dictionary or bool(block.get("fish_coins", false)):
		return false   # unknown stock, or a Fish Shop shelf that unlocks over time
	var default_kind := String(block.get("kind", "sleeve"))
	var rows: Array = []
	if block.get("pages") is Array:
		for page in block["pages"]:
			if page is Dictionary:
				for r in page.get("items", []):
					if r is Dictionary:
						var rr: Dictionary = r.duplicate()
						if not rr.has("kind"): rr["kind"] = String(page.get("kind", default_kind))
						rows.append(rr)
	else:
		for r in block.get("items", []):
			if r is Dictionary:
				rows.append(r)
	if rows.is_empty():
		return false
	var sleeves: Array = GameState.get_sleeves()
	for r in rows:
		if bool(r.get("not_for_sale", false)):
			continue
		if bool(r.get("rod", false)):
			return false
		var item := String(r.get("name", ""))
		match String(r.get("kind", default_kind)):
			"costume":
				if not GameState.has_costume(item): return false
			"coin":
				if not GameState.has_coin(item): return false
			"item":
				if not GameState.has_item(item): return false
			"bed":
				if PokemonHome.owned_beds(item) < PokemonHome.MAX_PER_BED: return false
			"doll":
				if not Dolls.has(item): return false
			"pack", "evo_item", "food", "theme_deck":
				return false   # consumable, always on sale
			_:
				if not item in sleeves: return false
	return true

# ============================================================
# TRACKING
# ============================================================

func is_gift_npc() -> bool:
	return gift_type != ""

func has_gift_been_given() -> bool:
	return GameState.has_received_gift(npc_name)

func has_been_met() -> bool:
	return GameState.has_met_npc(npc_name)

## The plain (no IF) trade is set up and not done yet.
func has_open_trade() -> bool:
	return not trade.is_empty() and not GameState.has_traded(npc_name, "default")

func mark_as_met() -> void:
	GameState.mark_npc_met(npc_name)

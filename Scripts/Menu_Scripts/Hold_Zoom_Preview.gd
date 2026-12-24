class_name HoldZoomPreview
extends Node

## The hold-Shift / L1 preview every card, coin, costume, sleeve and field guide grid uses.
## Follows the mouse (or the pad / keyboard cursor) while held, and is sticky over the gaps between
## tiles so sliding across a grid never flashes the screen underneath.
##
##   _zoom = HoldZoomPreview.for_cards(self)                        # tiles tagged "card_id"
##   _zoom = HoldZoomPreview.for_art(self, "item_name", _zoom_art)  # tiles tagged "item_name"
##
##   _zoom = HoldZoomPreview.for_info(self, "item_name", _zoom_info)  # art + a description box
##
## The screen's _input passes events to handle(), and calls close_if_open() first on cancel.

const LAYER         := 150
const SCREEN_MARGIN := 50.0
const CAPTION_FONT  := 44
const CREDIT_FONT   := 26

## The description preview: art centred in the left part, name and text boxes down the right.
const INFO_ART_CENTRE := 0.27    # share of the screen's width
const INFO_BOX_LEFT   := 0.50
const INFO_BOX_GAP    := 14.0
const INFO_PAD        := Vector2(44.0, 26.0)
const INFO_NAME_FONT  := 46
const INFO_TEXT_FONT  := 34

## Something is being shown right now.
var is_zoomed : bool = false

var _host     : Control = null
var _tag      : String = ""
## tile -> {texture, max: Vector2, caption?: String, credit?: String, lift?: float, filter?: TextureFilter}.
## Not set for cards, which open the card detail panel instead. For for_info() it is
## tile -> {texture, max, filter?, title: String, text: String}, {} for a tile with nothing to say.
var _art      : Callable = Callable()
var _is_info  : bool = false
var _held     : bool = false
var _tile     : Control = null
var _overlay  : CanvasLayer = null
var _image    : TextureRect = null
var _caption  : Label = null
var _credit   : Label = null
var _card     : CardDetailPanel = null
var _boxes    : Control = null


static func for_cards(host: Control) -> HoldZoomPreview:
	return for_art(host, "card_id", Callable())


static func for_art(host: Control, tag: String, art: Callable) -> HoldZoomPreview:
	var z := HoldZoomPreview.new()
	z._host = host
	z._tag = tag
	z._art = art
	host.add_child(z)
	return z


## Also works on tiles that are not owned yet: a shop's shelf.
static func for_info(host: Control, tag: String, info: Callable) -> HoldZoomPreview:
	var z := for_art(host, tag, info)
	z._is_info = true
	return z


## True when the event was the zoom key going down or up.
func handle(event: InputEvent) -> bool:
	if UIInput.is_zoom_start(event):
		_held = true
		_follow()
		return true
	if UIInput.is_zoom_end(event):
		close()
		return true
	return false


## For the cancel key: closes the preview and says whether there was one to close.
func close_if_open() -> bool:
	if not is_zoomed:
		return false
	close()
	return true


func close() -> void:
	_held = false
	if not is_zoomed:
		return
	is_zoomed = false
	_tile = null
	# The card panel plays its close animation and frees the overlay itself.
	if _card != null and is_instance_valid(_card):
		_card.close_and_free()
	elif _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_card = null
	_image = null
	_caption = null
	_credit = null
	_boxes = null
	_overlay = null


func _process(_delta: float) -> void:
	if not _held:
		return
	# Alt-tabbing away swallows the key release, which would strand the preview on screen.
	if not UIInput.is_zoom_held():
		close()
		return
	_follow()


func _follow() -> void:
	var tile := _tile_under_pointer()
	if tile != null and tile != _tile:
		_show(tile)


## The tagged, owned tile the mouse / cursor is on, or null.
func _tile_under_pointer() -> Control:
	var node: Node = UIKit.pointer_control(_host)
	for _i in range(5):
		if node == null:
			return null
		if node.has_meta(_tag):
			var owned: bool = _is_info or (node.get_meta("is_owned", true) and int(node.get_meta("owned", 1)) > 0)
			return node as Control if owned else null
		node = node.get_parent()
	return null


func _show(tile: Control) -> void:
	if _art.is_valid():
		var art: Dictionary = _art.call(tile)
		if art.get("texture") == null:
			return
		_open_overlay(true)
		_show_art(art)
	else:
		var card_id := String(tile.get_meta(_tag))
		var picture := tile as TextureRect   # null for a row of text: the card fades in then
		_open_overlay(false)   # the card panel paints its own background
		if _card == null:
			_card = CardDetailPanel.new()
			_overlay.add_child(_card)
			_card.show_card(card_id)
			_card.open_from(picture)
		else:
			_card.show_card(card_id)
			_card.retarget(picture)
	_tile = tile


## Reused while the key stays down: rebuilding it would flash the bright grid for a frame.
func _open_overlay(backdrop: bool) -> void:
	if is_zoomed:
		return
	is_zoomed = true
	_overlay = CanvasLayer.new()
	_overlay.layer = LAYER
	_host.add_child(_overlay)
	if not backdrop:
		return
	if _is_info:
		var ground := Control.new()
		ground.size = UIKit.screen_size()
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(ground)
		MenuBackdrop.add_field(ground)
		return
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.95)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE   # hover must still reach the grid
	_overlay.add_child(dim)


func _show_art(art: Dictionary) -> void:
	if _image == null:
		_image = TextureRect.new()
		_image.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
		_image.stretch_mode = TextureRect.STRETCH_SCALE
		_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(_image)

	var tex: Texture2D = art["texture"]
	var room: Vector2 = (art["max"] as Vector2).min(UIKit.screen_size() - Vector2.ONE * SCREEN_MARGIN * 2.0)
	var shown := tex.get_size() * minf(room.x / tex.get_width(), room.y / tex.get_height())
	_image.texture = tex
	_image.texture_filter = art.get("filter", CanvasItem.TEXTURE_FILTER_PARENT_NODE)
	_image.size = shown
	_image.position = (UIKit.screen_size() - shown) / 2.0 - Vector2(0.0, float(art.get("lift", 0.0)))

	if _is_info:
		_image.position.x = UIKit.screen_w() * INFO_ART_CENTRE - shown.x * 0.5
		_show_boxes(String(art["title"]), String(art["text"]))
		return

	_show_credit(String(art.get("credit", "")))

	var caption := String(art.get("caption", ""))
	if caption == "":
		return
	if _caption == null:
		_caption = Label.new()
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(_caption)
	UIKit.set_label(_caption, "title", caption, "chrome_fg", CAPTION_FONT)
	_caption.size = Vector2(UIKit.screen_w(), 60.0)
	_caption.position = Vector2(0.0, _image.position.y + shown.y + 20.0)


## The name in one glass box and the description in another under it, like the card preview's.
func _show_boxes(title: String, text: String) -> void:
	if _boxes != null:
		_boxes.queue_free()
	_boxes = Control.new()
	_boxes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_boxes)
	var left := UIKit.screen_w() * INFO_BOX_LEFT
	var y := 0.0
	for row in [[title, "title", INFO_NAME_FONT], [text, "body", INFO_TEXT_FONT]]:
		var label := Label.new()
		UIKit.set_label(label, row[1], row[0], "field_fg", row[2])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.z_index = 1
		var box := Vector2(UIKit.screen_w() - SCREEN_MARGIN - left, 0.0)
		label.size.x = box.x - INFO_PAD.x * 2.0
		_boxes.add_child(label)
		label.size.y = label.get_minimum_size().y
		box.y = label.size.y + INFO_PAD.y * 2.0
		label.position = Vector2(left, y) + INFO_PAD
		_boxes.add_child(CardDetailPanel.make_glass(Vector2(left, y), box, UITheme.col("accent")))
		y += box.y + INFO_BOX_GAP
	_boxes.position.y = (UIKit.screen_h() - y + INFO_BOX_GAP) * 0.5


## The artist's name, bottom left, for art that has to be credited. "" hides it.
func _show_credit(artist: String) -> void:
	if _credit == null:
		_credit = Label.new()
		_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.add_child(_credit)
	_credit.visible = artist != ""
	if artist == "":
		return
	UIKit.set_label(_credit, "name", "Credit: " + artist, "chrome_fg", CREDIT_FONT)
	_credit.add_theme_color_override("font_color", Color.WHITE)
	_credit.reset_size()
	_credit.position = Vector2(SCREEN_MARGIN, UIKit.screen_h() - SCREEN_MARGIN - _credit.size.y)

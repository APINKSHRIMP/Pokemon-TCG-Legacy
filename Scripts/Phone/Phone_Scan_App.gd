extends PhoneApp

## Alexander's Scan app: choose an e-Card Pokemon you own, a light runs down its strip, and it tells you how it is
## and what it had for breakfast.

const ROW_H := 44.0
const CARD_TOP := 14.0
const BEAM := Color("7df0e2")
const BEAM_H := 5.0
const SCAN_TIME := 1.1
const NONE_TEXT := "You don't have any e-Card Pokémon yet. They're the ones with a strip down the side."
const FEELING := "FEELING: %s"
const BREAKFAST := "BREAKFAST: %s"
const NEW_MARK := "•  "

var _list := true
var _scroll := 0
var _scroller: ScrollContainer = null


func app_title() -> String:
	return "Scan"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Scan"]]


func open() -> void:
	super()
	_show_list()


func back() -> bool:
	if _list:
		return false
	_show_list()
	return true


func _show_list() -> void:
	_list = true
	set_title(app_title())
	new_page()
	var column := scroll_column(6)
	_scroller = body.get_child(0)
	var owned := CardScan.owned()
	var done := CardScan.scanned()
	text_label(column, "Scanned  %d / %d" % [done.size(), CardScan.facts().size()], 16, "field_fg", HORIZONTAL_ALIGNMENT_CENTER)
	if owned.is_empty():
		text_label(column, NONE_TEXT, 15, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	for who: String in owned:
		var known := who in done
		list_button(column, who if known else NEW_MARK + who, _scan.bind(who, str(owned[who])), "", "primary" if known else "secondary", ROW_H)
	focus_first()
	_scroller.set_deferred("scroll_vertical", _scroll)


func _scan(who: String, card_id: String) -> void:
	_scroll = _scroller.scroll_vertical
	_list = false
	set_title(who)
	new_page()
	var picture := TextureRect.new()
	picture.texture = load(DeckValidationHelper.card_image_path(card_id))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.material = CardFoil.material_for(picture.texture)
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	picture.size.y = body.size.y * 0.62
	picture.size.x = picture.size.y * picture.texture.get_width() / picture.texture.get_height()
	picture.position = Vector2((body.size.x - picture.size.x) * 0.5, CARD_TOP)
	body.add_child(picture)
	var glow := ColorRect.new()
	glow.color = Color(BEAM, 0.22)
	glow.size = Vector2(picture.size.x, 0.0)
	glow.position = picture.position
	glow.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(glow)
	var beam := ColorRect.new()
	beam.color = BEAM
	beam.size = Vector2(picture.size.x + 16.0, BEAM_H)
	beam.position = picture.position - Vector2(8.0, 0.0)
	beam.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(beam)
	var tween := beam.create_tween().set_parallel()
	tween.tween_property(beam, "position:y", picture.position.y + picture.size.y - BEAM_H, SCAN_TIME)
	tween.tween_property(glow, "size:y", picture.size.y, SCAN_TIME)
	await tween.finished
	if not is_instance_valid(beam):
		return
	beam.queue_free()
	glow.queue_free()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var words := VBoxContainer.new()
	words.position = Vector2(PAD, picture.position.y + picture.size.y + 12.0)
	words.size.x = body.size.x - PAD * 2.0
	words.add_theme_constant_override("separation", 6)
	body.add_child(words)
	var facts: Array = CardScan.facts()[who]
	text_label(words, FEELING % str(facts[0]).to_upper(), 16, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	text_label(words, BREAKFAST % facts[1], 17, "field_fg", HORIZONTAL_ALIGNMENT_CENTER)
	CardScan.note(who)

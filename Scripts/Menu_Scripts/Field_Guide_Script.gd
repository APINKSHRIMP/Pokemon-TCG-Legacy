extends CollectionScreen

## The field guide: every Pokémon in the game, and which of them the player has met.
##
## Look-only. Each tile has the big portrait and, small in the bottom-right, the species' overworld
## sprite. Met comes from the Nature guide: GameState.record_pokemon_met().

## How much of the tile the portrait is drawn at, and how far up it is nudged to clear the caption.
const PORTRAIT_FIT  := 0.80
const PORTRAIT_LIFT := 12.0

## The overworld sprite, as a share of the portrait, and its inset from the tile's corner.
const MINI_FRACTION := 0.20
const MINI_INSET    := Vector2(10.0, 26.0)
## Row 2 of a 4x4 overworld sheet is idle_right (OverworldPokemon.ROWS).
const MINI_ROW      := 2

## The caption band across the foot of the tile.
const CAPTION_H      := 30.0
const CAPTION_FONT   := 16
const CAPTION_BOTTOM := 8.0

const ZOOM_SIZE := Vector2(760.0, 760.0)
const ZOOM_LIFT := 40.0

## species basename -> met count.
var _met : Dictionary = {}


func _configure() -> void:
	title = "Field guide"
	show_all_text = "Show all Pokémon"
	show_less_text = "Show met only"
	none_text = "You haven't met any Pokémon yet. Keep an eye on the grass, the treetops and the sea."
	# 228 wide: a tile has to hold "019 RATTATA (ALOLAN)" across its foot.
	cell_base = Vector2(228.0, 228.0)
	scrollbar_room = 12.0
	_met = GameState.get_met_pokemon()


## Field_Guide_Sprites uses exactly the same species names as the overworld sheets.
func _list_items() -> Array:
	var species_list: Array = OverworldPokemonData.all_species()
	species_list.sort_custom(func(a, b):
		var da := OverworldPokemonData.dex_number(a)
		var db := OverworldPokemonData.dex_number(b)
		if da != db:
			return da < db
		return str(a).naturalnocasecmp_to(str(b)) < 0)
	return species_list


func _is_owned(item_name: String) -> bool:
	return _met.has(item_name)


func _owned_count() -> int:
	return _met.size()


func _build_tile(species: String, met: bool) -> Control:
	var portrait := load(OverworldPokemonData.field_guide_path(species)) as Texture2D
	if portrait == null:
		return null
	var tile := Control.new()
	tile.custom_minimum_size = cell
	tile.size = cell
	tile.set_meta("portrait", portrait)

	var slot := UIKit.make_slot(cell)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(slot)

	var art := _make_art(portrait, PORTRAIT_FIT)
	art.position.y -= PORTRAIT_LIFT
	tile.add_child(art)

	var mini := _make_mini_sprite(species, art.size.x * MINI_FRACTION)
	if mini != null:
		mini.position = cell - mini.size - MINI_INSET
		tile.add_child(mini)

	# Last, so it draws in front of both sprites.
	var caption := Label.new()
	UIKit.set_label(caption, "small_label", OverworldPokemonData.guide_label(species),
			"field_fg", CAPTION_FONT)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment   = VERTICAL_ALIGNMENT_CENTER
	caption.clip_text = true
	caption.position = Vector2(4.0, cell.y - CAPTION_H - CAPTION_BOTTOM)
	caption.size     = Vector2(cell.x - 8.0, CAPTION_H)
	tile.add_child(caption)

	if not met:   # a silhouette until it is met
		art.self_modulate = Color.BLACK
		if mini != null:
			mini.self_modulate = Color.BLACK
	return tile


func _zoom_art(tile: Control) -> Dictionary:
	return {"texture": tile.get_meta("portrait"), "max": ZOOM_SIZE * UIKit.item_scale(), "lift": ZOOM_LIFT,
		"filter": CanvasItem.TEXTURE_FILTER_NEAREST,
		"caption": OverworldPokemonData.guide_label(_name_of(tile))}


## Frame 0 of the idle_right row of the species' overworld sheet, drawn `target`
## pixels tall.
func _make_mini_sprite(species: String, target: float) -> TextureRect:
	var path := OverworldPokemonData.sheet_path(species)
	if not ResourceLoader.exists(path):
		return null
	var sheet := load(path) as Texture2D
	if sheet == null:
		return null

	# Every sheet is sliced by quarters — four of them are not 256x256, so the cell
	# size has to be derived rather than hardcoded to 64.
	var frame := Vector2(sheet.get_width() / 4.0, sheet.get_height() / 4.0)
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0.0, MINI_ROW * frame.y, frame.x, frame.y)
	atlas.filter_clip = true

	var scale_to : float = target / maxf(frame.x, frame.y)
	var disp := frame * scale_to

	var rect := TextureRect.new()
	rect.texture      = atlas
	rect.expand_mode  = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size         = disp
	rect.custom_minimum_size = disp
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

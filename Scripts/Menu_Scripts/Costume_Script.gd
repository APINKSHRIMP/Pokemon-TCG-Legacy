extends CollectionScreen

## The wardrobe: every trainer costume, the owned ones wearable, the rest as silhouettes.

const SPRITE_FOLDER := "res://Image_Assets/Character_Sprites/In_Battle_Sprites"
const SPRITE_FIT    := 0.84
const UNPICKED      := Color(0.8, 0.8, 0.8)
const ZOOM_SIZE     := Vector2(900.0, 1800.0)
## How fast the picked costume turns (rad/s).
const PICKED_SPIN   := 0.8

## Lower-cased costume filenames, as GameState stores them.
var _owned : Dictionary = {}


func _configure() -> void:
	title = "Costumes"
	show_all_text = "Show all costumes"
	save_key = "sprite"
	scrollbar_room = 24.0
	for costume in GameState.get_costumes():
		_owned[String(costume).to_lower()] = true


func _list_items() -> Array:
	var files: Array = GameState.list_asset_files(SPRITE_FOLDER).keys()
	files.sort()
	return files


func _is_owned(item_name: String) -> bool:
	return _owned.has(item_name.to_lower())


func _owned_count() -> int:
	return _owned.size()


func _build_tile(item_name: String, owned: bool) -> Control:
	var texture := SceneCache.cached_texture(SPRITE_FOLDER + "/" + item_name, "costume")
	if texture == null:
		return null
	var tile := Control.new()
	tile.custom_minimum_size = cell
	tile.size = cell
	var art := _make_art(UIKit.visible_sprite(texture), SPRITE_FIT)
	tile.add_child(art)
	# The dimming goes on the sprite, not the tile, or it would reach the selection ring too.
	if owned:
		art.modulate = UNPICKED
	else:
		art.self_modulate = Color.BLACK
	return tile


func _art_of(tile: Control) -> TextureRect:
	return tile.get_child(0) as TextureRect


func _zoom_art(tile: Control) -> Dictionary:
	return {"texture": _art_of(tile).texture, "max": ZOOM_SIZE,
		"credit": CreditsData.costume_artist(_name_of(tile))}


func _show_picked(tile: Control) -> void:
	var art := _art_of(tile)
	art.modulate = Color.WHITE
	_clear_ring(tile)
	var ring := UIKit.add_selection_ring_rect(tile, tile.get_global_rect())
	var room := Vector2.ONE * (UITheme.SEL_RING_PX + 2.0)
	ring.position = -room
	ring.size = tile.size + room * 2.0
	UIKit.strengthen_ring(ring)
	tile.set_meta("select_ring", ring)

	Spin3D.overlay_on(art, art.texture, null, "darken").spin_speed = PICKED_SPIN
	var glow := _start_pulse()
	glow.tween_property(art, "modulate", Color.WHITE * 1.1, 0.2)
	glow.tween_property(art, "modulate", Color.WHITE, 0.2)


func _show_unpicked(tile: Control) -> void:
	_art_of(tile).modulate = UNPICKED
	Spin3D.clear(_art_of(tile))
	_clear_ring(tile)


func _clear_ring(tile: Control) -> void:
	if not tile.has_meta("select_ring"):
		return
	var ring = tile.get_meta("select_ring")
	if is_instance_valid(ring):
		ring.queue_free()
	tile.remove_meta("select_ring")

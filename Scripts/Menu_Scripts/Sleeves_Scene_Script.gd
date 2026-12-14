extends CollectionScreen

## The sleeves: every card back, the owned ones pickable.

const SLEEVE_FOLDER       := "res://Image_Assets/Sleeves"         # full size, for the preview
const SLEEVE_SMALL_FOLDER := "res://Image_Assets/Sleeves/small"   # 412px tall, for the grid
const UNPICKED            := Color(0.8, 0.8, 0.8)
const PICKED_SCALE        := Vector2(1.1, 1.1)
const ZOOM_SIZE           := Vector2(1000.0, 980.0)

## Owned sleeve names, without an extension.
var _owned : Dictionary = {}


func _configure() -> void:
	title = "Sleeves"
	show_all_text = "Show all sleeves"
	save_key = "sleeve"
	cell_base = Vector2(234.0, 327.0)
	gap_base = Vector2(2.0, 2.0)
	inset = Vector2(15.0, 18.0)
	filter_btn_w = 320.0
	for sleeve in GameState.get_sleeves():
		_owned[String(sleeve)] = true


func _list_items() -> Array:
	var names: Array = []
	for f in GameState.list_asset_files(SLEEVE_SMALL_FOLDER):
		names.append(String(f).get_basename())
	names.sort()
	return names


func _is_owned(item_name: String) -> bool:
	return _owned.has(item_name)


func _owned_count() -> int:
	return _owned.size()


func _build_tile(item_name: String, owned: bool) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = cell
	tile.clip_contents = true
	if owned:
		var texture := SceneCache.cached_texture(SLEEVE_SMALL_FOLDER + "/" + item_name + ".webp", "sleeve")
		if texture == null:
			texture = _full_size(item_name)
		if texture == null:
			tile.free()
			return null
		tile.add_child(_make_art(texture, 1.0, true))
		tile.modulate = UNPICKED
	else:
		var slot := UIKit.make_slot(cell)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(slot)
	return tile


func _full_size(item_name: String) -> Texture2D:
	var path := SLEEVE_FOLDER + "/" + item_name + ".webp"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _zoom_art(tile: Control) -> Dictionary:
	var texture := _full_size(_name_of(tile))
	if texture == null:
		texture = (tile.get_child(0) as TextureRect).texture
	return {"texture": texture, "max": ZOOM_SIZE * UIKit.item_scale(),
		"credit": CreditsData.sleeve_artist(_name_of(tile))}


func _show_picked(tile: Control) -> void:
	tile.pivot_offset = tile.size / 2.0
	tile.modulate = Color.WHITE
	var pulse := _start_pulse()
	pulse.tween_property(tile, "modulate", Color.WHITE * 1.1, 0.2)
	pulse.parallel().tween_property(tile, "scale", PICKED_SCALE, 0.2)
	pulse.tween_property(tile, "modulate", Color.WHITE, 0.2)
	pulse.parallel().tween_property(tile, "scale", Vector2.ONE, 0.2)


func _show_unpicked(tile: Control) -> void:
	tile.modulate = UNPICKED
	tile.scale = Vector2.ONE

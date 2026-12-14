extends CollectionScreen

## The coin case: every coin, the owned ones pickable as the coin flipped in matches.

const COIN_FOLDER     := "res://Image_Assets/Coins"
const COIN_BACK_IMAGE := "Back Basic.webp"
const UNPICKED        := Color(0.8, 0.8, 0.8)
const ZOOM_SIZE       := Vector2(500.0, 500.0)
## How fast the picked coin turns (rad/s).
const PICKED_SPIN     := 0.96

var _owned   : Dictionary = {}
var _sparkle : CoinSparkle = null


func _configure() -> void:
	title = "Coin case"
	show_all_text = "Show all coins"
	save_key = "coin"
	cell_base = Vector2(100.0, 100.0)
	gap_base = Vector2(10.0, 10.0)
	inset = Vector2(26.0, 18.0)
	edge_room = 12.0
	filter_btn_w = 300.0
	for coin in GameState.get_coins():
		_owned[String(coin)] = true


func _list_items() -> Array:
	var files: Array = GameState.list_asset_files(COIN_FOLDER).keys()
	files.erase(COIN_BACK_IMAGE)   # the shared back, not a coin of its own
	files.sort()
	return files


func _is_owned(item_name: String) -> bool:
	return _owned.has(item_name)


func _owned_count() -> int:
	return _owned.size()


func _build_tile(item_name: String, owned: bool) -> Control:
	var rect := TextureRect.new()
	rect.custom_minimum_size = cell
	rect.size                = cell
	rect.stretch_mode        = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.expand_mode         = TextureRect.EXPAND_IGNORE_SIZE
	rect.pivot_offset        = cell / 2.0
	if owned:
		rect.texture = SceneCache.cached_texture(COIN_FOLDER + "/" + item_name, "coin")
		if rect.texture == null:
			rect.free()
			return null
		rect.modulate = UNPICKED
		if item_name in GameState.coin_walk_hide:
			rect.modulate.a = 0.0
	else:
		var slot := UIKit.make_slot(cell, true)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.add_child(slot)
	return rect


## Coins resize where they are, so a resize never rebuilds the case.
func _relayout_tiles() -> void:
	for tile: Control in grid.get_children():
		tile.pivot_offset = cell / 2.0
		for part in [tile] + tile.get_children():
			part.custom_minimum_size = cell
			part.size = cell


func _zoom_art(tile: Control) -> Dictionary:
	return {"texture": (tile as TextureRect).texture, "max": ZOOM_SIZE}


func _can_auto_select(item_name: String) -> bool:
	return not GameState.coin_walk_hide.any(func(hidden): return _same_item(String(hidden), item_name))


func _show_picked(tile: Control) -> void:
	var rect := tile as TextureRect
	rect.pivot_offset = cell / 2.0
	rect.modulate = Color.WHITE
	var spin := Spin3D.overlay_on(rect, rect.texture,
			SceneCache.cached_texture(COIN_FOLDER + "/" + COIN_BACK_IMAGE, "coin"))
	spin.spin_speed = PICKED_SPIN
	spin.front_rest_only = true
	var glow := _start_pulse()
	glow.tween_property(rect, "modulate", Color.WHITE * 1.1, 0.2)
	glow.tween_property(rect, "modulate", Color.WHITE, 0.2)
	_clear_sparkle()
	_sparkle = CoinSparkle.over(self, rect, _name_of(rect))


func _show_unpicked(tile: Control) -> void:
	tile.modulate = UNPICKED
	Spin3D.clear(tile)
	_clear_sparkle()


func _clear_sparkle() -> void:
	if _sparkle != null and is_instance_valid(_sparkle):
		_sparkle.queue_free()
	_sparkle = null


# ─── Olly's walkthrough ──────────────────────────────────────────────────────
# Olly's intro opens the coin case and "puts the coins in": the owned coins' tiles are hidden, then
# each coin appears large and faint and shrinks down into its slot.

const WALK_COIN_START_SCALE := 2.0
const WALK_COIN_TIME        := 0.8    # one coin's glide into its slot
const WALK_COIN_STAGGER     := 0.18   # the next coin sets off this long after the last


## Nothing is selected afterwards, and walkthrough_active stays on: Olly closes the screen himself.
func walkthrough_place_coins(coin_files: Array) -> void:
	walkthrough_active = true
	get_viewport().gui_release_focus()
	var rects: Array = []
	for tile in grid.get_children():
		if _name_of(tile) in coin_files:
			tile.modulate.a = 0.0
			rects.append(tile)
	await get_tree().process_frame
	var last: Tween = null
	for n in rects.size():
		var rect: TextureRect = rects[n]
		var fly := TextureRect.new()
		fly.texture = rect.texture
		fly.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fly.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fly.z_index = 300
		add_child(fly)
		fly.size = cell
		fly.pivot_offset = cell / 2.0
		fly.global_position = rect.global_position
		fly.scale = Vector2.ONE * WALK_COIN_START_SCALE
		fly.modulate = Color(UNPICKED, 0.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_interval(WALK_COIN_STAGGER * n)
		tw.chain().tween_property(fly, "scale", Vector2.ONE, WALK_COIN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(fly, "modulate:a", 1.0, WALK_COIN_TIME * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func():
			SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
			rect.modulate = UNPICKED
			fly.queue_free())
		last = tw
	if last != null:
		await last.finished

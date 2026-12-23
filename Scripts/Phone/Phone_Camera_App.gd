extends PhoneApp

## The way into the camera, and the photos taken with it: pick one to put it on the home screen.

const COLUMNS := 2
const THUMB_GAP := 8


func app_title() -> String:
	return "Camera"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Take photos / use as wallpaper"]]


func open() -> void:
	super()
	_show_page()


func _show_page() -> void:
	new_page()
	var column := scroll_column()
	list_button(column, "Take a photo", _take, "", "primary")
	if GameState.progress.get(PhonePhotos.WALLPAPER_KEY, false):
		list_button(column, "Remove wallpaper", _clear, "", "secondary", 38.0)
	var photos := PhonePhotos.list()
	text_label(column, "Choose a photo for your wallpaper:" if not photos.is_empty() else "Photos you take are saved in your Pictures folder.",
		14, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.mouse_filter = MOUSE_FILTER_PASS
	grid.add_theme_constant_override("h_separation", THUMB_GAP)
	grid.add_theme_constant_override("v_separation", THUMB_GAP)
	column.add_child(grid)
	focus_first()
	var w := (size.x - PAD * 2.0 - THUMB_GAP) / COLUMNS
	for path: String in photos:
		await get_tree().process_frame   # one a frame: full-size pictures take a moment to read
		if not is_instance_valid(grid) or not grid.is_inside_tree():
			return
		var image := PhonePhotos.load_photo(path)
		if image == null:
			continue
		var small: Image = image.duplicate()
		small.resize(int(w), int(w * image.get_height() / image.get_width()), Image.INTERPOLATE_BILINEAR)
		var b := TextureButton.new()
		b.texture_normal = ImageTexture.create_from_image(small)
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.mouse_filter = MOUSE_FILTER_PASS
		b.pressed.connect(_use.bind(path))
		grid.add_child(b)


func _take() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	var camera := PhoneCamera.new()
	camera.phone = phone
	phone.host.add_child(camera)
	await camera.tree_exited
	if is_inside_tree():
		_show_page()


func _use(path: String) -> void:
	var image := PhonePhotos.load_photo(path)
	if image == null:
		return
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	PhonePhotos.set_wallpaper(image)
	phone.refresh_wallpaper()
	phone.close_app()


func _clear() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
	PhonePhotos.clear_wallpaper()
	phone.refresh_wallpaper()
	_show_page()

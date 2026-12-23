class_name PhonePhotos
extends RefCounted

## The camera app's pictures: full-size PNGs in the computer's Pictures folder, and the phone's wallpaper,
## a small copy kept with the save.

const FOLDER_NAME := "Pokemon TCG Legacy"
const WALLPAPER_FILE := "Phone_Wallpaper.jpg"
const WALLPAPER_KEY := "phone_wallpaper"     ## true while the player's own photo is up
const WALLPAPER_SIZE := Vector2i(696, 912)


static func folder() -> String:
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pictures == "" or not DirAccess.dir_exists_absolute(pictures):
		return OS.get_user_data_dir().path_join("Photos")
	return pictures.path_join(FOLDER_NAME)


## Returns the path saved to, or "".
static func save(image: Image) -> String:
	if DirAccess.make_dir_recursive_absolute(folder()) != OK:
		return ""
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", " ")
	var path := folder().path_join("%s.png" % stamp)
	var n := 2
	while FileAccess.file_exists(path):
		path = folder().path_join("%s (%d).png" % [stamp, n])
		n += 1
	return path if image.save_png(path) == OK else ""


## Newest first.
static func list(limit: int = 12) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(folder()):
		return out
	for f in DirAccess.get_files_at(folder()):
		if f.get_extension().to_lower() == "png":
			out.append(folder().path_join(f))
	out.sort()
	out.reverse()
	return out.slice(0, limit)


static func load_photo(path: String) -> Image:
	var image := Image.new()
	return image if image.load(path) == OK else null


## The middle of the picture, cropped to the phone's screen.
static func set_wallpaper(image: Image) -> void:
	var copy: Image = image.duplicate()
	var shape := float(WALLPAPER_SIZE.x) / WALLPAPER_SIZE.y
	var crop := Vector2i(mini(copy.get_width(), int(copy.get_height() * shape)), mini(copy.get_height(), int(copy.get_width() / shape)))
	copy = copy.get_region(Rect2i((copy.get_size() - crop) / 2, crop))
	copy.resize(WALLPAPER_SIZE.x, WALLPAPER_SIZE.y, Image.INTERPOLATE_LANCZOS)
	copy.convert(Image.FORMAT_RGB8)
	if copy.save_jpg(_wallpaper_path(), 0.9) == OK:
		GameState.progress[WALLPAPER_KEY] = true
		GameState.save_progress()


static func clear_wallpaper() -> void:
	GameState.progress.erase(WALLPAPER_KEY)
	GameState.save_progress()


static func wallpaper() -> Texture2D:
	if not GameState.progress.get(WALLPAPER_KEY, false) or not FileAccess.file_exists(_wallpaper_path()):
		return null
	var image := load_photo(_wallpaper_path())
	return ImageTexture.create_from_image(image) if image != null else null


static func _wallpaper_path() -> String:
	return GameState.slot_folder(GameState.current_slot) + WALLPAPER_FILE

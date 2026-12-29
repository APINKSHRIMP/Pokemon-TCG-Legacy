extends PhoneApp

## Swapping between the two players of the save (SecondPlayer): who you are now, who you could be, and where they are.

const FACE_H := 170.0
const PASSPORT := "res://Scenes/Intro_And_Animation_Scenes/Passport_Scene.tscn"
const NOBODY := "Chapter 3 is somebody else's story.\n\nYou'll play as them until it's finished, and after that you can swap back and forth here. Everything you've got stays exactly where it is."
const HERE := "You're %s."
const THERE := "%s is in %s."


func app_title() -> String:
	return "Swap"


func hints() -> Array:
	return [["accept", "Swap"]]


func open() -> void:
	super()
	new_page()
	var column := scroll_column(10)
	if not SecondPlayer.exists():
		text_label(column, NOBODY, 17, "field_fg", HORIZONTAL_ALIGNMENT_CENTER)
		list_button(column, "Start chapter 3", _begin, "", "primary", 56.0)
		focus_first()
		return
	var other := SecondPlayer.other()
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 10)
	column.add_child(pair)
	_person(pair, GameState.current_data(), HERE % str(GameState.current_data().get("name", "")), false)
	_person(pair, other, THERE % [other["name"], WorldMap.place_name(other["map"])], true)
	list_button(column, "Swap to %s" % other["name"], _swap, "", "primary", 56.0)
	focus_first()


func _person(pair: Control, who: Dictionary, words: String, away: bool) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	pair.add_child(column)
	var face := TextureRect.new()
	face.texture = UIKit.visible_sprite(load("%s/%s.webp" % [GameState.COSTUME_ASSET_FOLDER, who["sprite"]]))
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size.y = FACE_H
	face.mouse_filter = MOUSE_FILTER_IGNORE
	if away:
		face.modulate = Color(0.62, 0.66, 0.74)
	column.add_child(face)
	text_label(column, words, 15, "field_mute" if away else "field_fg", HORIZONTAL_ALIGNMENT_CENTER)


func _begin() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	phone.after_close = func() -> void: SceneCache.change_scene(PASSPORT)
	phone.put_away()


func _swap() -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_gamemode_select)
	phone.after_close = SecondPlayer.swap
	phone.put_away()

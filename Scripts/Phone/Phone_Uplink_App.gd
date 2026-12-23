extends PhoneApp

## Bill's Uplink: three spaces for Pokémon, and a button each to send them in or bring them out.

const ROW_H := 74.0
const HEART := 14.0
const AffectionHearts := preload("res://Scripts/Global_Scripts/Affection_Hearts.gd")


func app_title() -> String:
	return "Uplink"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Send or bring out"]]


func open() -> void:
	super()
	_fill()


func _fill() -> void:
	new_page()
	var column := scroll_column(8)
	var inside := PokemonStorage.stored()
	text_label(column, "Stored  %d / %d" % [inside.size(), PokemonStorage.SLOTS], 16)
	for id in inside:
		_row(column, str(id), _bring_out.bind(str(id)), "primary")
	for i in PokemonStorage.SLOTS - inside.size():
		_empty_space(column)
	var outside := PokemonStorage.candidates()
	text_label(column, _outside_title(outside), 16)
	for id in outside:
		_row(column, str(id), _send_in.bind(str(id)), "secondary")
	focus_first()


func _outside_title(outside: Array) -> String:
	if outside.is_empty():
		return "You don't have a Pokémon with you."
	return "With you and at home" if Travel.in_harbour() else "With you"


func _row(parent: Control, id: String, on_press: Callable, variant: String) -> void:
	var b := list_button(parent, "", on_press, "", variant, ROW_H)
	b.add_child(_standing(id))
	var ink := "btn_primary_fg" if variant == "primary" else "field_fg"
	var name_label := text_label(b, PokemonHome.name_of(id), 18, ink)
	name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_label.position = Vector2(ROW_H + 6.0, 10.0)
	var hearts := Hearts.new()
	hearts.level = PokemonAffection.level(id)
	hearts.position = Vector2(ROW_H + 6.0, 44.0)
	hearts.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(hearts)


## The Pokémon as it stands on the map, facing the player.
func _standing(id: String) -> TextureRect:
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.mouse_filter = MOUSE_FILTER_IGNORE
	face.position = Vector2(6.0, 5.0)
	face.size = Vector2(ROW_H - 10.0, ROW_H - 10.0)
	var path := PokemonHome.portrait_path(id)
	if ResourceLoader.exists(path):
		var frame := AtlasTexture.new()
		frame.atlas = load(path)
		frame.region = Rect2(Vector2.ZERO, frame.atlas.get_size() / 4.0)
		face.texture = frame
	return face


func _empty_space(parent: Control) -> void:
	var space := PanelContainer.new()
	space.custom_minimum_size.y = ROW_H
	space.mouse_filter = MOUSE_FILTER_PASS
	var look := StyleBoxFlat.new()
	look.bg_color = Color(1, 1, 1, 0.05)
	look.border_color = Color(1, 1, 1, 0.18)
	look.set_border_width_all(2)
	look.set_corner_radius_all(12)
	space.add_theme_stylebox_override("panel", look)
	parent.add_child(space)
	text_label(space, "Empty", 15, "field_mute", HORIZONTAL_ALIGNMENT_CENTER).size_flags_vertical = SIZE_SHRINK_CENTER


func _send_in(id: String) -> void:
	if not PokemonStorage.has_room() or PokemonCare.is_leaving(id):
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		return
	SoundManagerScript.play_cry(PokemonHome.species_of(id))
	PokemonStorage.deposit(id)
	_fill()


func _bring_out(id: String) -> void:
	SoundManagerScript.play_cry(PokemonHome.species_of(id))
	PokemonStorage.withdraw(id)
	_fill()


class Hearts extends Control:
	const COUNT := 7
	var level := 0

	func _draw() -> void:
		for n in COUNT:
			draw_colored_polygon(AffectionHearts.heart_points(Vector2(n * 18.0, 0.0), HEART),
				AffectionHearts.FILL if n < level else Color(1, 1, 1, 0.22))

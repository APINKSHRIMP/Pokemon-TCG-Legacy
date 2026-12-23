extends PhoneApp

## The box of dolls. At home, choosing one puts the phone away and lets the player stand it somewhere;
## choosing one that is already out brings it back.

const ROW_H := 58.0
const AWAY_TEXT := "Your dolls are in their box at home. You can put them out when you're back."


func app_title() -> String:
	return "Dolls"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Put out or away"]]


func open() -> void:
	super()
	_fill()


func _fill() -> void:
	new_page()
	var column := scroll_column(8)
	var at_home := PokemonHome.in_house(MapManager._map_scene_path)
	if not at_home:
		text_label(column, AWAY_TEXT, 15, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	for doll: String in Dolls.owned():
		var out := Dolls.is_out(doll)
		var b := list_button(column, doll, _choose.bind(doll), "", "primary" if out else "secondary", ROW_H)
		b.disabled = not at_home
		var art := TextureRect.new()
		art.texture = Dolls.texture(doll)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.position = Vector2(8.0, 5.0)
		art.size = Vector2(48.0, 48.0)
		b.add_child(art)
	focus_first()


func _choose(doll: String) -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	if Dolls.is_out(doll):
		Dolls.pick_up(doll)
		_fill()
		return
	phone.after_close = DollPlacer.start.bind(phone.host, phone.player, doll)
	phone.put_away()

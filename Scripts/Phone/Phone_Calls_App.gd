extends PhoneApp

## Ring somebody. Whether they pick up, and what they say, is PhoneContacts.

const NOBODY := "You don't have anybody's number yet."
const RING_TIME := 1.6
const NO_ANSWER_HOLD := 1.6

var _calling := false


func app_title() -> String:
	return "Calls"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Call"]]


func open() -> void:
	super()
	_show_list()


func _show_list() -> void:
	new_page()
	set_title(app_title())
	var column := scroll_column()
	if PhoneContacts.numbers().is_empty():
		text_label(column, NOBODY, 15, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	for who: String in PhoneContacts.numbers():
		list_button(column, who, _ring.bind(who), String(PhoneContacts.info(who).get("pill_sprite", "")), "secondary", 58.0)
	focus_first()


func app_input(event: InputEvent) -> bool:
	return _calling and not event is InputEventMouseMotion


func _ring(who: String) -> void:
	if _calling:
		return
	_calling = true
	var look := PhoneContacts.info(who)
	new_page()
	var face := portrait(String(look.get("pill_sprite", "")), 150.0)
	face.position = Vector2((size.x - 150.0) * 0.5, 60.0)
	body.add_child(face)
	var line := text_label(body, "Calling %s..." % who, 20, "field_fg", HORIZONTAL_ALIGNMENT_CENTER)
	line.position = Vector2(0.0, 235.0)
	line.size.x = size.x
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_connecting)
	var at := PhoneContacts.where_is(who)
	var says := PhoneContacts.reply(who, at)
	await get_tree().create_timer(RING_TIME).timeout
	if not is_inside_tree():
		return
	if not says.is_empty():
		look["lines"] = says
		MapManager.begin_player_call(phone, look)
		return
	if at["node"] != null and _close_by(at["node"]):
		MapManager.begin_player_call(phone, {}, at["node"])
		return
	line.text = "...\nThere was no answer."
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_phone_disconnecting)
	await get_tree().create_timer(NO_ANSWER_HOLD).timeout
	if is_inside_tree():
		_calling = false
		_show_list()


## In the same room, or near enough to be seen on screen.
func _close_by(them: Node2D) -> bool:
	return them.get_viewport_rect().has_point(them.get_global_transform_with_canvas().origin)

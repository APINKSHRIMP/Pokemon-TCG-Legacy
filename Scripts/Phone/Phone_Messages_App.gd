extends PhoneApp

## Every call the player has had, as texts: a list of people, then the conversation, newest at the bottom.

const NEW_MARK := "%s  (%d new)"

var _reading: String = ""


func app_title() -> String:
	return "Messages"


func hints() -> Array:
	return [["move", "Choose / scroll"], ["accept", "Read"]]


func open() -> void:
	super()
	_show_people()


func back() -> bool:
	if _reading == "":
		return false
	_show_people()
	return true


func app_input(event: InputEvent) -> bool:
	var dir := UIInput.nav_direction(event)
	if _reading == "" or dir.y == 0:
		return false
	(body.get_child(0) as ScrollContainer).scroll_vertical += dir.y * 90
	return true


func _show_people() -> void:
	_reading = ""
	new_page()
	set_title(app_title())
	var column := scroll_column()
	var people := PhoneLog.senders()
	if people.is_empty():
		text_label(column, "No messages yet.", 16, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	for who: String in people:
		var fresh := PhoneLog.unread(who)
		list_button(column, NEW_MARK % [who, fresh] if fresh > 0 else who, _read.bind(who), sprite_of(who),
			"primary" if fresh > 0 else "secondary", 58.0)
	focus_first()


static func sprite_of(who: String) -> String:
	return String(PhoneContacts.info(who).get("pill_sprite", ""))


func _read(who: String) -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	_reading = who
	PhoneLog.mark_read(who)
	new_page()
	set_title(who)
	var column := scroll_column(6)
	var last_stamp := ""
	for m: Dictionary in PhoneLog.from(who):
		var stamp := "Day %d, %s" % [int(m["day"]), m["time"]]
		if stamp != last_stamp:
			text_label(column, stamp, 13, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
			last_stamp = stamp
		column.add_child(_bubble(String(m["text"])))
	await get_tree().process_frame
	await get_tree().process_frame
	if _reading == who and is_inside_tree():
		var scroll := body.get_child(0) as ScrollContainer
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _bubble(text: String) -> Control:
	var row := MarginContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.add_theme_constant_override("margin_right", 44)
	var panel := PanelContainer.new()
	panel.mouse_filter = MOUSE_FILTER_PASS
	var box := StyleBoxFlat.new()
	box.bg_color = UITheme.col("btn_primary_top")
	box.set_corner_radius_all(12)
	box.corner_radius_bottom_left = 3
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	box.content_margin_top = 7.0
	box.content_margin_bottom = 7.0
	panel.add_theme_stylebox_override("panel", box)
	row.add_child(panel)
	text_label(panel, text, 15, "btn_primary_fg")
	return row

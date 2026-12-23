extends PhoneApp

## The arcade: a list of small games with the best score for each, played inside the phone.
## Best scores live in GameState.progress["phone_scores"] = {game id: score}.

const SCORES_KEY := "phone_scores"
const GAMES := [
	{"id": "drop",  "name": "Poké Drop",     "script": "res://Scripts/Phone/Phone_Game_Drop.gd"},
	{"id": "zubat", "name": "Zubat Cave",    "script": "res://Scripts/Phone/Phone_Game_Zubat.gd"},
	{"id": "stack", "name": "Slowpoke Stack", "script": "res://Scripts/Phone/Phone_Game_Stack.gd"},
]
const RETRY_DELAY := 0.45     ## a press meant for the game does not start the next one

var _game: PhoneGame = null
var _panel: Control = null
var _over_for := 0.0


func app_title() -> String:
	return "Games"


func hints() -> Array:
	return _game.hints() if _game != null else [["move", "Choose"], ["accept", "Play"]]


static func best(id: String) -> int:
	return int(GameState.progress.get(SCORES_KEY, {}).get(id, 0))


func open() -> void:
	super()
	_show_list()


func _show_list() -> void:
	_game = null
	_panel = null
	new_page()
	set_title(app_title())
	var column := scroll_column(10)
	for g: Dictionary in GAMES:
		list_button(column, g["name"], _play.bind(g), "", "primary", 58.0)
		text_label(column, "Best: %d" % best(g["id"]), 15, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
	phone.refresh_hints()
	focus_first()


func back() -> bool:
	if _game == null:
		return false
	_show_list()
	return true


func app_input(event: InputEvent) -> bool:
	if _game == null:
		return false
	if UIInput.is_cancel(event) or UIInput.is_pause(event):
		return false
	if _game.over:
		var again: bool = UIInput.is_accept(event) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		if again and _over_for >= RETRY_DELAY and not _on_back_button(event):
			_play(_game.entry)
			return true
		return not event is InputEventMouse
	if event is InputEventMouse and _on_back_button(event):
		return false
	_game.game_input(event)
	return not event is InputEventMouseMotion


func _on_back_button(event: InputEvent) -> bool:
	return event is InputEventMouse and (_back_button.get_global_rect().has_point(event.position)
		or phone._close_x.get_global_rect().has_point(event.position))


func _process(delta: float) -> void:
	if _game == null:
		return
	if not _game.over:
		set_title("%d" % _game.score)
		return
	_over_for += delta
	if _panel == null:
		_show_result()


func _play(g: Dictionary) -> void:
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
	new_page()
	_panel = null
	_over_for = 0.0
	_game = (load(g["script"]) as GDScript).new()
	_game.entry = g
	_game.size = body.size
	_game.clip_contents = true
	body.add_child(_game)
	phone.refresh_hints()
	var focus := get_viewport().gui_get_focus_owner()
	if focus != null:
		focus.release_focus()


func _show_result() -> void:
	var id: String = _game.entry["id"]
	var record: bool = _game.score > best(id)
	if record:
		var scores: Dictionary = GameState.progress.get(SCORES_KEY, {})
		scores[id] = _game.score
		GameState.progress[SCORES_KEY] = scores
		GameState.save_progress()
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_reward_received if record and _game.score > 0 else SoundManagerScript.SFX_minus_select)
	_panel = Control.new()
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.size = body.size
	body.add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.size = body.size
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.add_child(dim)
	var y := 90.0
	for row in [["New best!" if record else "Game over", 28], [str(_game.score), 56], ["Best: %d" % best(id), 18], ["%s to play again" % Phone.key_name("accept"), 16]]:
		var l := text_label(_panel, row[0], row[1], "field_fg", HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.position = Vector2(0.0, y)
		l.size.x = body.size.x
		y += float(row[1]) * 1.3 + 14.0

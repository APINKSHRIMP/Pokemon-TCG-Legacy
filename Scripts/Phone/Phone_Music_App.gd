extends PhoneApp

## Plays any of the game's music over this map until the next map loads or a match starts.
## The songs are listed under the games they come from.

const UNUSED_PREFIX := "UNUSED - "


func app_title() -> String:
	return "Music"


func hints() -> Array:
	return [["move", "Choose"], ["accept", "Play"]]


func open() -> void:
	super()
	_show_tracks()


func _show_tracks() -> void:
	new_page()
	var playing: String = SoundManagerScript.phone_track
	var column := scroll_column(5)
	var stop := list_button(column, "Back to the usual music", _play.bind(""), "", "primary" if playing == "" else "secondary", 40.0)
	var current: Button = stop
	var games := _songs_by_game()
	for game: String in SoundManagerScript.BGM_GAME_NAMES.values():
		if not games.has(game):
			continue
		var songs: Dictionary = games[game]
		text_label(column, game, 14, "field_mute", HORIZONTAL_ALIGNMENT_CENTER)
		var titles := songs.keys()
		titles.sort()
		for title: String in titles:
			var track: String = songs[title]
			var b := list_button(column, title, _play.bind(track), "", "primary" if track == playing else "secondary", 40.0)
			if track == playing:
				current = b
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(current):
		return
	(body.get_child(0) as ScrollContainer).ensure_control_visible(current)
	if UIKit.nav_active():
		current.grab_focus()


## Game -> {song title: track}. A song two places share is listed once.
func _songs_by_game() -> Dictionary:
	var games := {}
	for track in SoundManagerScript.list_bgm():
		if track.begins_with(UNUSED_PREFIX):
			continue
		var songs: Dictionary = games.get_or_add(SoundManagerScript.bgm_game_name(track), {})
		songs.get_or_add(SoundManagerScript.bgm_song_name(track), track)
	return games


func _play(track: String) -> void:
	SoundManagerScript.phone_track = track
	var map := get_tree().current_scene
	if map.has_method("_start_map_bgm"):
		map._start_map_bgm()
	_show_tracks()

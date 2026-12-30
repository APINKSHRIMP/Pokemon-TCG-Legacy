class_name MirrorCutscene
extends Cutscene
## Talking to the reflection in the hotel's fourth room: a match against yourself, and the grey coming off the
## glass once you win it.

const FINALLY := "Finally..."
const ASK := "Play against your reflection?"
const AFTER := "(You lift your left hand. So does the mirror.)"
const BATTLE_LINES := {"first_win_text": "...", "rematch_win_text": "...", "loss_text": "..."}
const BACK_FROM_MATCH := 0.8
const HUSH := 0.7
const BURST_SFX := "res://Audio/SFX/Evolve.ogg"

var glass: MirrorGlass = null


func _reflection() -> Dictionary:
	return {"name": GameState.get_player_name(), "sprite": str(GameState.current_data().get("sprite", "")), "colour": "grey"}


func run() -> void:
	await _line_up()
	if not GameState.has_flag(MirrorMatch.MET_FLAG):
		await say(_reflection(), FINALLY)
		GameState.set_flag(MirrorMatch.MET_FLAG)
	if not await ask({}, ASK):
		close_box()
		finish()
		return
	close_box()
	GameState.save_current_location(map.get_scene_path(), player.position)
	var overrides := MirrorMatch.as_you_are()
	overrides.merge(BATTLE_LINES)
	MapManager.start_forced_battle(CharacterSchedule.merge_constants({"name": MirrorMatch.OPPONENT}, "opponents", MirrorMatch.OPPONENT), overrides)


func after_match() -> void:
	var won := str(GameState.progress[MirrorMatch.RESULT_KEY]) == "won"
	await _line_up()
	while MatchTransition.is_returning():
		await get_tree().process_frame
	await wait(BACK_FROM_MATCH)
	if won:
		SoundManagerScript.fade_out_bgm(HUSH)
		await wait(HUSH)
		SoundManagerScript.play_sfx_from_path(BURST_SFX)
		await glass.burst()
		GameState.set_flag(MirrorMatch.MENDED_FLAG)
		await wait(HUSH)
		await say({}, AFTER)
		close_box()
		SoundManagerScript.play_bgm(SoundManagerScript.BGM_HOTEL)
	GameState.progress.erase(MirrorMatch.RESULT_KEY)
	finish()


func _line_up() -> void:
	var centre: Vector2 = map.get_node("Centre").global_position
	await player_walk_to(centre)
	player_face("up")

class_name MirrorCutscene
extends Cutscene
## Talking to the reflection in the hotel's fourth room: a match against yourself, and the grey coming off the
## glass once you win it.

const FIRST := [
	"Oh, good. You've stopped moving. Do you know how hard it is to walk the other way to somebody?",
	"I've been in here since you picked up your first deck. It's very dull. There are two boxes. I've named them.",
	"Same deck. Same coin. Same name. One of us has got it the wrong way round, and I'd really like it to be you.",
]
const AGAIN := ["You're back. So am I. Obviously."]
const ASK := "Shall we find out which one of us is the reflection?"
const NO := "No hurry. I'll be here for as long as you are."
const LOST := [
	"There. I'm me, and you're the one in the glass.",
	"...You're about to walk off, though, aren't you? And I'll have to go with you. Come back and argue about it.",
]
const WON := [
	"Oh.",
	"It was me. I'm the reflection.",
	"That's a relief, if I'm honest. Being you looked like a lot of work. Hold still, [NAME]. I think I've got it.",
]
const AFTER := "You lift your left hand. So does the mirror."
const BATTLE_LINES := {
	"first_win_text": "...Huh. You did what I'd have done. But first.",
	"rematch_win_text": "...Huh. You did what I'd have done. But first.",
	"loss_text": "I knew what you'd do. I was about to do it.",
}
const BACK_FROM_MATCH := 0.8
const HUSH := 0.7
const BURST_SFX := "res://Audio/SFX/Evolve.ogg"

var glass: MirrorGlass = null


func _me() -> Dictionary:
	return {"name": GameState.get_player_name(), "sprite": str(GameState.current_data().get("sprite", "")), "colour": "grey"}


func run() -> void:
	await _line_up()
	await say_all(_me(), AGAIN if GameState.has_flag(MirrorMatch.MET_FLAG) else FIRST)
	GameState.set_flag(MirrorMatch.MET_FLAG)
	if not await ask(_me(), ASK):
		await say(_me(), NO)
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
	await say_all(_me(), WON if won else LOST)
	close_box()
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

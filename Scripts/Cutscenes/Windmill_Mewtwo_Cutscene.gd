extends Cutscene

# ============================================================
# WINDMILL — Mewtwo's arrival, and the night after his match
# ============================================================
# run_arrival():     "MEWTWO" + his cry -> he beams in on the twinkle -> the match.
# run_after_match(): "MEW" + his cry -> he beams away for good -> the player passes out ->
#                    "The next morning..." -> waking up in bed. The same for a win or a loss.
# ============================================================

const Bedroom := preload("res://Scripts/Map_Scripts/Player_House_Upstairs.gd")

const MEWTWO_NAME := "Mewtwo"
const CRY := "150_Mewtwo"
const ARRIVAL_LINE := "MEWTWO"
const LAST_WORD := "MEW"
const TELEPORT_SFX := "res://Audio/SFX/Attacks/Teleport.ogg"
const FX_Z := 5

const BEFORE_TELEPORT := 0.3
const BEFORE_MATCH := 0.6
const BACK_FROM_MATCH := 0.8
const AFTER_VANISH := 0.9

## Passing out: [how dark, seconds to get there], each wave deeper than the last.
const FAINT_WAVES := [
	[0.35, 0.7], [0.0, 0.7],
	[0.55, 0.8], [0.1, 0.7],
	[0.75, 0.9], [0.2, 0.7],
	[0.92, 1.0], [0.4, 0.6],
	[1.0, 1.3],
]
const BLACK_PAUSE := 1.5

## Where he stands, global.
var spot: Vector2 = Vector2.ZERO


func run_arrival(twinkle: Node2D) -> void:
	player_face_position(spot)
	var who := speaker_for(MEWTWO_NAME)
	SoundManagerScript.play_cry(CRY, 1.0, true)
	await say(who, ARRIVAL_LINE)
	close_box()
	await wait(BEFORE_TELEPORT)
	twinkle.queue_free()
	var mewtwo := spawn(MEWTWO_NAME, str(who["sprite"]), spot)
	await _teleport(mewtwo, true)
	await wait(BEFORE_MATCH)
	var entry := CharacterSchedule.find_opponent("Windmill", MEWTWO_NAME,
			GameState.get_date(), GameState.get_time(), MapManager.evaluate_condition)
	MapManager.start_forced_battle(entry, {
		"result_key": GameState.MEWTWO_RESULT_KEY,
		"no_time_advance": true,
	})


func run_after_match() -> void:
	if not GameState.has_flag(GameState.MEWTWO_VANISHED_FLAG):
		var who := speaker_for(MEWTWO_NAME)
		var mewtwo := spawn(MEWTWO_NAME, str(who["sprite"]), spot)
		player_face_position(spot)
		while MatchTransition.is_returning():
			await get_tree().process_frame
		await wait(BACK_FROM_MATCH)
		SoundManagerScript.play_cry(CRY, 1.0, true)
		await say(who, LAST_WORD)
		close_box()
		GameState.set_flag(GameState.MEWTWO_VANISHED_FLAG)
		await wait(BEFORE_TELEPORT)
		await _teleport(mewtwo, false)
	await wait(AFTER_VANISH)
	await _pass_out()


func _teleport(mewtwo: CutsceneActor, arriving: bool) -> void:
	SoundManagerScript.play_sfx_from_path(TELEPORT_SFX)
	var fx := FishTeleport.fire_animated(map, mewtwo.animated_sprite, FX_Z, arriving)
	if fx != null:
		await fx.finished


func _pass_out() -> void:
	GameState.going_to_bed = true   # no clock until the player wakes up
	_ensure_fade_sheet()
	for wave in FAINT_WAVES:
		SoundManagerScript.fade_bgm(1.0 - float(wave[0]), float(wave[1]))
		var tween := create_tween()
		tween.tween_property(_fade_rect, "color:a", float(wave[0]), float(wave[1])) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tween.finished
	SoundManagerScript.stop_bgm()
	SoundManagerScript.stop_cry()
	get_tree().call_group(BaseMapScene.MAP_AMBIENCE_GROUP, "silence", 0.0)
	await wait(BLACK_PAUSE)
	await map.show_next_morning(_fade_layer)
	# The night passes only now, so a quit before this point comes back to the passing out.
	Bedroom.settle_before_sleep()
	Bedroom.pass_night()
	SceneCache.change_scene(Bedroom.SCENE_PATH)

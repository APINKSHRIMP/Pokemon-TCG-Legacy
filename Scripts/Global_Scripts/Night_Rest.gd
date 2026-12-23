class_name NightRest
extends RefCounted
## What a night's sleep does, wherever the bed is.

const TOO_EARLY_TEXT := {
	"Morning":   "I've only just woken up, I'm not getting back in bed now!",
	"Afternoon": "I'd love an afternoon nap... but I'd end up sleeping for hours...",
	"Evening":   "Nothing wrong with an early night but it's far too early to go to sleep now!",
}
const BEDTIME_SFX := "res://Audio/SFX/Goodnight.ogg"


## Just before the night: everyone is paid their hours up to bedtime; the night they sleep
## through does not count, but a night in a bed is worth GAIN_PER_NIGHT_IN_BED.
static func settle() -> void:
	PokemonAffection.credit_hours()
	PokemonCare.credit_hunger()   # HUNGER (and being ignored) stop for the night too
	PokemonAffection.credit_night_in_bed()


## Moves on to the next day; the player wakes in `scene_path` at `at`.
static func pass_night(scene_path: String, at: Vector2) -> void:
	GameState.save_menu_return_state(scene_path, at, "down")
	GameState.sleep_until_next_day()
	PokemonAffection.start_all_clocks()
	PokemonCare.restart_hunger_clocks()
	PokemonSitter.new_day()
	GameState.sleep_wakeup_fade = true


static func play_bedtime_tune() -> void:
	SoundManagerScript.stop_bgm()
	if ResourceLoader.exists(BEDTIME_SFX):
		SoundManagerScript.play_sfx_from_path(BEDTIME_SFX)

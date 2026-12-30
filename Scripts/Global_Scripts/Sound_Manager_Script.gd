extends Node

# ============================================================
# SOUND MANAGER - Autoload Singleton
# ============================================================
# Handles all audio playback: SFX (one-shot) and BGM (looping).
#
# Every sound in the game is routed through one of three audio buses created at boot by
# _ensure_buses() — MUSIC_BUS for anything looping in the background, SFX_BUS for one-shots, and
# AUDITION_BUS for the debug music preview.
#
# AUDITION_BUS is deliberately NOT wired to either slider: the debug character editor's PLAY button
# has to stay audible while the music slider is muted, which is exactly what you want when picking
# opponent tracks with the overworld loop silenced.
#
# The buses are built in code rather than in a default_bus_layout.tres so there is no resource file
# to keep in sync with this script.
# ============================================================

# ─── Audio buses ─────────────────────────────────────────────────────────────

const MUSIC_BUS    := "Music"
const SFX_BUS      := "SFX"
## Overworld Pokémon cries, with their own Options slider (GameState.set_cries_volume).
const CRIES_BUS    := "Cries"
const AUDITION_BUS := "Audition"

# Matches the default music volume so a track sounds in the preview roughly the way it will in a
# match.
const AUDITION_VOLUME := 0.8

# The player-facing volume, 0.0 - 1.0, is converted to decibels with linear_to_db(): 1.0 = 0 dB
# (untouched), 0.5 = -6 dB, 0.1 = -20 dB.
func _ready() -> void:
	_ensure_buses()

# Creates the Music, SFX and Audition buses if they don't exist yet.
func _ensure_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS, CRIES_BUS, AUDITION_BUS]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
		# The audition bus has no slider behind it, so its level is set once, here.
		if bus_name == AUDITION_BUS:
			AudioServer.set_bus_volume_db(idx, linear_to_db(AUDITION_VOLUME))

# Sets one bus to a 0.0 - 1.0 level.
func set_bus_volume(bus_name: String, linear: float) -> void:
	_ensure_buses()
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		push_warning("SoundManager: unknown audio bus '" + bus_name + "'")
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, linear <= 0.0)
	if linear > 0.0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))

# --- Preloaded SFX constants ---
const SFX_attack_sound = preload("res://Audio/SFX/attack_sound.ogg")
const SFX_coin_flip_sound = preload("res://Audio/SFX/coin_flip_sound.ogg")
# Placeholder: a copy of coin_flip_sound until the real landing sound is dropped in over it.
const SFX_coin_land_sound = preload("res://Audio/SFX/coin_land_sound.ogg")
const SFX_knockout_sound = preload("res://Audio/SFX/knockout_sound.ogg")
const SFX_select_button = preload("res://Audio/SFX/select_button.ogg")
const SFX_evolve_sound = preload("res://Audio/SFX/Evolve.ogg")
const SFX_trainer_sound = preload("res://Audio/SFX/trainer_sound.ogg")
const SFX_damage_sound = preload("res://Audio/SFX/damage_sound.ogg")
const SFX_status_sound = preload("res://Audio/SFX/status_sound.ogg")
const SFX_energy_sound = preload("res://Audio/SFX/EnergyAttached.ogg")
const SFX_card_draw_sound = preload("res://Audio/SFX/card_draw_sound_v2.ogg")
const SFX_poison_sound = preload("res://Audio/SFX/poison_sound.ogg")
const SFX_heal_sound = preload("res://Audio/SFX/heal_sound.ogg")

const SFX_plus_select = preload("res://Audio/SFX/plus_select.ogg")
const SFX_minus_select = preload("res://Audio/SFX/minus_select.ogg")
const SFX_gamemode_select = preload("res://Audio/SFX/gamemode_select_sound.ogg")

const SFX_battle_start = preload("res://Audio/SFX/battle_start.ogg")
## The match intro's sting at DOUBLE SPEED, same pitch (time-stretched offline, 7.0s -> 3.5s),
## so it has died away by the time the decks arrive.
const SFX_battle_start_fast = preload("res://Audio/SFX/battle_start_fast.ogg")
const SFX_battle_win = preload("res://Audio/SFX/battle_win_sound.ogg")
const SFX_battle_loss = preload("res://Audio/SFX/battle_loss_sound.ogg")

const SFX_taxi_intro = preload("res://Audio/SFX/Taxi_intro.ogg")
const SFX_taxi_out   = preload("res://Audio/SFX/Taxi_out.ogg")

# Celebration sting for the Gym Plaza coin flipper's five-heads win.
const SFX_confetti_applause = preload("res://Audio/SFX/confetti applause.ogg")

# Overworld "You received..." notice and reveal: every MapManager gift, plus the two
# notices with no gift overlay (Medal of Elders, TCG Tracker App).
const SFX_gift_received = preload("res://Audio/SFX/GiftReceived.ogg")
# End-of-match reward reveal (coin, card, costume, sleeve, pack), once per reward.
const SFX_reward_received = preload("res://Audio/SFX/RewardReceived.ogg")

# Phone call one-shots: Connecting as the phone rises into view, Disconnecting as the screen
# slides back over the caller at hang-up.
const SFX_phone_connecting    = preload("res://Audio/SFX/PhoneConnecting.ogg")
const SFX_phone_disconnecting = preload("res://Audio/SFX/PhoneDisconnecting.ogg")


# ─── BGM registry ────────────────────────────────────────────────────────────
#
# Every track in Audio/BGM/ has a constant below, so no caller spells a filename out by
# hand — rename a track on disk, fix the one line here, and every scene follows it.
#
# The battle half doubles as the pool the opponent music picker offers (N/M in the debug
# character editor).

const BGM_DIR := "res://Audio/BGM/"
const BGM_EXT := ".ogg"
## Substring that marks a filename as selectable opponent battle music.
const BATTLE_BGM_MARKER := "battle"

# --- The default battle track (the opponent music picker lists every "battle" file in BGM_DIR) ---
const BGM_NORMAL_BATTLE                  := BGM_DIR + "normal_battle (PTCG Normal Duel)" + BGM_EXT

# --- Maps with a track per time slot (BaseMapScene.get_time_bgm returns one of these tables) ---
const BGM_HARBOUR_MORNING                := BGM_DIR + "Celeste Harbour Morning (ORAS Dewford Town)" + BGM_EXT
const BGM_HARBOUR_AFTERNOON              := BGM_DIR + "Celeste Harbour Afternoon (ORAS Sootopolis City)" + BGM_EXT
const BGM_HARBOUR_EVENING                := BGM_DIR + "Celeste Harbour Evening and Town Hall (ORAS Verdanturf Town)" + BGM_EXT
const BGM_HARBOUR_NIGHT                  := BGM_DIR + "Celeste Harbour Night (HGSS Vermilion City)" + BGM_EXT
const BGM_FOREST_MORNING                 := BGM_DIR + "Verdant Forest Morning (HGSS National Park)" + BGM_EXT
const BGM_FOREST_AFTERNOON               := BGM_DIR + "Verdant Forest Afternoon (HGSS Viridian Forest)" + BGM_EXT
const BGM_FOREST_EVENING                 := BGM_DIR + "Verdant Forest Evening (DP Lake)" + BGM_EXT
const BGM_FOREST_NIGHT                   := BGM_DIR + "Verdant Forest Night (DP Eterna Forest)" + BGM_EXT
const BGM_FOREST_BEDTIME                 := BGM_DIR + "TreeWind" + BGM_EXT
const BGM_GYM_PLAZA_MORNING              := BGM_DIR + "Gym Plaza Morning (BW2 Opelucid City Gym)" + BGM_EXT
const BGM_GYM_PLAZA_AFTERNOON            := BGM_DIR + "Gym Plaza Afternoon (BW2 Driftveil Gym)" + BGM_EXT
const BGM_GYM_PLAZA_EVENING              := BGM_DIR + "Gym Plaza Evening (BW2 Humilau City Gym)" + BGM_EXT
const BGM_GYM_PLAZA_NIGHT                := BGM_DIR + "Gym Plaza Night (BW2 Castelia City Gym)" + BGM_EXT
const BGM_NEO_TOWN_MORNING               := BGM_DIR + "Neo Town Morning (DP Jubilife City)" + BGM_EXT
const BGM_NEO_TOWN_AFTERNOON             := BGM_DIR + "Neo Town Afternoon (DP Hearthome City)" + BGM_EXT
const BGM_NEO_TOWN_EVENING               := BGM_DIR + "Neo Town Evening (HGSS Ecruteak City)" + BGM_EXT
const BGM_NEO_TOWN_NIGHT                 := BGM_DIR + "Neo Town Night (HGSS Cianwood City)" + BGM_EXT
const BGM_NEO_FOREST_MORNING             := BGM_DIR + "Neo Forest Morning (PMDTD Waterfall Cave)" + BGM_EXT
const BGM_NEO_FOREST_AFTERNOON           := BGM_DIR + "Neo Forest Afternoon (RGR Panula Cave)" + BGM_EXT
const BGM_NEO_FOREST_EVENING             := BGM_DIR + "Neo Forest Evening (DP Mt Coronet)" + BGM_EXT
const BGM_NEO_FOREST_NIGHT               := BGM_DIR + "Neo Forest Night (HGSS Ice Cave)" + BGM_EXT

## A slot a table leaves out: outdoors it is silence at Bedtime, indoors the Night track carries on.
const TIME_BGM_HARBOUR := {
	"Morning": BGM_HARBOUR_MORNING, "Afternoon": BGM_HARBOUR_AFTERNOON,
	"Evening": BGM_HARBOUR_EVENING, "Night": BGM_HARBOUR_NIGHT,
}
const TIME_BGM_FOREST := {
	"Morning": BGM_FOREST_MORNING, "Afternoon": BGM_FOREST_AFTERNOON,
	"Evening": BGM_FOREST_EVENING, "Night": BGM_FOREST_NIGHT, "Bedtime": BGM_FOREST_BEDTIME,
}
## Gym Challenge Reception, which has no Bedtime entry so its Night track carries on then.
const TIME_BGM_GYM_RECEPTION := {
	"Morning": BGM_GYM_PLAZA_MORNING, "Afternoon": BGM_GYM_PLAZA_AFTERNOON,
	"Evening": BGM_GYM_PLAZA_EVENING, "Night": BGM_GYM_PLAZA_NIGHT,
}
## Gym Plaza: the same tracks, so the music runs on through the door, with the forest's wind at
## Bedtime to match Verdant Forest.
const TIME_BGM_GYM_PLAZA := {
	"Morning": BGM_GYM_PLAZA_MORNING, "Afternoon": BGM_GYM_PLAZA_AFTERNOON,
	"Evening": BGM_GYM_PLAZA_EVENING, "Night": BGM_GYM_PLAZA_NIGHT, "Bedtime": BGM_FOREST_BEDTIME,
}
## Maps not built yet: return these from get_time_bgm() when they arrive.
const TIME_BGM_NEO_TOWN := {
	"Morning": BGM_NEO_TOWN_MORNING, "Afternoon": BGM_NEO_TOWN_AFTERNOON,
	"Evening": BGM_NEO_TOWN_EVENING, "Night": BGM_NEO_TOWN_NIGHT,
}
const TIME_BGM_NEO_FOREST := {
	"Morning": BGM_NEO_FOREST_MORNING, "Afternoon": BGM_NEO_FOREST_AFTERNOON,
	"Evening": BGM_NEO_FOREST_EVENING, "Night": BGM_NEO_FOREST_NIGHT,
}

# --- Ambience (looped beds, played by their own systems) ---
const BGM_OCEAN_CLOSE                    := BGM_DIR + "OceanClose" + BGM_EXT
const BGM_OCEAN_FAR                      := BGM_DIR + "OceanFar" + BGM_EXT
const BGM_SEA_SOUNDS                     := BGM_DIR + "SEA SOUNDS_bgm" + BGM_EXT

# --- Interior, menu and cutscene tracks ---
## Until the 7th Gym Leader (Blaine) falls, then the FINAL one: only Giovanni is left.
const BGM_GYM_CHALLENGE_HALL             := BGM_DIR + "Gym Challenge Hall (BW2 Nimbasa City Gym Runway)" + BGM_EXT
const BGM_GYM_CHALLENGE_HALL_FINAL       := BGM_DIR + "Gym Challenge Hall Final (BW2 Nimbasa City Gym Stage)" + BGM_EXT
const BGM_NEO_TOURNAMENT_HALL            := BGM_DIR + "Neo Tournament Hall (PTCG2 GRs Challenge Cup)" + BGM_EXT
const BGM_NEO_TOURNAMENT_HALL_FINAL      := BGM_DIR + "Neo Tournament Hall Final (ORAS Evergrande City)" + BGM_EXT
const BGM_FISH_SHOP                      := BGM_DIR + "FISH (RGR Summerland)" + BGM_EXT
const BGM_WINDMILL                       := BGM_DIR + "Windmill (HGSS Ruins of Alph)" + BGM_EXT
const BGM_CAFE                           := BGM_DIR + "Cafe (PMDEoS Spindas Cafe)" + BGM_EXT
const BGM_CARD_MART                      := BGM_DIR + "Card Mart (ORAS Poke Mart)" + BGM_EXT
const BGM_HOTEL                          := BGM_DIR + "Hotel (ORAS Lilycove City)" + BGM_EXT
const BGM_GOLDRIDGE_HARBOUR              := BGM_DIR + "Goldridge Harbour (ORAS Fallarbor Town)" + BGM_EXT
const BGM_GOLDRIDGE_RIDGE                := BGM_DIR + "Goldridge Ridge (DP Route 216)" + BGM_EXT
const BGM_GOLDRIDGE_AQUARIUM             := BGM_DIR + "Goldridge Aquarium (ORAS Dive)" + BGM_EXT
const BGM_GOLDRIDGE_MINE                 := BGM_DIR + "Goldridge Mine (BW2 Cave of Being)" + BGM_EXT
const BGM_EX_HUB                         := BGM_DIR + "EX Hub (ORAS Slateport City)" + BGM_EXT
const BGM_EX_AIRFIELD                    := BGM_DIR + "EX Airfield (RS Slateport City)" + BGM_EXT
const BGM_EX_CAMP                        := BGM_DIR + "EX Camp (ORAS Route 101)" + BGM_EXT
const BGM_EX_DESERT                      := BGM_DIR + "EX Desert (BW Anville Town GBA Remix)" + BGM_EXT
const BGM_EX_TOMBS                       := BGM_DIR + "EX Tombs (HGSS Rock Tunnel)" + BGM_EXT
const BGM_EX_SPACE                       := BGM_DIR + "EX Space (BW2 Virbank City)" + BGM_EXT
const BGM_EX_CITY                        := BGM_DIR + "EX City (RS Sootopolis City)" + BGM_EXT
const BGM_EX_ELITE_HALL                  := BGM_DIR + "EX Elite Hall (ORAS Rustboro City)" + BGM_EXT
const BGM_HOLON_FOREST                   := BGM_DIR + "Holon Forest (BW2 Strange House)" + BGM_EXT
const BGM_HOLON_VILLAGE                  := BGM_DIR + "Holon Village (BW2 Humilau City GBA Remix)" + BGM_EXT
const BGM_HOLON_ISLAND                   := BGM_DIR + "Holon Island (PMDTD On the Beach at Dusk)" + BGM_EXT
const BGM_HOLON_LAKE                     := BGM_DIR + "Holon Lake (RS Verdanturf Town)" + BGM_EXT
const BGM_HOLON_CAVE                     := BGM_DIR + "Holon Cave (BW2 White Treehollow Entrance)" + BGM_EXT
const BGM_MIRROR_ROOM                    := BGM_DIR + "Mirror Room (ORAS Sealed Chamber)" + BGM_EXT
## Both floors.
const BGM_TOWN_HALL                      := BGM_DIR + "Town Hall (ORAS Oceanic Museum)" + BGM_EXT
const BGM_PLAYER_HOME_DAY                := BGM_DIR + "Player Home Day (PMDX File Select)" + BGM_EXT
const BGM_PLAYER_HOME_NIGHT              := BGM_DIR + "Player Home Night (PMDX Personality Test)" + BGM_EXT
## The Train Station shares the Cafe's track.
const BGM_SHOP_1                         := BGM_CAFE
## Every shop screen (coin, pack, holo, cosmetic, bulk sell).
const BGM_SHOP_2                         := BGM_DIR + "Rocket Mart and Shops (PMDX Kecleon Shop)" + BGM_EXT
const BGM_ROCKET_MART                    := BGM_DIR + "RocketMart (Undertale Sans Theme)" + BGM_EXT
## Won a match: after the win jingle, until the rewards are cleared (Match_End_Outro).
const BGM_VICTORY                        := BGM_DIR + "Victory (PMDX Happiness)" + BGM_EXT
## The Chapter 1 credits (ChapterCredits).
const BGM_CREDITS                        := BGM_DIR + "Credits (ORAS Ending Theme)" + BGM_EXT
const BGM_COIN_FLIP_GAME                 := BGM_DIR + "Coin Flip Game (HGSS Mt Moon)" + BGM_EXT
## The escape menu and its sub-menus: pick with menu_bgm(), never name this directly.
const BGM_COIN_MODE                      := BGM_DIR + "coin_mode (PTCG Water Club)" + BGM_EXT
# Hard Mode's draft: Olly's twelve packs opening only (the deck build after it uses the menu track).
const BGM_DRAFT_TIME                     := BGM_DIR + "DraftTime (RS Trick House)" + BGM_EXT
# The PTCG main-menu theme.
const BGM_STARTING_MENU                  := BGM_DIR + "starting_menu (PTCG Main Menu)" + BGM_EXT
const BGM_MAIN_MENU                      := BGM_DIR + "main_menu_music (PTCG Menu Theme)" + BGM_EXT

## The menu family's track, at every time of day.
func menu_bgm() -> String:
	return BGM_COIN_MODE


# --- BGM player (persists until stopped or replaced) ---
var bgm_player: AudioStreamPlayer = null
var _current_bgm_path: String = ""

# --- SFX: play a preloaded AudioStream as a one-shot ---
# `pitch` scales pitch AND tempo together, which is what a "random pitch/tempo wobble"
# means for a one-shot -- the fishing fight rolls one per splash so the same two files
# never sound like a loop.
func play_sfx(sound: AudioStream, pitch: float = 1.0) -> void:
	var player := AudioStreamPlayer.new()
	add_child(player)
	player.stream = sound
	player.bus = SFX_BUS
	player.pitch_scale = maxf(0.01, pitch)
	player.play()
	player.finished.connect(player.queue_free)

# --- SFX: load from a res:// path and play as a one-shot ---
func play_sfx_from_path(path: String, pitch: float = 1.0) -> void:
	var stream = load(path)
	if stream:
		play_sfx(stream, pitch)
	else:
		pass

# ============================================================
# SPEECH BLIP
# ============================================================
# The dialogue tick that plays as letters land in a character message box, one
# short sample retriggered per few letters and pitched to the speaker.
#
# ONE player, reused and restarted, rather than play_sfx()'s throwaway node: a
# blip fires several times a second for the length of every conversation in the
# game, and spawning an AudioStreamPlayer per letter would churn hundreds of
# nodes a minute.
const SPEECH_BLIP_PATH := "res://Audio/SFX/Speech.ogg"

var _speech_player: AudioStreamPlayer = null

# Plays one dialogue blip at `pitch` (1.0 is the sample untouched).
func play_speech_blip(pitch: float = 1.0) -> void:
	# is_instance_valid as well as null: the match outro frees every AudioStreamPlayer
	# child of this node to stop the win/loss jingle, and this player is one of them.
	if _speech_player == null or not is_instance_valid(_speech_player):
		var stream = load(SPEECH_BLIP_PATH)
		if stream == null:
			return
		# An .ogg that was imported with looping on would turn the first blip into a
		# continuous tone, since nothing ever stops it.
		if "loop" in stream:
			stream = stream.duplicate()
			stream.loop = false
		_speech_player = AudioStreamPlayer.new()
		_speech_player.stream = stream
		_speech_player.bus = SFX_BUS
		add_child(_speech_player)
	_speech_player.pitch_scale = pitch
	# play() from the top restarts a blip that is still ringing, which is what
	# keeps a fast talker crisp instead of muddy.
	_speech_player.play()


# ============================================================
# POKÉMON CRIES
# ============================================================
# One player on its own bus.
const CRY_DIR := "res://Audio/Cries/"

var _cry_player: AudioStreamPlayer = null

# A species' cry file: .ogg, or .mp3 for the few cries that only exist as MP3 (Pikachu's source file was
# an MP3 named .ogg, which Godot refuses to import).
const CRY_EXTS := [".ogg", ".mp3"]

func _cry_path(species: String) -> String:
	species = OverworldPokemonData.species_of(species)   # one of your Pokémon's IDs ("..#2")
	for ext in CRY_EXTS:
		if ResourceLoader.exists(CRY_DIR + species + ext):
			return CRY_DIR + species + ext
	return ""


# How long this species' cry runs for, in seconds, or 0 when it has not got one.
func cry_length(species: String) -> float:
	var path := _cry_path(species)
	if path == "":
		return 0.0
	var stream = load(path)
	return stream.get_length() if stream != null else 0.0


# The slider scales down from here.
const CRY_LEVEL := 0.375
const FISHING_CRY_VOLUME := 0.8

func _cry_level() -> float:
	return CRY_LEVEL * (FISHING_CRY_VOLUME if MapManager.is_fishing() else 1.0)

# `species` is the sprite basename, e.g.
const INTERACT_CRY_PITCH := 1.0
const SCARED_CRY_PITCH := 1.25
const BEFRIEND_CRY_PITCH := 0.75
func play_cry(species: String, pitch: float = 1.0, interrupt: bool = false) -> bool:
	# The main menu pauses the overworld: nothing out there should still be calling out
	# from behind the menu.
	if MapManager.overworld_paused:
		return false
	# is_instance_valid as well as null: the match outro frees every AudioStreamPlayer child.
	if not interrupt and _cry_player != null and is_instance_valid(_cry_player) and _cry_player.playing:
		return false
	var path := _cry_path(species)
	if path == "":
		return false
	var stream = load(path)
	if stream == null:
		return false
	if "loop" in stream:
		stream = stream.duplicate()
		stream.loop = false
	_ensure_buses()
	if _cry_player == null or not is_instance_valid(_cry_player):
		_cry_player = AudioStreamPlayer.new()
		_cry_player.bus = CRIES_BUS
		_cry_player.volume_db = linear_to_db(CRY_LEVEL)
		add_child(_cry_player)
	_cry_player.volume_db = linear_to_db(_cry_level())
	_cry_player.stream = stream
	_cry_player.pitch_scale = pitch
	_cry_player.play()
	return true


# Its own player, so it never cuts a normal cry - and it waits for one that's sounding.
const WARN_CRY_FADE := 0.08
var _warn_cry_player: AudioStreamPlayer = null
var _warn_cry_tween: Tween = null

func play_cry_part(species: String, pitch: float, fraction: float, level: float = 1.0) -> bool:
	if MapManager.overworld_paused:
		return false
	if _cry_player != null and is_instance_valid(_cry_player) and _cry_player.playing:
		return false
	if _warn_cry_player != null and is_instance_valid(_warn_cry_player) and _warn_cry_player.playing:
		return false
	var path := _cry_path(species)
	if path == "":
		return false
	var stream = load(path)
	if stream == null:
		return false
	if "loop" in stream:
		stream = stream.duplicate()
		stream.loop = false
	_ensure_buses()
	if _warn_cry_player == null or not is_instance_valid(_warn_cry_player):
		_warn_cry_player = AudioStreamPlayer.new()
		_warn_cry_player.bus = CRIES_BUS
		add_child(_warn_cry_player)
	if _warn_cry_tween != null and _warn_cry_tween.is_valid():
		_warn_cry_tween.kill()
	var full_db := linear_to_db(_cry_level() * level)
	_warn_cry_player.stream = stream
	_warn_cry_player.pitch_scale = pitch
	_warn_cry_player.volume_db = full_db
	_warn_cry_player.play()
	# Real seconds until the cut: that much of the file, played at `pitch`.
	var run := float(stream.get_length()) * clampf(fraction, 0.0, 1.0) / maxf(pitch, 0.01)
	var fade := minf(WARN_CRY_FADE, run * 0.5)
	var p := _warn_cry_player
	_warn_cry_tween = create_tween()
	_warn_cry_tween.tween_interval(maxf(run - fade, 0.0))
	_warn_cry_tween.tween_property(p, "volume_db", -60.0, fade)
	_warn_cry_tween.tween_callback(func():
		if is_instance_valid(p):
			p.stop()
			p.volume_db = full_db)
	return true


# Its own player, so the overworld's drop-while-playing rule never touches it.
const KO_CRY_PITCH := 0.75
const ATTACK_CRY_PITCH := 1.25

var _match_cry_player: AudioStreamPlayer = null
var _cry_by_dex: Dictionary = {}   # dex (int) -> res:// path; built on first use
var _cry_queue: Array = []         # [{stream, pitch}] waiting for the current cry to finish
## Seconds the last cry started by play_card_cry() runs for (stream length / pitch), for waiting it out.
var last_cry_length: float = 0.0

func _build_cry_index() -> void:
	_cry_by_dex.clear()
	var listing: PackedStringArray = ResourceLoader.list_directory(CRY_DIR)
	for f in listing:
		if not (f.ends_with(".ogg") or f.ends_with(".mp3")):
			continue
		var us := f.find("_")
		if us <= 0 or not f.substr(0, us).is_valid_int():
			continue
		var dex := f.substr(0, us).to_int()
		# The plain species file wins over a form (025_Pikachu over 025_Pikachu_Female): shortest name.
		if not _cry_by_dex.has(dex) or f.length() < String(_cry_by_dex[dex]).get_file().length():
			_cry_by_dex[dex] = CRY_DIR + f

## The dex number of a card in play, or 0 for anything without one (Trainers played as Pokémon).
func card_dex(card, as_original: bool = false) -> int:
	if card == null or not ("metadata" in card):
		return 0
	var md: Dictionary = card.metadata
	if as_original and "is_ditto_transformed" in card and card.is_ditto_transformed and not card.ditto_original_metadata.is_empty():
		md = card.ditto_original_metadata
	var nums = md.get("nationalPokedexNumbers", [])
	if nums is Array and not nums.is_empty():
		return int(nums[0])
	return 0

## Plays `card`'s cry in a match.
func play_card_cry(card, pitch: float = 1.0, queued: bool = false, as_original: bool = false) -> bool:
	var dex := card_dex(card, as_original)
	if dex <= 0:
		return false
	if _cry_by_dex.is_empty():
		_build_cry_index()
	var path: String = _cry_by_dex.get(dex, "")
	if path == "":
		return false
	var stream = load(path)
	if stream == null:
		return false
	if "loop" in stream and stream.loop:
		stream = stream.duplicate()
		stream.loop = false
	_ensure_buses()
	# is_instance_valid as well as null: the match outro frees every AudioStreamPlayer child.
	if _match_cry_player == null or not is_instance_valid(_match_cry_player):
		_match_cry_player = AudioStreamPlayer.new()
		_match_cry_player.bus = CRIES_BUS
		_match_cry_player.volume_db = linear_to_db(CRY_LEVEL)
		_match_cry_player.finished.connect(_on_match_cry_finished)
		add_child(_match_cry_player)
	if queued and _match_cry_player.playing:
		_cry_queue.append({"stream": stream, "pitch": pitch})
		return true
	_cry_queue.clear()
	_start_match_cry(stream, pitch)
	return true

func cry_stream_for(card) -> AudioStream:
	var dex := card_dex(card)
	if dex <= 0:
		return null
	if _cry_by_dex.is_empty():
		_build_cry_index()
	var path: String = _cry_by_dex.get(dex, "")
	if path == "":
		return null
	var stream = load(path)
	if stream == null:
		return null
	if "loop" in stream and stream.loop:
		stream = stream.duplicate()
		stream.loop = false
	_ensure_buses()
	return stream

func _start_match_cry(stream: AudioStream, pitch: float) -> void:
	_match_cry_player.stop()
	_match_cry_player.stream = stream
	_match_cry_player.pitch_scale = pitch
	last_cry_length = stream.get_length() / maxf(pitch, 0.01)
	_match_cry_player.play()

func _on_match_cry_finished() -> void:
	if _cry_queue.is_empty():
		return
	var next: Dictionary = _cry_queue.pop_front()
	_start_match_cry(next["stream"], next["pitch"])


# Cuts a cry that is still sounding.
func stop_cry() -> void:
	if _cry_player != null and is_instance_valid(_cry_player):
		_cry_player.stop()


# --- BGM: play background music from a res:// path --- If loop is
# true the track will repeat.
## The overworld track keeps playing: the menus' own track is not started and nothing stops the
## world's.
var hold_world_bgm: bool = false
## The track picked in the phone's Music app, by bare name: it plays in place of the map's own until the
## next map loads ("" = the usual music).
var phone_track: String = ""

func play_bgm(path: String, loop: bool = true) -> void:
	if hold_world_bgm and path == menu_bgm():
		return
	# A new track always wins over a fade_out_bgm() still on its way down: one player, no overlap.
	if _stop_when_faded:
		_cancel_fade_out()
	if _current_bgm_path == path and bgm_player != null:
		return
	stop_bgm()

	var stream = load(path)
	if stream == null:
		return
	
	bgm_player = AudioStreamPlayer.new()
	add_child(bgm_player)
	bgm_player.stream = stream
	bgm_player.bus = MUSIC_BUS
	
	if loop:
		bgm_player.stream.loop = true
	
	_current_bgm_path = path
	_apply_bgm_duck()
	bgm_player.play()


## Returns false when the screen was NOT opened from the escape menu overlay -- the
## caller then plays its own local player as before.
func play_menu_family_bgm() -> bool:
	var host: Node = GameState.menu_overlay_host
	if host == null or not is_instance_valid(host):
		return false
	play_bgm(menu_bgm())
	return true


## A sub-menu's music. Over the map it is the one shared menu track; a screen opened on its own gets
## a player of its own, returned (null otherwise).
func start_menu_bgm(screen: Node) -> AudioStreamPlayer:
	if play_menu_family_bgm():
		return null
	var stream = load(menu_bgm())
	if stream == null:
		return null
	stream.loop = true
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = MUSIC_BUS
	screen.add_child(player)
	player.play()
	return player


## Fades the current track out, starts `path`, and fades that in.
func crossfade_bgm(path: String, out_seconds: float = 0.6, in_seconds: float = 0.8) -> void:
	if _current_bgm_path == path and bgm_player != null:
		return
	fade_bgm(0.0, out_seconds)
	await get_tree().create_timer(out_seconds).timeout
	play_bgm(path, true)
	fade_bgm(1.0, in_seconds)
	await get_tree().create_timer(in_seconds).timeout


# --- BGM: play by bare track name --- The form opponent JSON stores in its "music"
# field, and what the pickers hand back: a filename with no folder and no extension.
func play_bgm_named(track_name: String, loop: bool = true) -> void:
	if track_name.strip_edges().is_empty():
		return
	play_bgm(bgm_path(track_name), loop)

# --- Bare track name -> full res:// path ---
func bgm_path(track_name: String) -> String:
	return BGM_DIR + track_name + BGM_EXT

# --- Is this track selectable as opponent battle music? ---
# Filename-driven on purpose: see the note above the registry.
static func is_battle_bgm(track_name: String) -> bool:
	return track_name.to_lower().contains(BATTLE_BGM_MARKER)

# --- Source-game acronyms used inside track names' brackets ---
# Each acronym is the game the arrangement FIRST appeared in (Sky re-used Time & Darkness
# tracks, Platinum re-used Diamond & Pearl's, and so on); remakes with new arrangements keep
# their own acronym (ORAS, HGSS, FRLG, PMDX).
const BGM_GAME_NAMES := {
	"PTCG": "Pokémon Trading Card Game",
	"PTCG2": "Pokémon Trading Card Game 2",
	"GS": "Pokémon Gold & Silver",
	"RS": "Pokémon Ruby & Sapphire",
	"FRLG": "Pokémon FireRed & LeafGreen",
	"DP": "Pokémon Diamond & Pearl",
	"HGSS": "Pokémon HeartGold & SoulSilver",
	"BW": "Pokémon Black & White",
	"BW2": "Pokémon Black & White 2",
	"ORAS": "Pokémon Omega Ruby & Alpha Sapphire",
	"PMDRT": "Pokémon Mystery Dungeon Red & Blue Rescue Team",
	"PMDTD": "Pokémon Mystery Dungeon Explorers of Time & Darkness",
	"PMDEoS": "Pokémon Mystery Dungeon Explorers of Sky",
	"PMDX": "Pokémon Mystery Dungeon Rescue Team DX",
	"RGR": "Pokémon Ranger",
	"Pinball": "Pokémon Pinball",
	"Undertale": "Undertale",
}

## What a file name leaves out of a song's title.
const SONG_SPELLINGS := {
	"Spindas Cafe": "Spinda's Café", "Poke Mart": "Poké Mart", "Duel Vs ": "Duel vs. ", "Mt ": "Mt. ",
	"Mr Ishiharas": "Mr. Ishihara's", "Ronalds": "Ronald's", "Hi Score": "Hi-Score", "Evergrande": "Ever Grande",
	"Altar A Dark": "Altar: A Dark", "Final Duel GRs": "Final Duel: GR's", "GRs ": "GR's ",
	"Catchem Evolution in Blue Field": "Catch 'Em & Evolution (Blue Field)",
	"Catchem Evolution in Red Field": "Catch 'Em & Evolution (Red Field)",
	"Grass Water Forts": "Grass & Water Forts", "Fire Fighting Forts": "Fire & Fighting Forts",
	"Lightning Psychic Forts": "Lightning & Psychic Forts", "Grass Lightning Club": "Grass & Lightning Club",
	"Water Rock Psychic Club Remastered": "Water, Rock & Psychic Club (Remastered)",
	"Masons Lab": "Mason's Lab", "Imakuni": "Imakuni?",
}

# --- Bare track name -> "Pokémon <Game> - <Song>" for pickers --- Only names with
# "(...)" are translated: the bracket is "<ACRONYM> <Song>", everything outside it (the
# in-game purpose) is dropped.
static func bgm_display_name(track_name: String) -> String:
	var open_i := track_name.rfind("(")
	var close_i := track_name.rfind(")")
	if open_i < 0 or close_i < open_i:
		return track_name
	var inner := track_name.substr(open_i + 1, close_i - open_i - 1).replace("_", " ").strip_edges()
	var space_i := inner.find(" ")
	var acronym := inner if space_i < 0 else inner.substr(0, space_i)
	var song := "" if space_i < 0 else inner.substr(space_i + 1).strip_edges()
	if not BGM_GAME_NAMES.has(acronym):
		return inner
	for spelt in SONG_SPELLINGS:
		song = song.replace(spelt, SONG_SPELLINGS[spelt])
	var game: String = BGM_GAME_NAMES[acronym]
	return game if song.is_empty() else game + " - " + song

## A real piece of music, by the naming rule: its name ends in "(ACRONYM Song)" with an
## acronym from BGM_GAME_NAMES.
static func is_music_track(track_name: String) -> bool:
	return not bgm_game_name(track_name).is_empty()


## The full name of the game a track comes from ("Pokémon HeartGold & SoulSilver"), or ""
## when the name has no recognised "(ACRONYM ...)" bracket.
static func bgm_game_name(track_name: String) -> String:
	var open_i := track_name.rfind("(")
	var close_i := track_name.rfind(")")
	if open_i < 0 or close_i < open_i:
		return ""
	var inner := track_name.substr(open_i + 1, close_i - open_i - 1).replace("_", " ").strip_edges()
	var space_i := inner.find(" ")
	var acronym := inner if space_i < 0 else inner.substr(0, space_i)
	return str(BGM_GAME_NAMES.get(acronym, ""))


## Just the song part of a track's title ("Water Club"), or the display name when the
## bracket holds no song.
static func bgm_song_name(track_name: String) -> String:
	var full := bgm_display_name(track_name)
	var game := bgm_game_name(track_name)
	if game.is_empty() or not full.begins_with(game + " - "):
		return full
	return full.substr(game.length() + 3)

# --- Every music track in Audio/BGM/ (is_music_track: ambience left out), bare names, natural sort ---
# Reads the folder rather than the constants above so a track dropped in without a constant is still
# reachable.
func list_bgm() -> Array[String]:
	var names: Dictionary = {}
	var dir := DirAccess.open(BGM_DIR)
	if dir == null:
		push_warning("SoundManager: could not open " + BGM_DIR)
		return []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			var clean := fname
			if clean.ends_with(".import"):
				clean = clean.trim_suffix(".import")
			elif clean.ends_with(".remap"):
				clean = clean.trim_suffix(".remap")
			if clean.ends_with(BGM_EXT) and is_music_track(clean.trim_suffix(BGM_EXT)):
				names[clean.trim_suffix(BGM_EXT)] = true
		fname = dir.get_next()
	dir.list_dir_end()
	var out: Array[String] = []
	for n in names.keys():
		out.append(str(n))
	out.sort_custom(func(a: String, b: String): return a.naturalnocasecmp_to(b) < 0)
	return out

# --- Just the battle tracks, for the opponent music picker ---
func list_battle_bgm() -> Array[String]:
	var out: Array[String] = []
	for n in list_bgm():
		if is_battle_bgm(n):
			out.append(n)
	return out

# ─── BGM ducking ─────────────────────────────────────────────────────────────
#
# A multiplier on the CURRENT track only, applied to bgm_player.volume_db and NOT to the
# Music bus -- the bus carries the player's own music slider (GameState.set_music_volume)
# and must never be stomped by a gameplay effect.
#
# fade_bgm(0.0, 2.0) takes two seconds to silence, fade_bgm(1.0, 1.0) one second to come
# back.

const BGM_SILENT_DB := -60.0

var _bgm_duck: float = 1.0
var _bgm_duck_target: float = 1.0
var _bgm_duck_rate: float = 0.0
var _bgm_duck_delay: float = 0.0
## True while fade_out_bgm() is taking the track down to be stopped.
var _stop_when_faded: bool = false


## Ramp the current track to `target_linear` (0 = silent, 1 = full) over `seconds`, after
## waiting `delay` first.
func fade_bgm(target_linear: float, seconds: float, delay: float = 0.0) -> void:
	_bgm_duck_target = clampf(target_linear, 0.0, 1.0)
	_bgm_duck_delay = maxf(0.0, delay)
	if seconds <= 0.0 and _bgm_duck_delay <= 0.0:
		_bgm_duck = _bgm_duck_target
		_bgm_duck_rate = 0.0
		_apply_bgm_duck()
		return
	_bgm_duck_rate = 1.0 / maxf(0.01, seconds)


## Fades the current track away and stops it, leaving the level back at full for whatever
## plays next. play_bgm() during the fade simply cuts over (see the top of play_bgm).
func fade_out_bgm(seconds: float) -> void:
	if bgm_player == null:
		return
	_stop_when_faded = true
	fade_bgm(0.0, seconds)


func _cancel_fade_out() -> void:
	_stop_when_faded = false
	_bgm_duck = 1.0
	_bgm_duck_target = 1.0
	_bgm_duck_rate = 0.0
	_bgm_duck_delay = 0.0


func _process(delta: float) -> void:
	if is_equal_approx(_bgm_duck, _bgm_duck_target):
		return
	if _bgm_duck_delay > 0.0:
		_bgm_duck_delay -= delta
		return
	_bgm_duck = move_toward(_bgm_duck, _bgm_duck_target, _bgm_duck_rate * delta)
	_apply_bgm_duck()
	if _stop_when_faded and _bgm_duck <= 0.001:
		stop_bgm()


func _apply_bgm_duck() -> void:
	if bgm_player == null or not is_instance_valid(bgm_player):
		return
	bgm_player.volume_db = BGM_SILENT_DB if _bgm_duck <= 0.001 else linear_to_db(_bgm_duck)


# --- BGM: stop and free the current BGM player ---
func stop_bgm() -> void:
	if hold_world_bgm:
		return
	if _stop_when_faded:
		_cancel_fade_out()
	if bgm_player != null:
		bgm_player.stop()
		bgm_player.queue_free()
		bgm_player = null
	_current_bgm_path = ""


# ─── Debug music audition ────────────────────────────────────────────────────
#
# A second, independent BGM player on AUDITION_BUS, used by the PLAY button in the debug
# character editor.
#
# It does not touch bgm_player or _current_bgm_path, so the caller decides whether the map
# track keeps running underneath (the editor stops it, so nothing overlaps).

var audition_player: AudioStreamPlayer = null

# --- Audition: play a track by bare name, always looping --- Restarts from the top even
# if the same track is already auditioning, which is what the PLAY button should do.
func play_audition_bgm(track_name: String) -> void:
	stop_audition_bgm()
	if track_name.strip_edges().is_empty():
		return
	var stream = load(bgm_path(track_name))
	if stream == null:
		return
	_ensure_buses()
	audition_player = AudioStreamPlayer.new()
	add_child(audition_player)
	audition_player.stream = stream
	audition_player.bus = AUDITION_BUS
	audition_player.stream.loop = true
	audition_player.play()

# --- Audition: stop and free the preview player ---
func stop_audition_bgm() -> void:
	if audition_player != null:
		audition_player.stop()
		audition_player.queue_free()
		audition_player = null

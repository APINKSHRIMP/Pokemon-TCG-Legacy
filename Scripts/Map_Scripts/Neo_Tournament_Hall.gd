extends TournamentHall
## NEO TOURNAMENT HALL -- Port Silver, reached from its reception. The scene needs a Marker2D per leader
## (Falkner, Bugsy, Whitney, Morty, Chuck, Jasmine, Pryce, Clair) and one called Announcer, and a Node2D
## called Seats full of Marker2Ds named Left_1.., Top_1.., Right_1.. for the crowd.

const SCENE_PATH = "res://Scenes/Map_Scenes/Neo_Tournament_Hall.tscn"
## How full the seats are, by time of day.
const CROWD := {"Morning": 0.6, "Afternoon": 0.8, "Evening": 0.95, "Night": 0.85}
## Kept for Mum and Dad, and for Silver and Giovanni, once they are coming (Story_Cast.json).
const FAMILY_FLAG := SilverDays.SEEN % "party"
const KEPT_SEATS := {"Top_2": FAMILY_FLAG, "Top_3": FAMILY_FLAG,
	"Right_5": SilverDays.SEEN % "tower", "Right_6": SilverDays.SEEN % "tower"}
const BANNER := "GO ON %s"
const BANNER_CLOTH := Color("fff6dc")
const BANNER_INK := Color("b3262e")
const BANNER_DROP := 7.0
## The lettering is drawn this much bigger than it is shown, so it stays sharp when the camera is close.
const BANNER_SHARP := 3.0
const FACING := {"Left": "idle_right", "Top": "idle_down", "Right": "idle_left"}


func get_scene_path() -> String:      return SCENE_PATH
func get_map_data_name() -> String: return "Neo_Tournament_Hall"
func get_bgm_path() -> String:
	if Tournament.only_boss_left("neo"):
		return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL_FINAL
	return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL


func _ready():
	super._ready()
	_fill_seats()
	_hang_banner()
	NeoChampionCutscene.setup_hall(self)


## Mum and Dad's, hung over the front of the stand between their two seats.
func _hang_banner() -> void:
	var left := get_node_or_null("Seats/Top_2") as Node2D
	var right := get_node_or_null("Seats/Top_3") as Node2D
	if left == null or right == null or not GameState.has_flag(FAMILY_FLAG):
		return
	var banner := Label.new()
	banner.text = BANNER % GameState.get_player_name().to_upper()
	banner.add_theme_font_override("font", UITheme.font("name"))
	banner.add_theme_font_size_override("font_size", int(9 * BANNER_SHARP))
	banner.add_theme_color_override("font_color", BANNER_INK)
	var cloth := StyleBoxFlat.new()
	cloth.bg_color = BANNER_CLOTH
	cloth.border_color = BANNER_INK
	cloth.set_border_width_all(int(BANNER_SHARP))
	cloth.set_content_margin_all(3.0 * BANNER_SHARP)
	banner.add_theme_stylebox_override("normal", cloth)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.custom_minimum_size.x = (right.global_position.x - left.global_position.x) * BANNER_SHARP
	banner.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	banner.scale = Vector2.ONE / BANNER_SHARP
	add_child(banner)
	var middle := (left.global_position + right.global_position) * 0.5
	banner.global_position = middle + Vector2(-banner.get_combined_minimum_size().x * 0.5 / BANNER_SHARP, BANNER_DROP)


## The same people keep the same seats until the time of day moves on.
func _fill_seats() -> void:
	var seats := get_node_or_null("Seats")
	if seats == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.get_date(), GameState.get_time()])
	var sprites: Array = GymChallengeAudienceManager.NPC_SPRITE_POOL
	for seat: Node2D in seats.get_children():
		var empty := rng.randf() > float(CROWD.get(GameState.get_time(), 0.0))
		if empty or KEPT_SEATS.has(str(seat.name)) and GameState.has_flag(KEPT_SEATS[str(seat.name)]):
			continue
		var at := _get_opponents_container().to_local(seat.global_position)
		var pattern: String = FACING.get(str(seat.name).get_slice("_", 0), "idle_down")
		MapManager.spawn_npc_entry({
			"name": Cutscene.AUDIENCE_PREFIX + str(seat.name), "sprite": sprites[rng.randi() % sprites.size()],
			"position": {"x": at.x, "y": at.y}, "pattern": pattern + ("_random" if rng.randf() < 0.3 else ""),
			"sitting": true, "meet_text": "", "repeat_text": "",
		})

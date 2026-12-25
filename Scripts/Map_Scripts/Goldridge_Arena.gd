extends BaseMapScene
## GOLDRIDGE ARENA -- the launch of the e-Cards, and the Championship. Its back wall is one big screen (the Board marker
## is the middle of it), dark until something's on.

const CROWD := 0.92
const SCREEN := Vector2(440, 128)
const SCREEN_INK := Color("9ff7ee")
const TITLE_SIZE := 30
const LINE_SIZE := 17
## The lettering is drawn this much bigger than it is shown, so it stays sharp when the camera is close.
const SHARP := 4.0
const LAUNCH_TEXT := ["e-CARDS", "by ALAN DEXTER"]
const ROUND_TEXT := "%s  -  %d players left"
const CHAMPION_TEXT := "CHAMPION: %s"
const CUP_TEXT := "e-CARD CHAMPIONSHIP"


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Goldridge_Arena.tscn"
func get_map_data_name() -> String: return "Goldridge_Arena"
func get_bgm_path() -> String: return SoundManagerScript.BGM_NEO_TOURNAMENT_HALL
func get_default_spawn() -> Vector2: return Vector2(320, 442)


func _ready() -> void:
	super._ready()
	if GoldCup.is_on():
		HallCrowd.fill(self, CROWD)
		show_round()
	elif GoldDays.is_due("launch") or GoldDaysCutscene.back_from_match():
		HallCrowd.fill(self, CROWD)
		show_on_screen(LAUNCH_TEXT[0], LAUNCH_TEXT[1])


## Where the Championship has got to.
func show_round() -> void:
	var r := GoldCup.round_now()
	if r >= GoldCup.ROUNDS:
		show_on_screen(CUP_TEXT, CHAMPION_TEXT % GameState.get_player_name().to_upper())
	else:
		show_on_screen(CUP_TEXT, ROUND_TEXT % [GoldCup.ROUND_NAMES[r], GoldCup.PLAYERS >> r])


func show_on_screen(title: String, line: String) -> void:
	clear_screen()
	var rows := VBoxContainer.new()
	rows.name = "Screen_Text"
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.size = SCREEN * SHARP
	rows.scale = Vector2.ONE / SHARP
	rows.position = (get_node("Board") as Node2D).position - SCREEN * 0.5
	for row: Array in [[title, TITLE_SIZE], [line, LINE_SIZE]]:
		var label := Label.new()
		label.text = row[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UITheme.font("name"))
		label.add_theme_font_size_override("font_size", int(row[1] * SHARP))
		label.add_theme_color_override("font_color", SCREEN_INK)
		label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		rows.add_child(label)
	add_child(rows)


func clear_screen() -> void:
	var old := get_node_or_null("Screen_Text")
	if old != null:
		old.free()

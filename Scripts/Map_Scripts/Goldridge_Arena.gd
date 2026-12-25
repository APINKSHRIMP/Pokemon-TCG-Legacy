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
const LAUNCH_LINE := "by ALAN DEXTER"
const LAUNCH_LOGO := preload("res://Image_Assets/Map_Objects/Expedition_Logo.webp")
const LOGO_HEIGHT := 78.0
const SPOT_SHADER := preload("res://Scripts/Shaders/Stage_Spot.gdshader")
const SPOT_Z := 60
const SPOT_COVER := Vector2(2400, 1400)
const FLICKERS := [0.25, 1.0, 0.1, 0.85, 0.3, 1.0, 0.05, 0.6]
const LETTERS_A_SECOND := 24.0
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
	elif GoldDaysCutscene.back_from_match():
		HallCrowd.fill(self, CROWD)
		show_on_screen(GoldDaysCutscene.LAUNCH_ANSWER[0], GoldDaysCutscene.LAUNCH_ANSWER[1], GoldDaysCutscene.LAUNCH_POKEMON)
	elif GoldDays.is_due("launch"):
		HallCrowd.fill(self, CROWD)
		show_logo(LAUNCH_LOGO, LAUNCH_LINE)


## Where the Championship has got to.
func show_round() -> void:
	var r := GoldCup.round_now()
	if r >= GoldCup.ROUNDS:
		show_on_screen(CUP_TEXT, CHAMPION_TEXT % GameState.get_player_name().to_upper())
	else:
		show_on_screen(CUP_TEXT, ROUND_TEXT % [GoldCup.ROUND_NAMES[r], GoldCup.PLAYERS >> r])


## `picture` stands to the left of the words.
func show_on_screen(title: String, line: String, picture: Texture2D = null) -> void:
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
	if picture != null:
		_add_picture(rows, picture)


## A set's own logo across the screen, `line` under it.
func show_logo(logo: Texture2D, line: String) -> void:
	show_on_screen("", line)
	var rows := get_node("Screen_Text") as VBoxContainer
	rows.get_child(0).free()
	var picture := TextureRect.new()
	picture.texture = logo
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size.y = LOGO_HEIGHT * SHARP
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rows.add_child(picture)
	rows.move_child(picture, 0)


func _add_picture(rows: VBoxContainer, picture: Texture2D) -> void:
	var side := SCREEN.y * 0.66 * SHARP
	var frame := TextureRect.new()
	frame.name = "Picture"
	var trimmed := AtlasTexture.new()
	trimmed.atlas = picture
	trimmed.region = picture.get_image().get_used_rect()
	frame.texture = trimmed
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.size = Vector2(side, side)
	frame.scale = rows.scale
	frame.position = Vector2(rows.position.x + 22.0, rows.position.y + (SCREEN.y - side / SHARP) * 0.5)
	add_child(frame)
	rows.position.x += side / SHARP * 0.5


## The picture stutters, shrinks to a line and is gone.
func screen_fails() -> void:
	var parts := _on_the_screen()
	var tween := create_tween()
	for strength: float in FLICKERS:
		for part: Control in parts:
			tween.parallel().tween_property(part, "modulate:a", strength, 0.03)
		tween.tween_interval(randf_range(0.04, 0.16))
	var line := ColorRect.new()
	line.color = SCREEN_INK
	line.size = Vector2(SCREEN.x * 0.8, 2)
	line.pivot_offset = line.size * 0.5
	line.position = (get_node("Board") as Node2D).position - line.size * 0.5
	line.modulate.a = 0.0
	add_child(line)
	await tween.finished
	clear_screen()
	line.modulate.a = 1.0
	var out := line.create_tween()
	out.tween_property(line, "scale:x", 0.01, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	out.tween_property(line, "modulate:a", 0.0, 0.2)
	await out.finished
	line.queue_free()


## What a card says when it is read, typed out over the darkness of a spotlight().
func show_answer(picture: Texture2D, title: String, line: String) -> void:
	show_on_screen(title, line, picture)
	var parts := _on_the_screen()
	for part: Control in parts:
		part.z_index = SPOT_Z + 1
	for label: Label in parts[0].get_children():
		label.visible_characters = 0
	for label: Label in parts[0].get_children():
		var typing := label.create_tween()
		typing.tween_property(label, "visible_characters", label.text.length(), label.text.length() / LETTERS_A_SECOND)
		await typing.finished


func _on_the_screen() -> Array:
	return [get_node_or_null("Screen_Text"), get_node_or_null("Picture")].filter(func(part: Node) -> bool: return part != null)


## Every light goes but the one on `at`. Hand what it returns to house_lights().
func spotlight(at: Vector2, seconds: float) -> ColorRect:
	var hall := ColorRect.new()
	hall.size = SPOT_COVER
	hall.position = (get_node("Board") as Node2D).position - SPOT_COVER * 0.5
	hall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hall.z_index = SPOT_Z
	var look := ShaderMaterial.new()
	look.shader = SPOT_SHADER
	look.set_shader_parameter("pool", at)
	look.set_shader_parameter("dark", 0.0)
	hall.material = look
	add_child(hall)
	hall.create_tween().tween_property(look, "shader_parameter/dark", 1.0, seconds)
	return hall


func house_lights(hall: ColorRect, seconds: float) -> void:
	var up := hall.create_tween()
	up.tween_property(hall.material, "shader_parameter/dark", 0.0, seconds)
	await up.finished
	hall.queue_free()


func clear_screen() -> void:
	var picture := get_node_or_null("Picture")
	if picture != null:
		picture.free()
	var old := get_node_or_null("Screen_Text")
	if old != null:
		old.free()

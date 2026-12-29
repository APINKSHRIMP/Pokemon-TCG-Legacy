class_name ChapterCredits
extends CanvasLayer

# ============================================================
# THE CREDITS - after the Gym Challenge, the EX League's last final and the last match in Holon
# ============================================================
# A run of slides, each with the people behind one part of the game and that art on parade under
# their names (CreditsData). There is no skipping it; holding accept or cancel runs it at
# FAST_SPEED. `await ChapterCredits.play(host)` returns on a black screen.
# ============================================================

const LAYER := 95
const FAST_SPEED : float = 4.0
const SLIDE_FADE : float = 0.5
const TITLE_FONT := "res://UI_Themes/Baloo2-ExtraBold.ttf"
const NAME_FONT := "res://UI_Themes/Baloo2-Bold.ttf"
const TITLE_SIZE := 58
const NAME_SIZE := 27
## The fewer names a slide has, the bigger they are: [this many or fewer, size, columns].
const NAME_SIZES := [[6, 52, 1], [12, 40, 2], [99, 29, 3]]
const BIG_SIZE := 92
const TEXT_SIZE := 36
const NAMES_TOP : float = 150.0
const NAME_STAGGER : float = 0.12
const PARADE_H : float = 260.0
const STEP_TIME : float = 0.14
const SPRITE_SCALE : float = 3.0
const SPRITES := "res://Image_Assets/Character_Sprites/Overworld_Sprites/%s.webp"
const POKEMON := "res://Image_Assets/Pokemon_Sprites/Overworld_Sprites/%s.webp"
const OBJECTS := "res://Image_Assets/Map_Objects/%s.png"
const CARD := "res://Image_Assets/Card_Image_Library/%s/Large/%s.webp"
const SLEEVE := "res://Image_Assets/Sleeves/%s.webp"

const PEOPLE_PARADE := ["1Olly_White", "1Ellie_Dress", "1Alexander", "Gym_Challenge_Brock", "Gym_Challenge_Misty",
	"Gym_Challenge_Lt_Surge", "Gym_Challenge_Erika", "Gym_Challenge_Koga", "Gym_Challenge_Sabrina",
	"Gym_Challenge_Blaine", "Gym_Challenge_Giovanni", "Clown", "NinjaBoy", "Chef", "Swimmer_M", "Cheerleader"]
const POKEMON_PARADE := ["133_Eevee", "134_Vaporeon", "135_Jolteon", "136_Flareon", "025_Pikachu", "001_Bulbasaur",
	"004_Charmander", "007_Squirtle", "137_Porygon", "129_Magikarp", "130_Gyarados", "006_Charizard", "039_Jigglypuff",
	"094_Gengar", "149_Dragonite", "054_Psyduck"]
const PLACE_PARADE := [["ssanne", 2.6], ["Bakushin_Taxi", 3.0], ["SeaGallopSmallRight", 3.4], ["FishingBoat", 0.42]]
const CARD_FAN := ["base1-4", "base1-2", "base1-15", "base5-83", "gym2-2", "base3-1", "base2-12"]

## "sections" are Credits.json titles; their names share one slide.
const SLIDES := [
	{"title": "Trainers", "sections": ["Trainers in battle", "Trainers in battle and in the world", "Trainers in the world"],
		"ground": Color("27406b"), "parade": "people", "seconds": 9.0},
	{"title": "Pokémon", "sections": ["Pokémon"], "ground": Color("2f6b4a"), "parade": "pokemon", "seconds": 7.0},
	{"title": "Places and scenery", "sections": ["Places and scenery"], "ground": Color("2b7fa3"), "parade": "places", "seconds": 7.0},
	{"title": "Cards and sleeves", "sections": ["Cards and sleeves", "Card scans and card data"], "ground": Color("7a3550"), "parade": "cards", "seconds": 7.0},
	{"title": "Attack animations and sound", "sections": ["Attack animations and sound"], "ground": Color("5b3b86"), "parade": "attacks", "seconds": 6.0},
]
const DEEP := Color("14161f")
const THANKS := "Almost everything you see and hear in this game was shared for free, by people who love Pokémon as much as you do. Thank you."
const YOU_TEXT := "And you, %s."
const CHAPTERS := {
	1: {"opening": ["The idea was Olly's.", "The real work was done by the people you're about to meet."],
		"title": "Gym Challenge Champion", "end": ["Chapter 1 complete", "Chapter 2 begins"], "friends": ["1Olly_White", "1Ellie_Dress", "1Alexander"]},
	3: {"opening": ["You flew in with a kettle.", "You're going home with a trophy. You've put the kettle in it."],
		"title": "Pokémon EX League Champion", "end": ["Chapter 3 complete", "Chapter 4 begins"], "friends": ["1Ellie_Dress", "1Olly_Jeans_Bag", "1Alexander"]},
	4: {"opening": ["That was the last one.", "Everybody's already asking when the next one is."],
		"title": "Winner of the last tournament, for now", "end": ["Chapter 4 complete", "And the next invitation is yours to write"], "friends": ["1Ellie_Shorts", "1Olly_Jeans_Bag", "1Alexander"]},
}

var _chapter: Dictionary = {}
var _screen := Vector2.ZERO
var _slide: Control = null
var _walkers: Array = []      # {rect, atlas, cell, speed, row}
var _drifters: Array = []     # {node, speed}
var _time : float = 0.0
var _speed : float = 1.0
var _tweens: Array[Tween] = []


static func play(host: Node, chapter: int = 1) -> void:
	var credits := ChapterCredits.new()
	credits._chapter = CHAPTERS[chapter]
	host.add_child(credits)
	await credits._run()


func _init() -> void:
	layer = LAYER


func _run() -> void:
	_screen = get_viewport().get_visible_rect().size
	var ground := ColorRect.new()
	ground.color = Color.BLACK
	ground.size = _screen
	add_child(ground)
	SoundManagerScript.play_bgm(SoundManagerScript.BGM_CREDITS)

	await _show(_opening_slide(), 5.0)
	for slide: Dictionary in SLIDES:
		await _show(_people_slide(slide), float(slide["seconds"]))
	await _show(_words_slide(DEEP, [[THANKS, TEXT_SIZE]]), 5.0)
	await _show(_you_slide(), 7.0)
	SoundManagerScript.fade_out_bgm(4.0)
	for words: String in _chapter["end"]:
		await _show(_words_slide(Color.BLACK, [[words, BIG_SIZE]]), 3.0)
	SoundManagerScript.stop_bgm()


func _process(delta: float) -> void:
	_speed = FAST_SPEED if Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ui_cancel") \
			or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 1.0
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t.is_valid())
	for tween in _tweens:
		tween.set_speed_scale(_speed)
	var step := delta * _speed
	_time += step
	var frame := int(_time / STEP_TIME) % 4
	for w: Dictionary in _walkers:
		(w["rect"] as Control).position.x += float(w["speed"]) * step
		(w["atlas"] as AtlasTexture).region.position.x = frame * (w["cell"] as Vector2).x
	for d: Dictionary in _drifters:
		(d["node"] as Control).position.x += float(d["speed"]) * step


# ============================================================
# SLIDES
# ============================================================

func _show(slide: Control, seconds: float) -> void:
	_slide = slide
	slide.modulate.a = 0.0
	add_child(slide)
	var tween := _tween()
	tween.tween_property(slide, "modulate:a", 1.0, SLIDE_FADE)
	tween.tween_interval(seconds)
	tween.tween_property(slide, "modulate:a", 0.0, SLIDE_FADE)
	await tween.finished
	_walkers.clear()
	_drifters.clear()
	slide.queue_free()


func _tween() -> Tween:
	var tween := create_tween()
	_tweens.append(tween)
	return tween


func _blank(colour: Color) -> Control:
	var slide := Control.new()
	slide.size = _screen
	var ground := ColorRect.new()
	ground.color = colour
	ground.size = _screen
	slide.add_child(ground)
	return slide


func _text(parent: Control, text: String, font_size: int, at: Vector2, width: float, font: String = NAME_FONT,
		colour: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", load(font))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.position = at
	label.size = Vector2(width, 0)
	parent.add_child(label)
	return label


func _opening_slide() -> Control:
	var slide := _blank(DEEP)
	_text(slide, _chapter["opening"][0], TEXT_SIZE, Vector2(0, _screen.y * 0.36), _screen.x)
	var second := _text(slide, _chapter["opening"][1], TEXT_SIZE + 10, Vector2(0, _screen.y * 0.48), _screen.x, TITLE_FONT)
	second.modulate.a = 0.0
	var tween := _tween()
	tween.tween_interval(1.8)
	tween.tween_property(second, "modulate:a", 1.0, 0.6)
	return slide


## Centred lines of [text, size], one under the other.
func _words_slide(colour: Color, lines: Array) -> Control:
	var slide := _blank(colour)
	var y := _screen.y * 0.5 - 60.0 * lines.size()
	for line: Array in lines:
		_text(slide, line[0], line[1], Vector2(_screen.x * 0.12, y), _screen.x * 0.76, TITLE_FONT)
		y += 130.0
	return slide


func _people_slide(data: Dictionary) -> Control:
	var slide := _blank(data["ground"])
	var floor_strip := ColorRect.new()
	floor_strip.color = (data["ground"] as Color).darkened(0.35)
	floor_strip.position = Vector2(0, _screen.y - PARADE_H)
	floor_strip.size = Vector2(_screen.x, PARADE_H)
	slide.add_child(floor_strip)
	_text(slide, data["title"], TITLE_SIZE, Vector2(0, 46), _screen.x, TITLE_FONT)
	_names(slide, data["sections"])
	match str(data["parade"]):
		"people":  _march(slide, SPRITES, PEOPLE_PARADE, 95.0)
		"pokemon": _march(slide, POKEMON, POKEMON_PARADE, 110.0)
		"places":  _drift(slide)
		"cards":   _fan(slide)
		"attacks": _sparks(slide)
	return slide


## Every name in `sections`, centred in as many columns as they need, popping up one by one.
func _names(slide: Control, sections: Array) -> void:
	var names: Array[String] = []
	for section: Dictionary in CreditsData.data().get("sections", []):
		if str(section["title"]) in sections:
			for entry: Dictionary in section["entries"]:
				if not str(entry["name"]) in names:
					names.append(str(entry["name"]))
	var grid := GridContainer.new()
	var fit: Array = NAME_SIZES[-1]
	for row: Array in NAME_SIZES:
		if names.size() <= int(row[0]):
			fit = row
			break
	grid.columns = fit[2]
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 8)
	var width := _screen.x * 0.9
	var holder := CenterContainer.new()
	holder.position = Vector2(0, NAMES_TOP)
	holder.size = Vector2(_screen.x, _screen.y - PARADE_H - NAMES_TOP - 20.0)
	slide.add_child(holder)
	holder.add_child(grid)
	var tween := _tween()
	tween.tween_interval(SLIDE_FADE)
	for who in names:
		var label := Label.new()
		label.text = who
		label.add_theme_font_override("font", load(NAME_FONT))
		label.add_theme_font_size_override("font_size", fit[1])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = (width - 30.0 * (grid.columns - 1)) / grid.columns
		label.modulate.a = 0.0
		grid.add_child(label)
		tween.tween_property(label, "modulate:a", 1.0, NAME_STAGGER)


## Walking sprites crossing the bottom of the screen, some already on it.
func _march(slide: Control, path: String, who: Array, speed: float) -> void:
	var x := _screen.x - 120.0
	for sprite: String in who:
		var walker := _walker(slide, path % sprite, 2, speed)
		if walker == null:
			continue
		walker.position = Vector2(x, _screen.y - PARADE_H * 0.5 - walker.size.y * 0.5)
		x -= walker.size.x * 0.95


## `row` is the sheet's facing row (0 down, 1 left, 2 right, 3 up).
func _walker(slide: Control, path: String, row: int, speed: float) -> TextureRect:
	if not ResourceLoader.exists(path):
		push_warning("ChapterCredits: no art at " + path)
		return null
	var sheet: Texture2D = load(path)
	var cell := sheet.get_size() / 4.0
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(Vector2(0, row * cell.y), cell)
	var rect := TextureRect.new()
	rect.texture = atlas
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = cell * SPRITE_SCALE
	slide.add_child(rect)
	_walkers.append({"rect": rect, "atlas": atlas, "cell": cell, "speed": speed})
	return rect


func _picture(slide: Control, path: String, size: Vector2, pixel: bool) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load(path)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = size
	slide.add_child(rect)
	return rect


## Boats and the taxi sailing by, right to left the way they are drawn.
func _drift(slide: Control) -> void:
	var x := _screen.x * 0.35
	for item: Array in PLACE_PARADE:
		var path: String = OBJECTS % item[0]
		var size: Vector2 = (load(path) as Texture2D).get_size() * float(item[1])
		var rect := _picture(slide, path, size, true)
		rect.position = Vector2(x, _screen.y - PARADE_H * 0.5 - size.y * 0.5)
		_drifters.append({"node": rect, "speed": -90.0})
		x += size.x + 90.0


## A hand of cards dealt along the bottom.
func _fan(slide: Control) -> void:
	var size := Vector2(210, 289)
	var gap := _screen.x / (CARD_FAN.size() + 1.0)
	var tween := _tween()
	tween.tween_interval(SLIDE_FADE)
	for i in CARD_FAN.size():
		var id: String = CARD_FAN[i]
		var path := CARD % [id.get_slice("-", 0), id]
		if not ResourceLoader.exists(path):
			push_warning("ChapterCredits: no art at " + path)
			continue
		var card := _picture(slide, path, size, false)
		card.pivot_offset = size * 0.5
		card.rotation = deg_to_rad((i - (CARD_FAN.size() - 1) * 0.5) * 4.0)
		card.position = Vector2(gap * (i + 1) - size.x * 0.5, _screen.y + 40.0)
		tween.tween_property(card, "position:y", _screen.y - PARADE_H + absf(i - 3) * 14.0, 0.35) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Bursts of coloured pixels going off along the bottom.
func _sparks(slide: Control) -> void:
	var colours := [Color("ff7a3c"), Color("5cc4ff"), Color("ffe14d"), Color("8ee06a"), Color("c58bff"), Color("ff8fc0")]
	for i in colours.size():
		var burst := CPUParticles2D.new()
		burst.position = Vector2(_screen.x * (i + 0.5) / colours.size(), _screen.y - PARADE_H * 0.4)
		burst.amount = 46
		burst.lifetime = 1.3
		burst.explosiveness = 0.9
		burst.preprocess = i * 0.22
		burst.direction = Vector2.UP
		burst.spread = 180.0
		burst.initial_velocity_min = 90.0
		burst.initial_velocity_max = 260.0
		burst.gravity = Vector2(0, 220)
		burst.scale_amount_min = 6.0
		burst.scale_amount_max = 13.0
		burst.color = colours[i]
		slide.add_child(burst)


## The player, their friends and what they did.
func _you_slide() -> Control:
	var slide := _blank(Color("8a6a1f"))
	var who := GameState.get_player_name()
	_text(slide, YOU_TEXT % (who if who != "" else "Champion"), TITLE_SIZE, Vector2(0, 60), _screen.x, TITLE_FONT)
	_text(slide, _chapter["title"], TEXT_SIZE, Vector2(0, 142), _screen.x)
	var stats := [
		["Days", GameState.get_date()],
		["Matches won", int(GameState.progress.get("matches_won", 0))],
		["Opponents beaten", (GameState.progress.get("opponents_beaten", []) as Array).size()],
		["Packs opened", int(GameState.progress.get("packs_opened_total", 0))],
	]
	if GameState.get_fish_caught() > 0:
		stats.append(["Fish caught", GameState.get_fish_caught()])
	var each := _screen.x * 0.84 / stats.size()
	for i in stats.size():
		var x := _screen.x * 0.08 + each * i
		_text(slide, str(stats[i][1]), TITLE_SIZE + 10, Vector2(x, 280), each, TITLE_FONT)
		_text(slide, stats[i][0], NAME_SIZE, Vector2(x, 372), each)
	var line_up: Array = _chapter["friends"].duplicate()
	line_up.insert(2, NpcConditions.worn_sprite())
	var x := _screen.x * 0.5 - line_up.size() * 88.0
	for sprite: String in line_up:
		var walker := _walker(slide, SPRITES % sprite.get_basename(), 0, 0.0)
		if walker != null:
			walker.position = Vector2(x, _screen.y - 300.0)
			x += 176.0
	return slide

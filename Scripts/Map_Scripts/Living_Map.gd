class_name LivingMap
extends Node2D
## What moves in the air and on the ground of a map: chimney smoke, steam, butterflies, moths, petals, leaves, snow, bubbles,
## glints, fires and their light, cloud shadows, gulls and footprints. Where everything is stands in Map_Data/Living/<map>.json
## (made by Utilities/Living_Maps/living_maps.py); a map without one has none of it.
## The small things are one block of squares each, moved on the graphics card alone. Water is Living_Shores.gd, tiles that
## play frames are World_Tile_FX.gd.

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const DIR := "res://Map_Data/Living/"
const ART := "res://Image_Assets/Map_Objects/Living/"
const BITS_SHADER := preload("res://Scripts/Shaders/Living_Bits.gdshader")
const GLOW_SHADER := preload("res://Scripts/Shaders/Living_Glow.gdshader")
const CLOUD_SHADER := preload("res://Scripts/Shaders/Living_Clouds.gdshader")

const SMOKE := 0.0
const BUTTERFLY := 1.0
const MOTH := 2.0
const FALLING := 3.0
const SNOW := 4.0
const GLINT := 5.0
const BUBBLE := 6.0
## List in the .json -> kind, picture row. Each line there is x, y, width, height, how many.
const SWARMS := {
	"butterflies": [BUTTERFLY, 2.0], "petals": [FALLING, 4.0], "leaves": [FALLING, 5.0], "brown_leaves": [FALLING, 6.0],
	"snow": [SNOW, 7.0], "glints": [GLINT, 7.0], "bubbles": [BUBBLE, 3.0],
}
## Over everything on the map; the low ones lie under people.
const AIR_Z := 21
const LOW := ["glints", "bubbles"]
## Picture row, how far the wind takes a puff, how high it climbs, puffs at once.
const PUFFS := {"smoke": [0.0, 15.0, 42.0, 6], "dark_smoke": [8.0, 15.0, 46.0, 7], "steam": [1.0, 4.0, 17.0, 4],
		"plume": [1.0, 34.0, 74.0, 12]}
const MOTHS := 3
const MOTH_ROOM := 9.0
## A lamp's light lies a little below its lantern.
const LAMP_UP := Vector2(0.0, 6.0)
const FIRE_COLOUR := Color(1.0, 0.60, 0.24)
const FLAME_FRAMES := 10
const FLAME_RATE := 9.0

const FEET := Vector2(0.0, 14.0)
const PRINT_CELL := 8.0
const PRINT_STEP := 11.0
const PRINTS := 26
const PRINT_SECONDS := 9.0
const PRINT_COLOURS := {1: Color(0.42, 0.34, 0.20, 0.30), 2: Color(0.36, 0.44, 0.62, 0.38)}   # sand, snow

const GULL := preload("res://Image_Assets/Pokemon_Sprites/Overworld_Sprites/278_Wingull.webp")
const GULL_CELL := 64
## The size every other Pokémon on the map is drawn at.
const GULL_SCALE := OverworldPokemon.SPRITE_SCALE
const GULL_SPEED := 78.0
const GULL_HEIGHT := 96.0
const GULL_WAIT := Vector2(9.0, 38.0)

var _map: Node2D
var _player: Node2D
var _ground: Image
var _ground_at: Vector2
var _prints: Node2D
var _steps: Array = []   # [where, across, colour, when]
var _last_step := Vector2.INF
var _left_foot := false
var _faded := 0.0
var _pieces: Array = []   # [sprite, frames, rate]
var _gulls: Array = []   # [bird, shadow, speed, own beat]
var _clock := 0.0


## Puts a map's life into it, under the feet of `player` where it lies low.
static func add_to(map: Node2D, player: Node2D) -> void:
	var path := DIR + map.scene_file_path.get_file().get_basename() + ".json"
	if not FileAccess.file_exists(path):
		return
	var living := LivingMap.new()
	living.name = "LivingMap"
	living._map = map
	living._player = player
	map.add_child(living)
	map.move_child(living, player.get_index())
	living.global_transform = Transform2D.IDENTITY   # the lists are in world px; some rooms are not at zero
	living._fill(JSON.parse_string(FileAccess.get_file_as_string(path)), GameState.is_motion_reduced())


func _fill(data: Dictionary, still: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	_fires(data, dice, still)
	for piece: Array in data.get("pieces", []):
		_piece(load(ART + String(piece[0])), Vector2(piece[1], piece[2]), int(piece[3]), int(piece[4]), 0.0 if still else float(piece[5]))
	if not still:
		var air := []
		var low := []
		for kind: String in PUFFS:
			var how: Array = PUFFS[kind]
			for spot: Array in data.get(kind, []):
				var first := dice.randf()
				for i in int(how[3]):
					air.append([Vector2(spot[0], spot[1]), Color(SMOKE + fposmod(first + i / float(how[3]), 0.999), how[0], how[1], how[2])])
		for kind: String in SWARMS:
			for area: Array in data.get(kind, []):
				for i in int(area[4]):
					(low if kind in LOW else air).append([Vector2(area[0], area[1]) + Vector2(area[2], area[3]) * 0.5,
							Color(SWARMS[kind][0] + dice.randf_range(0.0, 0.999), SWARMS[kind][1], area[2], area[3])])
		if data.get("moths", false):
			for lamp in _lamps():
				for i in MOTHS:
					air.append([lamp, Color(MOTH + dice.randf_range(0.0, 0.999), 3.0, MOTH_ROOM, MOTH_ROOM)])
		_swarm(air, AIR_Z)
		_swarm(low, 0)
		if data.get("clouds", false):
			_clouds(data["area"])
		if data.get("gulls", false):
			_gull_later()
	if data.has("ground"):
		_ground = (load(DIR + String(data["ground"])) as Texture2D).get_image()
		_ground_at = Vector2(data["area"][0], data["area"][1])
		_prints = Node2D.new()
		_prints.draw.connect(_draw_prints)
		add_child(_prints)
	set_process(_ground != null or not _pieces.is_empty())


func _lamps() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for node in _map.find_children("*", "PointLight2D", true, false):
		var light := node as PointLight2D
		if light is PokemonGlow or light.blend_mode != Light2D.BLEND_MODE_ADD or not light.texture is GradientTexture2D \
				or not bool(light.get_meta(TimeOfDayGrade.LIGHT_WANTED_META, light.visible)):
			continue
		if (light.texture as GradientTexture2D).fill == GradientTexture2D.FILL_RADIAL:
			out.append((light.global_position - LAMP_UP).round())
	return out


## Each one is [where, custom data] for Living_Bits.gdshader.
func _swarm(ones: Array, z: int) -> void:
	if ones.is_empty():
		return
	var look := ShaderMaterial.new()
	look.shader = BITS_SHADER
	look.set_shader_parameter("bits", load(ART + "Living_Bits.png"))
	_squares(ones, look, z)


func _squares(ones: Array, look: ShaderMaterial, z: int) -> void:
	var square := QuadMesh.new()
	square.size = Vector2.ONE
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_2D
	many.use_custom_data = true
	many.mesh = square
	many.instance_count = ones.size()
	var bounds := Rect2(ones[0][0], Vector2.ZERO)
	for i in ones.size():
		var wide: float = ones[i][2] if ones[i].size() > 2 else 1.0
		many.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ONE * wide, 0.0, ones[i][0]))
		many.set_instance_custom_data(i, ones[i][1])
		bounds = bounds.expand(ones[i][0])
	var node := MultiMeshInstance2D.new()
	node.multimesh = many
	node.material = look
	node.z_index = z
	node.modulate = FIRE_COLOUR if look.shader == GLOW_SHADER else Color.WHITE
	add_child(node)
	# The squares wander further than where they start: tell the renderer how far.
	RenderingServer.canvas_item_set_custom_rect(node.get_canvas_item(), true, bounds.grow(1100.0))


func _fires(data: Dictionary, dice: RandomNumberGenerator, still: bool) -> void:
	for spot: Array in data.get("flames", []):
		var strip := load(ART + "Living_Flame.png") as Texture2D
		var flame := _piece(strip, Vector2(spot[0], spot[1] - strip.get_height() * 0.5), 0, FLAME_FRAMES, 0.0 if still else FLAME_RATE, true)
		if spot.size() > 2:
			flame.scale = Vector2.ONE * float(spot[2])
	var pools := []
	for spot: Array in data.get("fires", []):
		pools.append([Vector2(spot[0], spot[1]), Color(dice.randf(), spot[3], spot[4], 0.0), float(spot[2])])
	if not pools.is_empty():
		var look := ShaderMaterial.new()
		look.shader = GLOW_SHADER
		look.set_shader_parameter("still", still)
		_squares(pools, look, AIR_Z)


func _piece(picture: Texture2D, at: Vector2, z: int, count: int, rate: float, shines := false) -> Sprite2D:
	var sprite := Sprite2D.new()
	if shines:
		sprite.add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)
	sprite.texture = picture
	sprite.hframes = count
	sprite.position = at
	sprite.z_index = z
	add_child(sprite)
	if rate > 0.0:
		_pieces.append([sprite, count, rate])
	return sprite


func _clouds(area: Array) -> void:
	var shade := Polygon2D.new()
	var r := Rect2(area[0], area[1], area[2], area[3])
	shade.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var look := ShaderMaterial.new()
	look.shader = CLOUD_SHADER
	look.set_shader_parameter("clouds", load(ART + "Living_Clouds.png"))
	shade.material = look
	shade.z_index = AIR_Z + 1
	add_child(shade)
	shade.visible = TimeOfDayGrade.lights_strength(GameState.clock_hours()) < 0.62


func _process(delta: float) -> void:
	_clock += delta
	for piece: Array in _pieces:
		(piece[0] as Sprite2D).frame = int(_clock * float(piece[2]) + (piece[0] as Sprite2D).position.x * 0.37) % int(piece[1])
	if _ground != null:
		_walk(delta)
	if not _gulls.is_empty():
		_fly(delta)


# ---- footprints ----------------------------------------------------------------------------------

func _walk(delta: float) -> void:
	var feet := _player.global_position + FEET
	var moved := feet - _last_step
	if not _last_step.is_finite() or moved.length() > PRINT_STEP * 6.0:
		_last_step = feet
	elif moved.length() >= PRINT_STEP:
		_last_step = feet
		var cell := Vector2i(((feet - _ground_at) / PRINT_CELL).floor())
		var kind := 0
		if Rect2i(Vector2i.ZERO, _ground.get_size()).has_point(cell):
			kind = roundi(_ground.get_pixelv(cell).r * 255.0 / 80.0)
		if PRINT_COLOURS.has(kind):
			_left_foot = not _left_foot
			var side := moved.normalized().orthogonal() * (3.0 if _left_foot else -3.0)
			_steps.append([(feet - moved * 0.5 + side).round(), absf(moved.x) > absf(moved.y), PRINT_COLOURS[kind], _clock])
			if _steps.size() > PRINTS:
				_steps.pop_front()
			_prints.queue_redraw()
	_faded += delta
	if _faded > 0.4 and not _steps.is_empty():
		_faded = 0.0
		while not _steps.is_empty() and _clock - float(_steps[0][3]) > PRINT_SECONDS:
			_steps.pop_front()
		_prints.queue_redraw()


func _draw_prints() -> void:
	for one: Array in _steps:
		var colour: Color = one[2]
		colour.a *= clampf((PRINT_SECONDS - (_clock - float(one[3]))) / (PRINT_SECONDS * 0.6), 0.0, 1.0)
		var size := Vector2(4.0, 2.0) if one[1] else Vector2(2.0, 3.0)
		_prints.draw_rect(Rect2(one[0] - (size * 0.5).floor(), size), colour)


# ---- gulls ---------------------------------------------------------------------------------------

func _gull_later() -> void:
	await get_tree().create_timer(randf_range(GULL_WAIT.x, GULL_WAIT.y), false).timeout
	var camera := get_viewport().get_camera_2d()
	if _gulls.is_empty() and camera != null and TimeOfDayGrade.lights_strength(GameState.clock_hours()) < 0.5:
		_send_gulls(camera)
	_gull_later()


func _send_gulls(camera: Camera2D) -> void:
	var half := get_viewport_rect().size * 0.5 / camera.zoom
	var way := 1.0 if randf() < 0.5 else -1.0
	var middle := camera.get_screen_center_position()
	var from := Vector2(middle.x - way * (half.x + GULL_CELL), middle.y + randf_range(-0.75, 0.35) * half.y)
	for i in randi_range(1, 3):
		var place := from + Vector2(-way * 40.0 * i, 26.0 * i * (1 if i % 2 == 0 else -1))
		var bird := _gull_sprite(place, way, AIR_Z + 3)
		var shadow := _gull_sprite(place + Vector2(18.0, GULL_HEIGHT), way, 1)
		shadow.modulate = Color(0.05, 0.08, 0.2, 0.22)
		shadow.scale = Vector2(0.8, 0.5) * GULL_SCALE
		_gulls.append([bird, shadow, way * GULL_SPEED, randf() * TAU, half.x * 2.0 + 420.0])
	set_process(true)


func _gull_sprite(at: Vector2, way: float, z: int) -> Sprite2D:
	var bird := Sprite2D.new()
	bird.texture = GULL
	bird.hframes = 4
	bird.vframes = 4
	bird.frame = 8 if way > 0.0 else 4
	bird.scale = Vector2.ONE * GULL_SCALE
	bird.position = at
	bird.z_index = z
	add_child(bird)
	return bird


func _fly(delta: float) -> void:
	for one: Array in _gulls.duplicate():
		var bird: Sprite2D = one[0]
		var shadow: Sprite2D = one[1]
		var beat: float = one[3]
		# Two or three beats, then a long glide.
		var flapping := sin(_clock * 0.9 + beat) > 0.1
		var row := 8 if float(one[2]) > 0.0 else 4
		bird.frame = row + (int(_clock * 7.0 + beat) % 4 if flapping else 0)
		shadow.frame = bird.frame
		var step := Vector2(float(one[2]), 7.0 * sin(_clock * 0.6 + beat)) * delta
		bird.position += step
		shadow.position += step
		one[4] = float(one[4]) - absf(step.x)
		if float(one[4]) <= 0.0:
			bird.queue_free()
			shadow.queue_free()
			_gulls.erase(one)

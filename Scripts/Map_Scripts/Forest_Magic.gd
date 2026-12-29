extends Node2D
## Verdant Forest's magic: mushrooms that glow after dark, fireflies in the evening, cool shade under the
## trees and thin fog at night. Where everything stands is in DATA: one line per mushroom and
## per plant (ferns and bluebells), [x, y of its foot, picture], and the squares the fireflies live in.
## Everything is drawn in blocks, so that only what is on the screen costs anything.

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const DATA := "res://Map_Data/Verdant_Forest_Magic.json"
const MUSHROOMS := preload("res://Image_Assets/Map_Objects/Forest/Glow_Mushrooms.png")
const MUSHROOMS_LIT := preload("res://Image_Assets/Map_Objects/Forest/Glow_Mushrooms_Lit.png")
const PLANTS := preload("res://Image_Assets/Map_Objects/Forest/Forest_Plants.png")
const SHADE := preload("res://Image_Assets/Map_Objects/Forest/Forest_Shade.png")
const MUSHROOM_SHADER := preload("res://Scripts/Shaders/Forest_Mushroom.gdshader")
const GLOW_SHADER := preload("res://Scripts/Shaders/Forest_Glow.gdshader")
const SHADE_SHADER := preload("res://Scripts/Shaders/Forest_Shade.gdshader")
const FOG_SHADER := preload("res://Scripts/Shaders/Forest_Fog.gdshader")
const FIREFLY_SHADER := preload("res://Scripts/Shaders/Forest_Fireflies.gdshader")

const BLOCK := 512.0
## Over people and tree shade, under the crowns (15).
const GLOW_Z := 11
const CROWN_Z := 16
const FIREFLY_SIDE := 72.0
const GLOW_COLOURS := {
	"teal": Color(0.25, 0.95, 0.80), "blue": Color(0.30, 0.65, 1.0), "violet": Color(0.65, 0.40, 1.0),
	"rose": Color(1.0, 0.40, 0.62), "gold": Color(1.0, 0.72, 0.28), "coral": Color(1.0, 0.50, 0.32), "pale": Color(0.25, 0.95, 0.80),
}
## How wide a pool of light each size gives, and how strong.
const GLOW_SIZES := {
	"giant": [150.0, 0.26], "tall": [116.0, 0.25], "big": [84.0, 0.30], "medium": [60.0, 0.26], "small": [40.0, 0.22], "tiny": [28.0, 0.18],
}
## These also cast a real light, stop feet and stand in front of whoever walks behind them.
const LANDMARKS := {"giant": 230.0, "tall": 170.0}
const SOLID := ["giant", "tall", "big"]
const LANDMARK_ENERGY := 0.55
## The street lamps' share of their usual light, so that the forest between them stays dark.
const LAMPS := 0.6
## Fog and its strength at that hour: none before the night.
const FOG_HOUR := 20.0
const FOG_AT_FIRST := 0.6
const FOG_FULL_HOUR := 22.0
const GLOW_START_HOUR := 13.0
const GLOW_FULL_HOUR := 20.0
## By day the caps keep a faint shine.
const GLOW_BY_DAY := 0.3
const SHADE_BY_DAY := 0.42
const CROWNS_BY_DAY := 0.45

var _player: Node2D
var _landmarks: Array[Sprite2D] = []
var _fog: ShaderMaterial
var _caps: ShaderMaterial
var _pools: ShaderMaterial
var _swarm: ShaderMaterial
var _pool: GradientTexture2D


func setup(player: Node2D) -> void:
	_player = player
	name = "ForestMagic"
	var still := GameState.is_motion_reduced()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var area := Rect2(data["area"][0], data["area"][1], data["area"][2], data["area"][3])
	_pool = _pool_texture()

	_shade(area, false, SHADE_BY_DAY, 0)
	_shade(area, true, CROWNS_BY_DAY, CROWN_Z)
	_plants(data)
	_mushrooms(data, still)
	_fog = _material(FOG_SHADER, {"size": area.size, "speed": 0.0 if still else 1.0})
	_quad(area, _fog, 0)
	_fireflies(data["fireflies"], still)
	show_hour(GameState.clock_hours())
	for lamp in player.get_parent().find_children("ForestLamp*"):
		(lamp.get_node("PointLight2D2") as PointLight2D).energy *= LAMPS


func show_hour(hours: float) -> void:
	var glow := clampf(inverse_lerp(GLOW_START_HOUR, GLOW_FULL_HOUR, hours), 0.0, 1.0)
	_caps.set_shader_parameter("strength", maxf(glow, GLOW_BY_DAY))
	_pools.set_shader_parameter("strength", glow)
	_swarm.set_shader_parameter("strength", glow)
	var amount := 0.0 if hours < FOG_HOUR else clampf(remap(hours, FOG_HOUR, FOG_FULL_HOUR, FOG_AT_FIRST, 1.0), 0.0, 1.0)
	_fog.set_shader_parameter("amount", amount)
	(get_node("Fog") as CanvasItem).visible = amount > 0.0


## Whoever walks behind a big one is behind it.
func _process(_delta: float) -> void:
	var feet := _player.global_position.y + 15.0
	for mushroom in _landmarks:
		mushroom.z_index = 1 if mushroom.global_position.y > feet else 0


## They don't glow: the time of day and the lamps colour them like everything else on the ground.
func _plants(data: Dictionary) -> void:
	var blocks := {}
	for m: Array in data["plants"]:
		var p: Array = data["plant_pictures"][m[2]]
		var foot := Vector2(m[0], m[1])
		var from := Rect2(p[0], p[1], p[2], p[3])
		blocks.get_or_add(Vector2i((foot / BLOCK).floor()), []).append([Rect2(foot - Vector2(floorf(from.size.x * 0.5), from.size.y), from.size), from])
	for block: Vector2i in blocks:
		_block(null, 0, func(canvas: Node2D) -> void:
			for one: Array in blocks[block]:
				canvas.draw_texture_rect_region(PLANTS, one[0], one[1]))


func _mushrooms(data: Dictionary, still: bool) -> void:
	_caps = _material(MUSHROOM_SHADER, {"lit": MUSHROOMS_LIT})
	_pools = _material(GLOW_SHADER, {"breath": 0.0 if still else 0.14})
	var pictures: Dictionary = data["pictures"]
	var blocks := {}
	var pools := {}
	var body := StaticBody2D.new()
	add_child(body)
	for m: Array in data["mushrooms"]:
		var foot := Vector2(m[0], m[1])
		var kind := String(m[2]).get_slice("/", 0)
		var size := String(m[2]).get_slice("/", 1)
		var block := Vector2i((foot / BLOCK).floor())
		var height := 10.0
		if pictures.has(m[2]):
			var p: Array = pictures[m[2]]
			var from := Rect2(p[0], p[1], p[2], p[3])
			var to := Rect2(foot - Vector2(floorf(from.size.x * 0.5), from.size.y), from.size)
			height = from.size.y
			if LANDMARKS.has(size):
				_landmark(from, foot, GLOW_COLOURS[kind], LANDMARKS[size])
			else:
				blocks.get_or_add(block, []).append([to, from])
			if size in SOLID:
				_solid(body, foot, from.size.x * 0.42)
		var wide: float = GLOW_SIZES[size][0]
		var colour: Color = GLOW_COLOURS[kind]
		colour.a = GLOW_SIZES[size][1]
		var middle := foot - Vector2(0.0, height * 0.3)
		pools.get_or_add(block, []).append([Rect2(middle - Vector2(wide, wide * 0.8) * 0.5, Vector2(wide, wide * 0.8)), colour])
	for block: Vector2i in blocks:
		_block(_caps, 0, func(canvas: Node2D) -> void:
			for one: Array in blocks[block]:
				canvas.draw_texture_rect_region(MUSHROOMS, one[0], one[1]))
	for block: Vector2i in pools:
		_block(_pools, GLOW_Z, func(canvas: Node2D) -> void:
			for one: Array in pools[block]:
				canvas.draw_texture_rect(_pool, one[0], false, one[1]))


func _block(look: Material, z: int, draws: Callable) -> void:
	var canvas := Node2D.new()
	canvas.material = look
	canvas.z_index = z
	canvas.draw.connect(draws.bind(canvas))
	add_child(canvas)


func _landmark(from: Rect2, foot: Vector2, colour: Color, wide: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = MUSHROOMS
	sprite.region_enabled = true
	sprite.region_rect = from
	sprite.centered = false
	sprite.offset = Vector2(-floorf(from.size.x * 0.5), -from.size.y)
	sprite.position = foot
	sprite.material = _caps
	add_child(sprite)
	_landmarks.append(sprite)
	var light := PointLight2D.new()
	light.texture = _pool
	light.texture_scale = wide / _pool.get_width()
	light.position = Vector2(0.0, -from.size.y * 0.4)
	light.color = colour
	light.energy = LANDMARK_ENERGY
	light.set_meta(TimeOfDayGrade.LIGHT_WANTED_META, true)
	light.set_meta(TimeOfDayGrade.LIGHT_FULL_ENERGY_META, LANDMARK_ENERGY)
	sprite.add_child(light)


func _solid(body: StaticBody2D, foot: Vector2, wide: float) -> void:
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = Vector2(wide, 5.0)
	shape.position = foot - Vector2(0.0, 3.0)
	body.add_child(shape)


func _fireflies(spots: Array, still: bool) -> void:
	var square := QuadMesh.new()
	square.size = Vector2.ONE * FIREFLY_SIDE
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_2D
	swarm.use_custom_data = true
	swarm.mesh = square
	swarm.instance_count = spots.size()
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	for i in spots.size():
		swarm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(spots[i][0], spots[i][1])))
		swarm.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf_range(0.1, 0.8)))
	var flies := MultiMeshInstance2D.new()
	flies.name = "Fireflies"
	flies.multimesh = swarm
	_swarm = _material(FIREFLY_SHADER, {"side": FIREFLY_SIDE, "speed": 0.0 if still else 1.0})
	flies.material = _swarm
	flies.z_index = CROWN_Z
	add_child(flies)


func _shade(area: Rect2, crowns: bool, amount: float, z: int) -> void:
	var sheet := _quad(area, _material(SHADE_SHADER, {"crowns": crowns, "amount": amount}), z, SHADE)
	sheet.name = "Crown_Shade" if crowns else "Ground_Shade"
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _quad(area: Rect2, look: Material, z: int, picture: Texture2D = null) -> Sprite2D:
	var sheet := Sprite2D.new()
	sheet.name = "Fog"
	sheet.texture = picture if picture != null else _pool
	sheet.centered = false
	sheet.position = area.position
	sheet.scale = area.size / sheet.texture.get_size()
	sheet.material = look
	sheet.z_index = z
	add_child(sheet)
	return sheet


func _material(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	for key: String in values:
		look.set_shader_parameter(key, values[key])
	return look


func _pool_texture() -> GradientTexture2D:
	var fall := Gradient.new()
	fall.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fall.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
	fall.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0)])
	var pool := GradientTexture2D.new()
	pool.gradient = fall
	pool.fill = GradientTexture2D.FILL_RADIAL
	pool.fill_from = Vector2(0.5, 0.5)
	pool.fill_to = Vector2(1.0, 0.5)
	pool.width = 512
	pool.height = 512
	pool.use_hdr = true
	return pool

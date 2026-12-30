class_name CrystalGlow
extends MultiMeshInstance2D
## The glow of every crystal on a map, one soft pool of its own colour each. Where they are stands in
## Map_Data/<map>_Glows.json (area_crystal.py): x, y, width, colour.

const SHADER := preload("res://Scripts/Shaders/Crystal_Glow.gdshader")
const FILE := "res://Map_Data/%s_Glows.json"
const COLOURS := {"blue": Color(0.16, 0.38, 0.80), "turquoise": Color(0.08, 0.60, 0.54), "violet": Color(0.44, 0.24, 0.80), "rose": Color(0.74, 0.18, 0.40),
		"white": Color(0.40, 0.40, 0.56), "green": Color(0.14, 0.60, 0.24), "amber": Color(0.70, 0.42, 0.06)}
const FLAT := 0.8
const GLOW_Z := 11

var _look := ShaderMaterial.new()


static func add_to(map: BaseMapScene, strength: float) -> CrystalGlow:
	var glow := CrystalGlow.new()
	glow._fill(JSON.parse_string(FileAccess.get_file_as_string(FILE % map.get_map_data_name())))
	glow.set_strength(strength)
	map.add_child(glow)
	return glow


func set_strength(strength: float) -> void:
	_look.set_shader_parameter("strength", strength)


func _fill(spots: Array) -> void:
	_look.shader = SHADER
	if GameState.is_motion_reduced():
		_look.set_shader_parameter("breath", 0.0)
	material = _look
	z_index = GLOW_Z
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_2D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = spots.size()
	for i in spots.size():
		var spot: Array = spots[i]
		var wide := float(spot[2])
		many.set_instance_transform_2d(i, Transform2D(Vector2(wide, 0.0), Vector2(0.0, wide * FLAT), Vector2(spot[0], spot[1])))
		many.set_instance_color(i, COLOURS[spot[3]])
		many.set_instance_custom_data(i, Color(randf(), 0.0, 0.0))
	multimesh = many

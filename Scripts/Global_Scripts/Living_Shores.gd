extends RefCounted
## LIVING SHORES -- what a map's water does pixel by pixel: foam on walls and rocks, waves on sand, streams, waterfalls,
## basins. Pictures and lists come from Utilities/Living_Maps/shores.py; World_Time_Grade.gdshader does the moving.
##
## Used via preload (no class_name).

const DIR := "res://Map_Data/Living/"
const ACROSS := 32   # blocks in a row of the picture

static var _shores := {}   # map -> what for_map gives


## {picture, index, at, layers} for this map, or {} when it has no water.
static func for_map(map: Node) -> Dictionary:
	var title := map.scene_file_path.get_file().get_basename()
	if _shores.has(title):
		return _shores[title]
	var shore := {}
	var path := DIR + title + "_Shore.json"
	if FileAccess.file_exists(path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var index := Image.create(int(data["size"][0]), int(data["size"][1]), false, Image.FORMAT_RG8)
		var blocks: Array = data["blocks"]
		for i in blocks.size():
			index.set_pixel(int(blocks[i][0]), int(blocks[i][1]), Color8(i % ACROSS + 1, i / ACROSS, 0))
		shore = {"picture": load(DIR + title + "_Shore.png"), "index": ImageTexture.create_from_image(index),
				"at": Vector2(data["at"][0], data["at"][1]), "layers": data["layers"], "title": title}
	_shores[title] = shore
	return shore


## The same, but {} for a layer with no water in it.
static func for_layer(map: Node, layer: Node) -> Dictionary:
	var shore := for_map(map)
	if shore.is_empty() or not (shore["layers"] as Array).has(str(map.get_path_to(layer))):
		return {}
	return shore


static func put_on(material: ShaderMaterial, shore: Dictionary) -> void:
	material.set_shader_parameter("has_shore", true)
	material.set_shader_parameter("shore_map", shore["picture"])
	material.set_shader_parameter("shore_index", shore["index"])
	material.set_shader_parameter("shore_at", shore["at"])

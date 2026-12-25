class_name CloudCover
extends ColorRect
## A map stuck inside a cloud: only the few steps round the player can be seen (Cloud_Cover.gdshader).

const SHADER := preload("res://Scripts/Shaders/Cloud_Cover.gdshader")
const OVER_EVERYTHING := 900

var _player: Node2D


## Over `area` of the map (its own pixels).
static func lay_over(map: BaseMapScene, area: Rect2) -> CloudCover:
	var cover := CloudCover.new()
	cover.name = "Clouds"
	cover.position = area.position
	cover.size = area.size
	cover.z_index = OVER_EVERYTHING
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.material = ShaderMaterial.new()
	cover.material.shader = SHADER
	cover.material.set_shader_parameter("area", area.size)
	cover._player = map.get_node_or_null("Player") as Node2D
	map.add_child(cover)
	return cover


func _process(_delta: float) -> void:
	if _player != null and is_instance_valid(_player):
		(material as ShaderMaterial).set_shader_parameter("player", _player.global_position - global_position)

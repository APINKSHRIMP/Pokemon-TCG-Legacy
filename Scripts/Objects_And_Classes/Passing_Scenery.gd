class_name PassingScenery
extends Sprite2D
## One strip of scenery (or whatever travels in front of it) with its own hour of the day, see
## Passing_Scenery.gdshader. A "_Open_Lights" picture beside its own lights up after dark.

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const SCENERY := preload("res://Scripts/Shaders/Passing_Scenery.gdshader")

## Its px a second at full speed.
var speed := 0.0


static func open(picture: String, px_a_second: float = 0.0) -> PassingScenery:
	var strip := PassingScenery.new()
	strip.speed = px_a_second
	strip.texture = load(picture)
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	strip.centered = false
	strip.region_enabled = true
	strip.region_rect = Rect2(Vector2.ZERO, strip.texture.get_size())
	var look := ShaderMaterial.new()
	look.shader = SCENERY
	strip.material = look
	strip.add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)
	var lights := "%s%s.%s" % [picture.get_basename(), TimeOfDayGrade.OPEN_LIGHTS_SUFFIX.get_basename(), picture.get_extension()]
	if ResourceLoader.exists(lights):
		strip.look("has_lights", true)
		strip.look("lights_texture", load(lights))
	return strip


## Sets one of the shader's uniforms.
func look(setting: String, value: Variant) -> void:
	(material as ShaderMaterial).set_shader_parameter(setting, value)


## Shows `width` px of it, the first one `from` px along.
func show_from(from: float, width: float) -> void:
	region_rect.position.x = from
	region_rect.size.x = width


func show_hour(hours: float, lit: bool = false) -> void:
	TimeOfDayGrade.tint(material, hours, lit)

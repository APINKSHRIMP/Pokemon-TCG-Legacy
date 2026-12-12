class_name CoinSparkle
extends CPUParticles2D

## The sparkle over a picked coin, in the coin's own colour. Stays on its coin until freed.

var _target: Control = null


static func over(parent: Node, target: Control, coin_name: String) -> CoinSparkle:
	var s := CoinSparkle.new()
	s._target = target
	s.z_index               = 50
	s.amount                = 20
	s.lifetime              = 0.9
	s.emission_shape        = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	s.emission_rect_extents = target.size / 2.0
	s.direction             = Vector2.ZERO
	s.gravity               = Vector2.ZERO
	s.scale_amount_min      = 3.0
	s.scale_amount_max      = 6.0

	var colour := colour_for(coin_name)
	var bright := colour.lightened(1.0)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(bright, 0.0))
	ramp.add_point(0.3, colour)
	ramp.add_point(0.5, bright)
	ramp.set_color(3, Color(colour, 0.0))
	s.color_ramp = ramp

	parent.add_child(s)
	s._process(0.0)
	return s


func _process(_delta: float) -> void:
	if _target != null and is_instance_valid(_target):
		global_position = _target.global_position + _target.size / 2.0


## Coins are named after their colour ("Pikachu Gold 1").
static func colour_for(coin_name: String) -> Color:
	var n := coin_name.to_lower()
	if " red"    in n: return Color(1.0, 0.2,  0.2)
	if " gold"   in n: return Color(1.0, 0.85, 0.2)
	if " silver" in n: return Color(0.85, 0.85, 0.9)
	if " blue"   in n: return Color(0.3,  0.5,  1.0)
	if " green"  in n: return Color(0.2,  0.9,  0.3)
	if " pink"   in n: return Color(1.0,  0.2,  0.7)
	if " purple" in n: return Color(0.55, 0.1,  1.0)
	if " black"  in n: return Color(0.0,  0.0,  0.0)
	if " brown"  in n: return Color(0.5,  0.3,  0.2)
	return Color(1.0, 1.0, 1.0)

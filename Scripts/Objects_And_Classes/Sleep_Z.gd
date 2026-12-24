class_name SleepZ
extends Label
## The "z" that keeps floating up off the head of somebody fast asleep. Free it to wake them.

const PERIOD := 1.8
const RISE := Vector2(4.0, -10.0)
const FONT_SIZE := 9

var _start := Vector2.ZERO


## `at`: where it starts, in the sleeper's own space.
static func over(sleeper: Node2D, at: Vector2) -> SleepZ:
	var z := SleepZ.new()
	z._start = at
	z.text = "z"
	z.add_theme_font_size_override("font_size", FONT_SIZE)
	z.add_theme_color_override("font_color", Color.WHITE)
	z.add_theme_color_override("font_outline_color", Color(0.1, 0.1, 0.2))
	z.add_theme_constant_override("outline_size", 3)
	z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z.z_index = 5
	z.modulate.a = 0.0
	sleeper.add_child(z)
	return z


func _ready() -> void:
	var tween := create_tween().set_loops()
	tween.tween_callback(func() -> void:
		position = _start
		modulate.a = 0.0)
	tween.tween_property(self, "modulate:a", 1.0, PERIOD * 0.3)
	tween.parallel().tween_property(self, "position", _start + RISE, PERIOD)
	tween.tween_property(self, "modulate:a", 0.0, PERIOD * 0.3)

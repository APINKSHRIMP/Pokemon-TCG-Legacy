extends ColorRect
## The lighthouse lamp: two beams going round all night (Lighthouse_Beam.gdshader).

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")
const SECONDS_A_TURN := 16.0


func _process(_delta: float) -> void:
	var strength := TimeOfDayGrade.lights_strength(GameState.clock_hours())
	visible = strength > 0.0
	var beams := material as ShaderMaterial
	beams.set_shader_parameter("strength", strength)
	beams.set_shader_parameter("turn", fmod(Time.get_ticks_msec() / 1000.0 / SECONDS_A_TURN, 1.0) * TAU)

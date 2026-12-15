extends Node2D

# ============================================================
# WINDMILL TWINKLE -- the glint on the spot where Mewtwo appears
# ============================================================
# A four-pointed pixel star swelling and shrinking, with smaller glints around it.
# ============================================================

const TimeOfDayGrade := preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")

const STAR_PERIOD := 1.6       ## seconds for the main star to swell and fade once
const STAR_ARM := 7            ## its longest arm, px
const GLINT_EVERY := 0.35
const GLINT_LIFE := 0.7
const GLINT_ARM := 3
const GLINT_SPREAD := Vector2(16, 14)
const CORE := Color(1.0, 1.0, 1.0)
const EDGE := Color(0.82, 0.62, 1.0)

var _time := 0.0
var _until_glint := 0.0
var _glints: Array[Dictionary] = []


func _init() -> void:
	z_index = 2
	add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)   # it glows: the night never dims it


func _process(delta: float) -> void:
	if MapManager.overworld_paused:
		return
	_time += delta
	_until_glint -= delta
	if _until_glint <= 0.0:
		_until_glint = GLINT_EVERY * randf_range(0.7, 1.4)
		_glints.append({"age": 0.0, "at": Vector2(randf_range(-GLINT_SPREAD.x, GLINT_SPREAD.x),
				randf_range(-GLINT_SPREAD.y, GLINT_SPREAD.y)).round()})
	for g in _glints:
		g["age"] += delta
	_glints = _glints.filter(func(g: Dictionary) -> bool: return g["age"] < GLINT_LIFE)
	queue_redraw()


func _draw() -> void:
	_star(Vector2.ZERO, STAR_ARM, absf(sin(_time * PI / STAR_PERIOD)))
	for g in _glints:
		_star(g["at"], GLINT_ARM, sin(PI * float(g["age"]) / GLINT_LIFE))


## One star `strength` (0-1) of the way to full size and brightness.
func _star(at: Vector2, arm: int, strength: float) -> void:
	var reach := roundi(arm * strength)
	var c := CORE
	c.a = strength
	draw_rect(Rect2(at, Vector2.ONE), c)
	for i in range(1, reach + 1):
		var k := float(i) / float(arm)
		var col := CORE.lerp(EDGE, k)
		col.a = strength * (1.0 - k * 0.7)
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_rect(Rect2(at + dir * i, Vector2.ONE), col)

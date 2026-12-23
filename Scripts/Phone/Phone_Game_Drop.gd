extends PhoneGame

## Floors rise up the screen, each with a gap. Roll the ball through; if a floor carries it off the top, it is over.
## The mouse only sets where the ball heads: it rolls there at the same speed the keys and pad give.

const BALL_R := 12.0
const ROLL_SPEED := 265.0
const FALL_GRAVITY := 1100.0
const FALL_MAX := 420.0
const FLOOR_H := 10.0
const FLOOR_SPACING := 92.0
const GAP_START := 84.0
const GAP_END := 50.0
const RISE_START := 62.0
const RISE_END := 175.0
const FULL_SPEED_AT := 70.0       ## the score by which it is as hard as it gets
const FLOOR_COLOURS := [Color("4F8FD6"), Color("58B368"), Color("E0A13C"), Color("C8599A"), Color("7E63CE")]

var _ball := Vector2.ZERO
var _fall := 0.0
var _turn := 0.0
var _floors: Array = []       ## {"y", "gap", "width", "passed"}
var _mouse_x := -1.0          ## where the mouse wants the ball, -1 while the keys or pad have it


func hints() -> Array:
	return [["move", "Roll the ball"]]


func _ready() -> void:
	_ball = Vector2(size.x * 0.5, 60.0)
	var y := 290.0
	while y < size.y + FLOOR_SPACING:
		_add_floor(y)
		y += FLOOR_SPACING


func _hardness() -> float:
	return clampf(score / FULL_SPEED_AT, 0.0, 1.0)


func _add_floor(y: float) -> void:
	var width := lerpf(GAP_START, GAP_END, _hardness())
	_floors.append({"y": y, "gap": randf_range(6.0, size.x - width - 6.0), "width": width, "passed": false})


func game_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse_x = clampf((get_global_transform_with_canvas().affine_inverse() * event.position).x, 0.0, size.x)


func _process(delta: float) -> void:
	if over:
		return
	var dir := held_direction()
	if dir != 0.0:
		_mouse_x = -1.0
	var step := dir * ROLL_SPEED * delta
	if _mouse_x >= 0.0:
		step = clampf(_mouse_x - _ball.x, -ROLL_SPEED * delta, ROLL_SPEED * delta)
	_ball.x = clampf(_ball.x + step, BALL_R, size.x - BALL_R)
	_turn += step / BALL_R

	var rise := lerpf(RISE_START, RISE_END, _hardness()) * delta
	for f in _floors:
		f["y"] -= rise
	_fall = minf(_fall + FALL_GRAVITY * delta, FALL_MAX)
	var to_y := _ball.y + _fall * delta
	for f in _floors:
		var top: float = f["y"]
		var in_gap: bool = _ball.x - BALL_R * 0.6 > f["gap"] and _ball.x + BALL_R * 0.6 < f["gap"] + f["width"]
		if not in_gap and _ball.y + BALL_R <= top + rise + 1.0 and to_y + BALL_R >= top:
			to_y = top - BALL_R
			_fall = 0.0
		elif not f["passed"] and to_y - BALL_R > top + FLOOR_H:
			f["passed"] = true
			score += 1
	_ball.y = minf(to_y, size.y - BALL_R)
	if _floors[0]["y"] < -FLOOR_H:
		_floors.pop_front()
	if _floors[-1]["y"] < size.y:
		_add_floor(_floors[-1]["y"] + FLOOR_SPACING)
	if _ball.y - BALL_R < 0.0:
		over = true
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for i in _floors.size():
		var f: Dictionary = _floors[i]
		var colour: Color = FLOOR_COLOURS[int(f["gap"]) % FLOOR_COLOURS.size()]
		draw_rect(Rect2(0, f["y"], f["gap"], FLOOR_H), colour)
		draw_rect(Rect2(f["gap"] + f["width"], f["y"], size.x, FLOOR_H), colour)
	draw_pokeball(_ball, BALL_R, _turn)

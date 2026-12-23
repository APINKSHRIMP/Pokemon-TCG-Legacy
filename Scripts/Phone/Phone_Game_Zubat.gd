extends PhoneGame

## One button: tap to flap a Zubat through the gaps between the cave's rocks.

const X := 92.0
const BODY := 10.0                ## half the size that can hit something
const SPRITE_PX := 68.0
const GRAVITY := 980.0
const FLAP := -305.0
const ROCK_W := 48.0
const ROCK_SPACING := 178.0
const SPEED_START := 118.0
const SPEED_END := 190.0
const GAP_START := 148.0
const GAP_END := 104.0
const FULL_SPEED_AT := 40.0
const ROCK := Color("453F5C")
const ROCK_EDGE := Color("2B273B")

var _y := 0.0
var _speed := 0.0
var _started := false
var _rocks: Array = []        ## {"x", "gap" (its middle), "height", "passed"}
var _time := 0.0
var _frames: Array = []


func hints() -> Array:
	return [["accept", "Flap"]]


func _ready() -> void:
	_y = size.y * 0.42
	for column in 4:
		_frames.append(pokemon_frame("041_Zubat", column, 2))
	_add_rock(size.x + 60.0)


func _hardness() -> float:
	return clampf(score / FULL_SPEED_AT, 0.0, 1.0)


func _add_rock(x: float) -> void:
	var height := lerpf(GAP_START, GAP_END, _hardness())
	var last: float = _rocks[-1]["gap"] if not _rocks.is_empty() else size.y * 0.5
	var gap := clampf(last + randf_range(-130.0, 130.0), height * 0.5 + 24.0, size.y - height * 0.5 - 24.0)
	_rocks.append({"x": x, "gap": gap, "height": height, "passed": false})


func game_input(event: InputEvent) -> void:
	if is_tap(event):
		_started = true
		_speed = FLAP


func _process(delta: float) -> void:
	if over:
		return
	_time += delta
	queue_redraw()
	if not _started:
		return
	_speed += GRAVITY * delta
	_y += _speed * delta
	var travel := lerpf(SPEED_START, SPEED_END, _hardness()) * delta
	for r in _rocks:
		r["x"] -= travel
		if absf(r["x"] + ROCK_W * 0.5 - X) < ROCK_W * 0.5 + BODY and absf(_y - r["gap"]) > r["height"] * 0.5 - BODY:
			over = true
		if not r["passed"] and r["x"] + ROCK_W < X:
			r["passed"] = true
			score += 1
	if _rocks[0]["x"] < -ROCK_W:
		_rocks.pop_front()
	if _rocks[-1]["x"] < size.x:
		_add_rock(_rocks[-1]["x"] + ROCK_SPACING)
	if _y > size.y - BODY or _y < BODY:
		over = true


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("8C86B8"))
	for r in _rocks:
		var top: float = r["gap"] - r["height"] * 0.5
		var bottom: float = r["gap"] + r["height"] * 0.5
		for part in [Rect2(r["x"], 0, ROCK_W, top), Rect2(r["x"], bottom, ROCK_W, size.y - bottom)]:
			draw_rect(part, ROCK)
			draw_rect(part, ROCK_EDGE, false, 3.0)
	var frame: Texture2D = _frames[int(_time * 9.0) % _frames.size()]
	if frame != null:
		var tilt := clampf(_speed / 900.0, -0.4, 0.6)
		draw_set_transform(Vector2(X, _y), tilt)
		draw_texture_rect(frame, Rect2(-SPRITE_PX * 0.5, -SPRITE_PX * 0.5, SPRITE_PX, SPRITE_PX), false)
		draw_set_transform(Vector2.ZERO)
	if not _started:
		var font := UITheme.font("name")
		draw_string(font, Vector2(0, size.y * 0.7), "%s to flap" % Phone.key_name("accept"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, INK)

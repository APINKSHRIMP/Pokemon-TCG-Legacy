extends PhoneGame

## One button: a slab slides across the top; tap to drop it. Whatever hangs over is cut off, so the pile narrows.
## A Slowpoke sits on the pile. A perfect drop keeps the full width.

const SLAB_H := 24.0
const START_W := 170.0
const PERFECT := 5.0              ## px out and still perfect
const PERFECT_GROW := 6.0         ## width a perfect drop wins back
const SPEED_START := 150.0
const SPEED_END := 330.0
const FULL_SPEED_AT := 40.0
const BASE_Y := 0.78              ## where the top of the pile rests, as a share of the height
const SPRITE_PX := 62.0
const FALL_TIME := 0.7

var _pile: Array = []         ## Vector2(left, width), bottom first
var _x := 0.0
var _dir := 1.0
var _view := 0.0              ## how far the pile has scrolled down, eased
var _scraps: Array = []       ## {"rect", "age"} falling off-cuts
var _slowpoke: Texture2D = null


func hints() -> Array:
	return [["accept", "Drop the block"]]


func _ready() -> void:
	_slowpoke = pokemon_frame("079_Slowpoke", 0, 0)
	_pile.append(Vector2((size.x - START_W) * 0.5, START_W))


func game_input(event: InputEvent) -> void:
	if is_tap(event):
		_drop()


func _drop() -> void:
	var under: Vector2 = _pile[-1]
	var width := under.y
	var offset := _x - under.x
	if absf(offset) <= PERFECT:
		width = minf(under.y + PERFECT_GROW, START_W)
		_pile.append(Vector2(clampf(under.x - (width - under.y) * 0.5, 0.0, size.x - width), width))
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select, 1.25)
	else:
		width -= absf(offset)
		if width <= 0.0:
			over = true
			return
		var left := maxf(_x, under.x)
		var scrap_x := _x if offset < 0.0 else left + width
		_scraps.append({"rect": Rect2(scrap_x, _pile.size(), absf(offset), SLAB_H), "age": 0.0})
		_pile.append(Vector2(left, width))
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_select_button)
	score += 1
	_dir = 1.0 if randf() < 0.5 else -1.0
	_x = 0.0 if _dir > 0.0 else size.x - _pile[-1].y


func _process(delta: float) -> void:
	if over:
		return
	var width: float = _pile[-1].y
	_x += _dir * lerpf(SPEED_START, SPEED_END, clampf(score / FULL_SPEED_AT, 0.0, 1.0)) * delta
	if _x <= 0.0 or _x >= size.x - width:
		_x = clampf(_x, 0.0, size.x - width)
		_dir = -_dir
	_view = lerpf(_view, (_pile.size() - 1) * SLAB_H, 1.0 - exp(-10.0 * delta))
	for s in _scraps:
		s["age"] += delta
	_scraps = _scraps.filter(func(s: Dictionary) -> bool: return s["age"] < FALL_TIME)
	queue_redraw()


func _slab_colour(level: int) -> Color:
	return Color.from_hsv(fposmod(0.55 + level * 0.035, 1.0), 0.5, 0.85)


func _draw_slab(r: Rect2, colour: Color) -> void:
	draw_rect(r, colour)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 5.0)), colour.lightened(0.3))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var ground := size.y * BASE_Y + _view
	for level in _pile.size():
		var y := ground - level * SLAB_H
		if y < size.y:
			_draw_slab(Rect2(_pile[level].x, y, _pile[level].y, SLAB_H), _slab_colour(level))
	draw_rect(Rect2(0, ground + SLAB_H, size.x, size.y), Color("171B2A"))
	for s in _scraps:
		var r: Rect2 = s["rect"]
		var fall: float = 700.0 * s["age"] * s["age"]
		_draw_slab(Rect2(r.position.x, ground - r.position.y * SLAB_H + fall, r.size.x, SLAB_H), _slab_colour(int(r.position.y)))
	var top := ground - (_pile.size() - 1) * SLAB_H
	var middle: float = _pile[-1].x + _pile[-1].y * 0.5
	if _slowpoke != null:
		draw_texture_rect(_slowpoke, Rect2(middle - SPRITE_PX * 0.5, top - SPRITE_PX + 4.0, SPRITE_PX, SPRITE_PX), false)
	if not over:
		_draw_slab(Rect2(_x, top - SPRITE_PX - SLAB_H * 2.0, _pile[-1].y, SLAB_H), _slab_colour(_pile.size()))

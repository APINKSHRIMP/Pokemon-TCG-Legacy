extends Node2D

## A fountain's water, drawn drop by drop in whole pixels: a jet that rises, opens out and
## falls back, with little rings where it lands.
##
## Used via preload (no class_name):
##   WaterJets.add_to(map, Vector2(1600, 1096), 78.0, 26.0)

const GRAVITY := 190.0
const STEP := 1.0 / 24.0
const RING_TIME := 0.45
const COLOURS := [Color("f6fdff"), Color("d3f0fa"), Color("a5dcf0"), Color("f6fdff")]
const CORE_LIGHT := Color("e9f9ff")
const CORE_DARK := Color("b2e2f3")
const RING_COLOUR := Color("dcf3f7")

var height: float = 70.0     ## how far the jet rises, in map pixels
var spread: float = 24.0     ## how far out the drops land
var drops_a_second: float = 110.0
var has_core: bool = true    ## a solid column of water in the middle

var _drops: Array = []       # [position, velocity, colour, lands at y]
var _rings: Array = []       # [position, age]
var _owed: float = 0.0
var _clock: float = 0.0
var _beat: int = 0


static func add_to(map: Node, at: Vector2, rise: float, wide: float, rate: float = 110.0, core: bool = true) -> Node2D:
	var jets: Node2D = load("res://Scripts/Objects_And_Classes/Water_Jets.gd").new()
	jets.position = at
	jets.height = rise
	jets.spread = wide
	jets.drops_a_second = rate
	jets.has_core = core
	jets.z_index = 5
	map.add_child(jets)
	return jets


func _ready() -> void:
	# Already running when the map opens.
	for i in 40:
		_advance()


func _process(delta: float) -> void:
	_clock += minf(delta, 0.2)
	if _clock < STEP:
		return
	while _clock >= STEP:
		_clock -= STEP
		_advance()
	queue_redraw()


func _advance() -> void:
	_beat += 1
	_owed += drops_a_second * STEP
	while _owed >= 1.0:
		_owed -= 1.0
		var up := sqrt(2.0 * GRAVITY * height) * randf_range(0.82, 1.0)
		var out := randf_range(-1.0, 1.0)
		var sideways := out * spread / (2.0 * up / GRAVITY)
		_drops.append([Vector2(randf_range(-1.5, 1.5), 0.0), Vector2(sideways, -up), COLOURS[randi() % COLOURS.size()],
				randf_range(-0.3, 0.5) * spread * sqrt(1.0 - out * out)])
	for drop in _drops:
		drop[1].y += GRAVITY * STEP
		drop[0] += drop[1] * STEP
	for ring in _rings:
		ring[1] += STEP
	_rings = _rings.filter(func(ring: Array) -> bool: return ring[1] < RING_TIME)
	var flying: Array = []
	for drop in _drops:
		if drop[1].y > 0.0 and drop[0].y >= drop[3]:
			if randf() < 0.3:
				_rings.append([Vector2(drop[0].x, drop[3]), 0.0])
		else:
			flying.append(drop)
	_drops = flying


func _draw() -> void:
	for ring in _rings:
		var r := roundf(2.0 + 5.0 * ring[1] / RING_TIME)
		var at: Vector2 = ring[0].round()
		draw_rect(Rect2(at.x - r - 1.0, at.y, 2.0, 1.0), RING_COLOUR)
		draw_rect(Rect2(at.x + r, at.y, 2.0, 1.0), RING_COLOUR)
		draw_rect(Rect2(at.x - 1.0, at.y + roundf(r * 0.5), 3.0, 1.0), RING_COLOUR)
	if has_core:
		var tall := int(height * 0.8)
		for y in range(0, tall, 2):
			var half := 1.0 if y > tall * 0.55 else 2.0
			var lit := (y / 2 + _beat) % 5 < 3
			draw_rect(Rect2(-half, -y - 2.0, half * 2.0, 2.0), CORE_LIGHT if lit else CORE_DARK)
	for drop in _drops:
		var at: Vector2 = drop[0].round()
		draw_rect(Rect2(at, Vector2(1.0, 3.0) if absf(drop[1].y) > 70.0 else Vector2(2.0, 2.0)), drop[2])

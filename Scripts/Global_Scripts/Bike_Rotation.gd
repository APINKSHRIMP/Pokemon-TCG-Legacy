extends TileMapLayer
## BIKE ROTATION -- bikes in the racks, picked from the date and time slot.
##
## Goes on a tile layer holding bike stands with some bikes drawn beside them. Every stand is a
## bay; the side the bikes go on is read from the bikes drawn in that column. Like the parked
## cars, each slot is the previous one with a few bikes swapped, and a slot always looks the
## same when you come back to it. Collision for stands and bikes is made here.

## The stand's tile, and the front half of the bikes drawn in the scene (they only show which
## side is used: the game puts bikes of every colour from BIKES in their place).
@export var stand := Vector2i(51, 28)
@export var bikes: Array[Vector2i] = [Vector2i(54, 24), Vector2i(54, 25)]

const BIKES := preload("res://Image_Assets/Map_Objects/Bikes/Bikes.png")
const BIKE_COUNT := 12
const TIMES := ["Morning", "Afternoon", "Evening", "Night", "Bedtime"]
const SHARE := {"Morning": 0.5, "Afternoon": 0.75, "Evening": 0.5, "Night": 0.2, "Bedtime": 0.12}
const SWAPS := Vector2i(1, 3)
const STAND_BOX := Rect2(1, 5, 14, 10)
## Measured from the bike's own first tile, on the side next to the stand.
const BIKE_BOX := Rect2(0, 5, 21, 10)
const PLAYER_ROOM := 10.0


func _ready() -> void:
	var bays: Array[Vector2i] = []
	var side := {}   # stand column -> 1 (bikes to its right) or -1
	for cell in get_used_cells():
		if get_cell_atlas_coords(cell) == stand:
			bays.append(cell)
	for cell in bays:
		for way in [1, -1]:
			if get_cell_atlas_coords(cell + Vector2i(way, 0)) in bikes:
				side[cell.x] = way
	bays = bays.filter(func(c: Vector2i) -> bool: return side.has(c.x))
	bays.sort()
	var body := StaticBody2D.new()
	add_child(body)
	for cell in get_used_cells():
		if get_cell_atlas_coords(cell) == stand:
			_add_box(body, Rect2(_corner(cell) + STAND_BOX.position, STAND_BOX.size))
	for cell in bays:
		_clear_bike(cell, side[cell.x])

	var taken := _pick(bays.size())
	var sprites := {}
	for i: int in taken:
		var way: int = side[bays[i].x]
		var bike := Sprite2D.new()
		bike.texture = BIKES
		bike.hframes = BIKE_COUNT
		bike.frame = taken[i]
		bike.flip_h = way < 0
		bike.position = _corner(bays[i] + Vector2i(way, 0)) + Vector2(BIKES.get_width() / float(BIKE_COUNT), BIKES.get_height()) / 2.0
		if way < 0:
			bike.position.x += tile_set.tile_size.x - BIKES.get_width() / float(BIKE_COUNT)
		add_child(bike)
		sprites[i] = bike
	# The player is put in place after this node is ready: never park a bike on top of them.
	await get_tree().process_frame
	var player := _player()
	for i: int in taken:
		var way: int = side[bays[i].x]
		var box := BIKE_BOX
		box.position += _corner(bays[i] + Vector2i(way, 0))
		if way < 0:
			box.position.x += tile_set.tile_size.x - box.size.x
		if player != null and box.grow(PLAYER_ROOM).has_point(to_local(player.global_position)):
			sprites[i].queue_free()
		else:
			_add_box(body, box)


## Bay index -> which bike is in it.
func _pick(count: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d" % [owner.name if owner != null else name, get_path(), GameState.get_date()])
	var taken := {}
	for slot in maxi(TIMES.find(GameState.get_time()), 0) + 1:
		var target := roundi(count * float(SHARE[TIMES[slot]]))
		if slot > 0:
			for n in mini(rng.randi_range(SWAPS.x, SWAPS.y), taken.size()):
				taken.erase(taken.keys()[rng.randi() % taken.size()])
		while taken.size() > target:
			taken.erase(taken.keys()[rng.randi() % taken.size()])
		while taken.size() < target:
			var bay := rng.randi() % count
			if not taken.has(bay):
				taken[bay] = rng.randi() % BIKE_COUNT
	return taken


func _player() -> Node2D:
	return owner.get_node_or_null("Player") as Node2D if owner != null else null


func _clear_bike(cell: Vector2i, way: int) -> void:
	erase_cell(cell + Vector2i(way, 0))
	erase_cell(cell + Vector2i(way * 2, 0))


func _corner(cell: Vector2i) -> Vector2:
	return map_to_local(cell) - Vector2(tile_set.tile_size) / 2.0


func _add_box(body: StaticBody2D, box: Rect2) -> void:
	var shape := RectangleShape2D.new()
	shape.size = box.size
	var node := CollisionShape2D.new()
	node.shape = shape
	node.position = box.get_center()
	body.add_child(node)

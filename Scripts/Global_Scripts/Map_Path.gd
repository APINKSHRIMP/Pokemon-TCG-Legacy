class_name MapPath
extends RefCounted
## A walkable line between two GLOBAL points on the current map, round its walls and the people standing
## about: for scripted walks that shouldn't care how the map is laid out. It turns as seldom as it can: one line
## across and one up or down if they are free, one turn more if not, and only then a real search. Straight there
## when nothing better is found.

const CELL := 16.0
const MARGIN := 480.0
const WALLS := 1
const BODY := Vector2(15.0, 10.0)
const FEET := Vector2(0.0, 8.0)
const PERSON := Vector2(20.0, 18.0)
## Walking through somebody counts as this many steps: only when there is no way round.
const THROUGH_A_PERSON := 12.0
## How often a straight line is tried for walls, and how far apart the lines with two turns are.
const LOOK_EVERY := 8.0
const LANE := 16.0
## Nearer than this to a straight line counts as straight.
const STRAIGHT := 6.0


static func find(map: Node2D, from: Vector2, to: Vector2) -> Array:
	var people := _people(map, from, to)
	var walls := _wall_query()
	var easy := _few_turns(map, walls, people, from, to)
	if not easy.is_empty():
		return easy
	var area := Rect2(from, Vector2.ZERO).expand(to).grow(MARGIN)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i((area.size / CELL).ceil()))
	grid.cell_size = Vector2(CELL, CELL)
	# Every cell sits on the player's own lines, so the walk starts straight.
	var origin := from - (((from - area.position) / CELL).round() * CELL)
	grid.offset = origin
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.jumping_enabled = false
	grid.update()
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			if not _is_free(map, walls, origin + Vector2(x, y) * CELL):
				grid.set_point_solid(Vector2i(x, y))
	for at: Vector2 in people:
		var near := Vector2i(((at - origin) / CELL).round())
		for x in range(near.x - 2, near.x + 3):
			for y in range(near.y - 2, near.y + 3):
				var off := (origin + Vector2(x, y) * CELL - at).abs()
				if grid.is_in_bounds(x, y) and off.x < PERSON.x and off.y < PERSON.y:
					grid.set_point_weight_scale(Vector2i(x, y), THROUGH_A_PERSON)
	var start := Vector2i(((from - origin) / CELL).round())
	var goal := Vector2i(((to - origin) / CELL).round())
	grid.set_point_solid(start, false)
	grid.set_point_solid(goal, false)
	var cells := grid.get_id_path(start, goal)
	if cells.is_empty():
		return [to]
	var points: Array = []
	for i in range(1, cells.size() - 1):
		if cells[i] - cells[i - 1] != cells[i + 1] - cells[i]:
			points.append(origin + Vector2(cells[i]) * CELL)
	points.append(to)
	return _straighten(map, walls, people, from, points)


## Where everybody stands who might be in the way.
static func _people(map: Node2D, from: Vector2, to: Vector2) -> Array:
	var people := map.find_children("*", "WorldObjectBase", true, false)
	if map.has_node("Player"):
		people.append(map.get_node("Player"))
	return people.filter(func(who: Node2D) -> bool: return who.is_visible_in_tree()) \
			.map(func(who: Node2D) -> Vector2: return who.global_position) \
			.filter(func(at: Vector2) -> bool: return at.distance_to(from) >= CELL and at.distance_to(to) >= CELL)


## One turn if that works, two if it doesn't, [] if neither does.
static func _few_turns(map: Node2D, walls: PhysicsShapeQueryParameters2D, people: Array, from: Vector2, to: Vector2) -> Array:
	var off := (to - from).abs()
	if off.x < STRAIGHT or off.y < STRAIGHT:
		if _is_clear(map, walls, people, from, to, true):
			return [to]
	else:
		var corners := [Vector2(to.x, from.y), Vector2(from.x, to.y)]
		if off.y > off.x:
			corners.reverse()
		for corner: Vector2 in corners:
			if _is_clear(map, walls, people, from, corner) and _is_clear(map, walls, people, corner, to, true):
				return [corner, to]
	var ways: Array = []
	var area := Rect2(from, Vector2.ZERO).expand(to).grow(MARGIN * 0.5)
	for i in range(1, int(area.size.x / LANE)):
		var x := area.position.x + i * LANE
		ways.append([Vector2(x, from.y), Vector2(x, to.y), to])
	for i in range(1, int(area.size.y / LANE)):
		var y := area.position.y + i * LANE
		ways.append([Vector2(from.x, y), Vector2(to.x, y), to])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return length(from, a) < length(from, b))
	for way: Array in ways:
		if _is_clear(map, walls, people, from, way[0]) and _is_clear(map, walls, people, way[0], way[1]) \
				and _is_clear(map, walls, people, way[1], to, true):
			return way
	return []


static func _is_clear(map: Node2D, walls: PhysicsShapeQueryParameters2D, people: Array, from: Vector2, to: Vector2, loose := false) -> bool:
	var steps := maxi(ceili(from.distance_to(to) / LOOK_EVERY), 1)
	for i in range(1, steps + 1):
		var at := from.lerp(to, float(i) / steps)
		for who: Vector2 in people:
			var off := (at - who).abs()
			if off.x < PERSON.x and off.y < PERSON.y:
				return false
		# Where they are going may be against a wall, or on a seat.
		if not (loose and at.distance_to(to) < CELL) and not _is_free(map, walls, at):
			return false
	return true


## The found way with every zigzag taken out that one turn can replace.
static func _straighten(map: Node2D, walls: PhysicsShapeQueryParameters2D, people: Array, from: Vector2, points: Array) -> Array:
	var way: Array = []
	var at := from
	var next := 0
	while next < points.size():
		var best := next
		var legs: Array = [points[next]]
		for far in range(points.size() - 1, next, -1):
			var target: Vector2 = points[far]
			for corner: Vector2 in [Vector2(target.x, at.y), Vector2(at.x, target.y)]:
				if best == next and _is_clear(map, walls, people, at, corner) and _is_clear(map, walls, people, corner, target, true):
					best = far
					legs = [corner, target]
			if best != next:
				break
		way.append_array(legs)
		at = points[best]
		next = best + 1
	return way


## The corner that turns a slanting step into one straight line across and one up or down; `to` itself when it isn't slanting
## or neither corner can be walked round.
static func corner_of(map: Node2D, from: Vector2, to: Vector2) -> Vector2:
	var off := (to - from).abs()
	if off.x < STRAIGHT or off.y < STRAIGHT:
		return to
	var walls := _wall_query()
	var corners := [Vector2(to.x, from.y), Vector2(from.x, to.y)]
	if off.y > off.x:
		corners.reverse()
	for corner: Vector2 in corners:
		if _is_clear(map, walls, [], from, corner) and _is_clear(map, walls, [], corner, to, true):
			return corner
	return to


## Somebody could stand at this GLOBAL point without being in a wall.
static func is_free(map: Node2D, point: Vector2) -> bool:
	return _is_free(map, _wall_query(), point)


static func _wall_query() -> PhysicsShapeQueryParameters2D:
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = BODY
	query.shape = shape
	query.collision_mask = WALLS
	return query


static func _is_free(map: Node2D, query: PhysicsShapeQueryParameters2D, point: Vector2) -> bool:
	query.transform = Transform2D(0.0, point + FEET)
	return map.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


static func length(from: Vector2, path: Array) -> float:
	var total := 0.0
	for point: Vector2 in path:
		total += from.distance_to(point)
		from = point
	return total


## `path` walked from `from`, stopping `short` px before its end.
static func trimmed(from: Vector2, path: Array, short: float) -> Array:
	var points: Array = [from] + path
	var left := short
	while points.size() > 1:
		var last: Vector2 = points[-1]
		var before: Vector2 = points[-2]
		var leg := last.distance_to(before)
		if leg > left:
			points[-1] = last.move_toward(before, left)
			break
		left -= leg
		points.pop_back()
	return points.slice(1) if points.size() > 1 else points


## `far` px along a line of points: [the point there, the way the line runs].
static func along(line: Array, far: float) -> Array:
	for i in range(1, line.size()):
		var leg: float = line[i - 1].distance_to(line[i])
		if far <= leg or i == line.size() - 1:
			return [line[i - 1].move_toward(line[i], far), line[i - 1].direction_to(line[i])]
		far -= leg
	return [line[0], Vector2.ZERO]


## Where `point` meets the first `within` px of a line of points: [px along it, px away from it, the number of the next corner].
static func nearest(line: Array, point: Vector2, within: float) -> Array:
	var best := [0.0, point.distance_to(line[0]), 1]
	var far := 0.0
	for i in range(1, line.size()):
		if far > within:
			break
		var at := Geometry2D.get_closest_point_to_segment(point, line[i - 1], line[i])
		if at.distance_to(point) < best[1] - 0.01:
			best = [far + line[i - 1].distance_to(at), at.distance_to(point), i]
		far += line[i - 1].distance_to(line[i])
	return best

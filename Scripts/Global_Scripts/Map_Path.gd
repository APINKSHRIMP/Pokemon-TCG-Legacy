class_name MapPath
extends RefCounted
## A walkable line between two GLOBAL points on the current map, round its walls and the people standing
## about: for scripted walks that shouldn't care how the map is laid out. Straight there when nothing
## better is found.

const CELL := 16.0
const MARGIN := 480.0
const WALLS := 1
const BODY := Vector2(15.0, 10.0)
const FEET := Vector2(0.0, 8.0)
const PERSON := Vector2(20.0, 18.0)
## Walking through somebody counts as this many steps: only when there is no way round.
const THROUGH_A_PERSON := 12.0


static func find(map: Node2D, from: Vector2, to: Vector2) -> Array:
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
	var space := map.get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := RectangleShape2D.new()
	shape.size = BODY
	query.shape = shape
	query.collision_mask = WALLS
	for x in grid.region.size.x:
		for y in grid.region.size.y:
			query.transform = Transform2D(0.0, origin + Vector2(x, y) * CELL + FEET)
			if not space.intersect_shape(query, 1).is_empty():
				grid.set_point_solid(Vector2i(x, y))
	var people := map.find_children("*", "WorldObjectBase", true, false)
	if map.has_node("Player"):
		people.append(map.get_node("Player"))
	for who: Node2D in people:
		var at := who.global_position
		if not who.is_visible_in_tree() or at.distance_to(from) < CELL or at.distance_to(to) < CELL:
			continue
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
	return points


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
	return points.slice(1)

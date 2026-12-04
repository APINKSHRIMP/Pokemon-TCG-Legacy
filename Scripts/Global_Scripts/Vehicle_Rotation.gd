extends Node2D
## VEHICLE ROTATION -- parked cars and moored boats, picked in code from the date and time slot.
##
## Children of this node are SPOTS (one parking bay / one mooring each). A spot's children are
## the VEHICLES that can stand there; they overlap, so at most one is kept. Every map load works
## out, per spot, which vehicle (or none) is there and FREES the rest before the map's own
## _ready runs, so the boat bob / time-of-day grade only ever see what is on show.
##
## The picks are seeded by map + this node + day (counted from the day the map opens) and
## replayed slot by slot from Morning, so a slot always looks the same when you come back to
## it, and each slot is the previous one with a few changes -- not a fresh shuffle.
##
##   kind "boats": a day's moorings are filled at random; each later slot one or two boats come
##                 or go (BOAT_CHANGES).
##   kind "cars":  CAR_SHARE of the day's peak per slot -- Morning a little quieter, Afternoon
##                 the peak, Evening quieter, Night a few -- plus a car or two swapping out each
##                 slot. Bedtime keeps one or two, vans first.
##
## Editing in Godot:
##   - more choice in a bay: duplicate any vehicle into that spot and move it over the others.
##   - a new spot: add a Node2D child here and put vehicles under it.
##   - a vehicle whose name starts with "Van" counts as a van (late-night preference).
##   - cars (single-layer vehicles) are also repainted at random with any other car of the
##     exact same tile shape on this map, so one bay can host every colour.
## Boat vehicles must keep "Boats" in their name: World_Boat_Bob finds boat tiles by the name of
## the layer's parent.

@export_enum("boats", "cars") var kind := "cars"
## Days on which every spot stays empty (Celeste's car park on the intro day).
@export var empty_on_days: PackedInt32Array = PackedInt32Array()

const TIMES := ["Morning", "Afternoon", "Evening", "Night", "Bedtime"]

## TWEAKABLE -- share of moorings with a boat in them, rolled per day (min, max).
const BOAT_FILL := Vector2(0.55, 0.8)
## TWEAKABLE -- how many moorings change (a boat leaves / arrives) at each new slot (min, max).
const BOAT_CHANGES := Vector2i(1, 2)
## TWEAKABLE -- share of bays taken at the Afternoon peak, rolled per day (min, max).
const CAR_PEAK := Vector2(0.82, 0.95)
## TWEAKABLE -- each slot's car count as a share of that day's peak.
const CAR_SHARE := {"Morning": 0.85, "Afternoon": 1.0, "Evening": 0.55, "Night": 0.07}
## TWEAKABLE -- fewest cars left out at Night (a big car park never empties to nothing).
const CAR_NIGHT_MIN := 2
## TWEAKABLE -- vehicles left at Bedtime (min, max); vans are kept first.
const CAR_BEDTIME := Vector2i(1, 2)
## TWEAKABLE -- cars that leave while different ones arrive at each new slot (min, max).
const CAR_SWAPS := Vector2i(1, 2)
## TWEAKABLE -- chance a placed car is repainted as another car of the same shape.
const REPAINT_CHANCE := 0.6

var _rng := RandomNumberGenerator.new()
var _spots: Array = []      # each: Array of vehicle nodes
## Spot index -> chosen vehicle index (spots missing from it are empty).
var _occ := {}


func _ready() -> void:
	for spot in get_children():
		if spot.get_child_count() > 0:
			_spots.append(spot.get_children())
	if _spots.is_empty():
		return
	var date := GameState.get_date()
	if date in empty_on_days:
		_apply()
		return
	var map_name := _map_name()
	var opens := int(CharacterSchedule.load_map(map_name).get("calendar", {}).get("opens", 1)) \
			if map_name != "" else 1
	var day := maxi(date - opens, 0) + 1
	_rng.seed = hash("%s|%s|%d" % [map_name, String(name), day])
	var slot := maxi(TIMES.find(GameState.get_time()), 0)
	if kind == "boats":
		_run_boats(slot)
	else:
		_run_cars(slot)
	_apply()


func _map_name() -> String:
	var root := owner if owner != null else get_tree().current_scene
	if root != null and root.has_method("get_map_data_name"):
		return root.get_map_data_name()
	return ""


# ---------------------------------------------------------------- boats

func _run_boats(slot: int) -> void:
	var n := _spots.size()
	var lo := maxi(1, floori(n * BOAT_FILL.x) - 1)
	var hi := mini(n, ceili(n * BOAT_FILL.y) + 1)
	_fill_to(roundi(n * _rng.randf_range(BOAT_FILL.x, BOAT_FILL.y)), false)
	for i in range(1, slot + 1):
		# A mooring that changed this slot is left alone, so a boat never leaves and comes
		# straight back (which would look like nothing happened).
		var touched := {}
		for c in _rng.randi_range(BOAT_CHANGES.x, BOAT_CHANGES.y):
			var leave := _rng.randf() < 0.5
			if _occ.size() >= hi:
				leave = true
			elif _occ.size() <= lo:
				leave = false
			var before := _occ.duplicate()
			if leave:
				var gone := _pick_occupied(false, touched)
				if gone >= 0:
					_occ.erase(gone)
			else:
				_add_one(false, touched)
			for s in _spots.size():
				if before.has(s) != _occ.has(s):
					touched[s] = true


# ---------------------------------------------------------------- cars

func _run_cars(slot: int) -> void:
	var peak := float(_spots.size()) * _rng.randf_range(CAR_PEAK.x, CAR_PEAK.y)
	for i in range(0, slot + 1):
		var t: String = TIMES[i]
		var late := t == "Night" or t == "Bedtime"
		var target: int
		if t == "Bedtime":
			target = _rng.randi_range(CAR_BEDTIME.x, CAR_BEDTIME.y)
		else:
			target = roundi(peak * float(CAR_SHARE[t]))
			if t == "Night":
				target = maxi(target, CAR_NIGHT_MIN)
		target = mini(target, _spots.size())
		if i == 0:
			_fill_to(target, false)
			continue
		# A few cars leave and others arrive, on top of the count changing.
		if t != "Bedtime":
			for c in _rng.randi_range(CAR_SWAPS.x, CAR_SWAPS.y):
				if _occ.is_empty() or _occ.size() >= _spots.size():
					break
				var gone: int = _pick_occupied(false)
				_add_one(late)
				_occ.erase(gone)
		while _occ.size() > target:
			_occ.erase(_pick_occupied(t == "Bedtime"))
		_fill_to(target, late)
		if t == "Bedtime":
			_make_one_a_van()


## At Bedtime a van, not a car, is what is left if the map has one anywhere.
func _make_one_a_van() -> void:
	for s in _occ:
		if _is_van(_spots[s][_occ[s]]):
			return
	var van_spots: Array = []
	for s in _spots.size():
		if _van_indices(s).size() > 0:
			van_spots.append(s)
	if van_spots.is_empty():
		return
	if not _occ.is_empty():
		_occ.erase(_occ.keys()[_rng.randi() % _occ.size()])
	var s: int = van_spots[_rng.randi() % van_spots.size()]
	var vans := _van_indices(s)
	_occ[s] = vans[_rng.randi() % vans.size()]


# ---------------------------------------------------------------- shared

func _fill_to(target: int, prefer_vans: bool) -> void:
	while _occ.size() < target and _occ.size() < _spots.size():
		_add_one(prefer_vans)


## Puts a vehicle in a random empty spot (a van where one fits, if asked).
func _add_one(prefer_vans: bool, skip: Dictionary = {}) -> void:
	var empty: Array = []
	for s in _spots.size():
		if not _occ.has(s) and not skip.has(s):
			empty.append(s)
	if empty.is_empty():
		return
	if prefer_vans:
		var with_vans := empty.filter(func(s: int) -> bool: return _van_indices(s).size() > 0)
		if not with_vans.is_empty() and _rng.randf() < 0.75:
			var s: int = with_vans[_rng.randi() % with_vans.size()]
			var vans := _van_indices(s)
			_occ[s] = vans[_rng.randi() % vans.size()]
			return
	var spot: int = empty[_rng.randi() % empty.size()]
	_occ[spot] = _rng.randi() % (_spots[spot] as Array).size()


## A random occupied spot (not one in `skip`; -1 if none); with `cars_first`, a car before
## any van.
func _pick_occupied(cars_first: bool, skip: Dictionary = {}) -> int:
	var keys := _occ.keys().filter(func(s: int) -> bool: return not skip.has(s))
	if keys.is_empty():
		return -1
	if cars_first:
		var cars := keys.filter(func(s: int) -> bool: return not _is_van(_spots[s][_occ[s]]))
		if not cars.is_empty():
			keys = cars
	return keys[_rng.randi() % keys.size()]


func _van_indices(s: int) -> Array:
	var out: Array = []
	var vehicles: Array = _spots[s]
	for i in vehicles.size():
		if _is_van(vehicles[i]):
			out.append(i)
	return out


static func _is_van(vehicle: Node) -> bool:
	return String(vehicle.name).to_lower().begins_with("van")


## Keeps the chosen vehicles, frees every other one (out of the tree at once, so the boat bob
## and the grade never see them), then repaints some of the cars.
func _apply() -> void:
	var kept: Array = []
	for s in _spots.size():
		var vehicles: Array = _spots[s]
		for i in vehicles.size():
			var v: Node = vehicles[i]
			if _occ.get(s, -1) == i:
				if v is CanvasItem:
					(v as CanvasItem).visible = true
				kept.append(v)
			else:
				v.get_parent().remove_child(v)
				v.queue_free()
	if kind == "cars":
		_repaint(kept)


# ---------------------------------------------------------------- repainting

## Single-layer vehicles of exactly the same tile shape can wear each other's tiles.
func _repaint(kept: Array) -> void:
	# Every vehicle's tiles, the freed ones included (queue_free: still readable this frame).
	var designs := {}   # shape key -> Array of designs ([rel cell, source, atlas, alt] lists)
	for vehicles in _spots:
		for v in vehicles:
			var layer := _only_layer(v)
			if layer != null:
				var key := _shape_key(layer)
				if not designs.has(key):
					designs[key] = []
				designs[key].append(_design(layer))
	for v in kept:
		var layer := _only_layer(v)
		if layer == null or _rng.randf() >= REPAINT_CHANCE:
			continue
		var pool: Array = designs.get(_shape_key(layer), [])
		if pool.size() < 2:
			continue
		var origin := layer.get_used_rect().position
		for c in pool[_rng.randi() % pool.size()]:
			layer.set_cell(origin + c[0], c[1], c[2], c[3])


static func _only_layer(vehicle: Node) -> TileMapLayer:
	if vehicle.get_child_count() != 1 or not vehicle.get_child(0) is TileMapLayer:
		return null
	return vehicle.get_child(0) as TileMapLayer


static func _shape_key(layer: TileMapLayer) -> String:
	var origin := layer.get_used_rect().position
	var rel: Array = []
	for c in layer.get_used_cells():
		rel.append(c - origin)
	rel.sort()
	return str(rel)


static func _design(layer: TileMapLayer) -> Array:
	var origin := layer.get_used_rect().position
	var out: Array = []
	for c in layer.get_used_cells():
		out.append([c - origin, layer.get_cell_source_id(c), layer.get_cell_atlas_coords(c),
			layer.get_cell_alternative_tile(c)])
	return out

extends Node
## WORLD BOAT BOB -- moored boats rock gently on the sea, and anything standing on a deck rocks
## with it. Each boat moves as ONE rigid piece: a slow up/down bob, a little drift, a small
## random side tilt and (big image ships only) a small size pulse. Every boat has its own timing.
##
## The motion itself is drawn by World_Time_Grade.gdshader (`boat` uniforms), which keeps it
## fractional and smooth even though the project snaps 2D to whole pixels. This script finds the
## boats at map load, gives each its own material copy, runs the boats' clock (global
## `boat_time`) and handles RIDERS.
##
## Riders: every node in RIDER_GROUPS (player, Pokemon incl. followers, NPCs, opponents, and
## "boat_riders" -- the fishing rod / bobber / fish) is checked every frame. If the boat art
## under the node's position is opaque, the node (and its graded child sprites) wear a copy of
## that boat's material, easing in over RIDE_EASE seconds, so they move exactly with the deck.
## Step off (onto land, a pier, into the water) and they ease back out. Works on any map.
## Only sprites wearing the plain time-of-day material can ride (a Pokemon in the middle of a
## special shader -- shiny flash, evolution, water -- rides again once it ends).
## Code that draws something between a rider and a non-rider (the fishing line) moves its end
## with `WorldBoatBob.offset_at(node, point)`.
##
## Tile boats: TileMapLayers picked by their PARENT node's name (see _layer_style). A boat's tiles
## are spread over several layers ("Boats", "Boats Top", "Boats Under") with different
## positions/scales, so touching tiles (same parent) are grouped into one boat, lifted into child
## layers that share that boat's material, and all bob around the same world point.
## Image boats (TextureRect / Sprite2D) are matched by texture file name (BOAT_IMAGES).
##
## Used via preload (no class_name):
##   const WorldBoatBob = preload("res://Scripts/Global_Scripts/World_Boat_Bob.gd")
##   WorldBoatBob.setup(map_root)   # before TimeOfDayGrade.grade_tree

const TimeOfDayGrade = preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")

## Tile boats, by the name of the node their layers sit under (any case). (Matching by atlas
## tile would also catch the windmill / leaf tunnel that reuse those tiles in Verdant Forest.)
##   contains "boats" -> "boat"    (the "Boats A" vehicles under Celeste's ROTATING BOATS moorings)
##   exactly  "boat"  -> "fishing" (the fishing boat: Celeste jetty, Deep Ocean, future maps)
const BOAT_LAYER_PARENT_WORD := "boats"
const FISHING_BOAT_PARENT := "boat"

## Image boats by texture file name -> motion style.
const BOAT_IMAGES := {
	"ssanne.png": "liner",
	"SeaGallopSmallRight.png": "ship",   # the Bakushin ship
}

## TWEAKABLE -- how each style moves. heave = up/down, drift = left/right (WORLD pixels; one
## sprite pixel of a 1.5x boat is 1.5), tilt in degrees, grow = size pulse (0.004 = 0.4%).
## Periods are seconds per bob; each boat picks its own inside the range.
## Tilt on the TILE boats is kept small and the size pulse off: they are drawn at 1.5x with lots
## of 1-pixel details, and any tilt / resize shifts each part by a slightly different sub-pixel
## amount, so too much of it ripples through the boat in patches. The big image ships (3.1x, art
## pixels twice the size on screen) hide it, so they can tilt further.
const STYLES := {
	"boat": {     # the small jetty boats
		"heave_px": 0.6875, "drift_px": 0.375, "tilt_deg": 0.4375, "grow": 0.0,   # +25% 2026-12-03
		"period": Vector2(4.5, 6.5),
	},
	"fishing": {  # the fishing boat (x4 2026-12-02)
		"heave_px": 2.8, "drift_px": 1.4, "tilt_deg": 0.35, "grow": 0.0,
		"period": Vector2(5.5, 7.0),
	},
	"ship": {     # Bakushin ship (x2 then x3 2026-12-02; size pulse left as it was)
		"heave_px": 2.31, "drift_px": 1.26, "tilt_deg": 1.26, "grow": 0.0028,   # -30% 2026-12-02
		"period": Vector2(6.43, 9.29),   # 30% slower
	},
	"liner": {    # SS Anne (x2 then x2 again 2026-12-02): slow, mostly up and down
		"heave_px": 1.68, "drift_px": 0.224, "tilt_deg": 0.0, "grow": 0.0,   # -30% 2026-12-02
		"period": Vector2(12.86, 15.71),   # 30% slower
	},
}

## Groups whose members ride a deck they stand on. Add a node to "boat_riders" to make anything
## else ride (Fishing_Minigame does for its rod, bobber and fish).
const RIDER_GROUP := "boat_riders"
const RIDER_GROUPS := ["player", "pokemon", "npcs", "opponents", RIDER_GROUP]
## TWEAKABLE -- seconds to ease onto / off a moving deck (no jump when stepping aboard).
const RIDE_EASE := 0.4
## Must match World_Time_Grade.gdshader's boat_wave_share default.
const WAVE_SHARE := 0.5
## ISSUE #566: must match World_Time_Grade.gdshader's boat_gain default (+10% rock, all day; rises with the waves).
const BOAT_GAIN := 1.1

const TILE := 16
const JOIN_GAP := 2.0   # world px: tiles closer than this belong to the same boat
const GRID := 48.0      # world px: neighbour-search bucket size

static var _active: Node = null      # the bobber of the map on screen (for offset_at)
static var _images := {}             # Texture2D -> Image (deck pixel tests)

var _map: Node = null
var _t := 0.0
## Each boat: {params: {pivot, amp, beat, tilt}, decks: [TileMapLayer / CanvasItem image]}
var _boats: Array = []
## instance id -> {node, boat (index or -1), mix, mat, swapped: {CanvasItem: Material}}
var _riders := {}
## ISSUE #568: PointLight2Ds sitting on a boat ride it: [light, its still global position, boat params].
var _boat_lights: Array = []


## Finds every boat under `map_root`, sets it bobbing and starts watching for riders. Call before
## the time-of-day grade walks the tree (the boats get their materials here, and the grade skips
## nodes that already have one).
static func setup(map_root: Node) -> void:
	var bob := new()
	bob.name = "WorldBoatBob"
	bob._map = map_root
	var layers: Array = []
	var images: Array = []
	_walk(map_root, layers, images)
	for img: CanvasItem in images:
		bob._setup_image_boat(img)
	bob._split_tile_boats(layers)
	if bob._boats.is_empty():
		bob.free()
		return
	bob._attach_lights(map_root)
	bob.process_mode = Node.PROCESS_MODE_ALWAYS
	map_root.add_child.call_deferred(bob)


## How far the boat under `node` is moving `point` (global) right now -- zero unless `node` is
## riding a deck. For drawing things that join a rider to a non-rider (the fishing line).
static func offset_at(node: Node, point: Vector2) -> Vector2:
	if _active == null or not is_instance_valid(_active) or node == null:
		return Vector2.ZERO
	var r: Dictionary = _active._riders.get(node.get_instance_id(), {})
	if r.is_empty() or int(r["boat"]) < 0 or float(r["mix"]) <= 0.0:
		return Vector2.ZERO
	return _active._displacement(_active._boats[r["boat"]]["params"], point) * float(r["mix"])


func _enter_tree() -> void:
	_active = self


func _exit_tree() -> void:
	if _active == self:
		_active = null
		# The decoded sheets (the whole map tile sheet among them) were only for this map's
		# deck tests; holding them (and their textures) across maps just kept the memory.
		# Refilled lazily by _image_of if another map needs them.
		_images.clear()
	for id in _riders.keys():
		_restore(_riders[id])
	_riders.clear()


func _process(delta: float) -> void:
	_t += delta
	RenderingServer.global_shader_parameter_set("boat_time", _t)
	# ISSUE #568: lamps on a boat bob with it.
	# ISSUE #598: a freed lamp (rotating boats are swapped on load) must be tested BEFORE it goes into
	# a typed variable -- assigning a freed instance to `var light: PointLight2D` is itself the
	# "previously freed instance" error. Dead entries are dropped.
	var i := _boat_lights.size() - 1
	while i >= 0:
		var bl: Array = _boat_lights[i]
		if not is_instance_valid(bl[0]):
			_boat_lights.remove_at(i)
		else:
			(bl[0] as PointLight2D).global_position = bl[1] + _displacement(bl[2], bl[1])
		i -= 1
	_update_riders(delta)


# ---------------------------------------------------------------- finding boats

static func _walk(node: Node, layers: Array, images: Array) -> void:
	if node is TileMapLayer and _layer_style(node as TileMapLayer) != "":
		layers.append(node)
	elif node is TextureRect or node is Sprite2D:
		var tex: Texture2D = node.texture
		if tex != null and BOAT_IMAGES.has(tex.resource_path.get_file()):
			images.append(node)
	for child in node.get_children():
		_walk(child, layers, images)


## The motion style of a boat layer, or "" if it is not one.
static func _layer_style(layer: TileMapLayer) -> String:
	var parent := layer.get_parent()
	if layer.tile_set == null or parent == null:
		return ""
	var pname := String(parent.name).to_lower()
	if pname.contains(BOAT_LAYER_PARENT_WORD):
		return "boat"
	if pname == FISHING_BOAT_PARENT:
		return "fishing"
	return ""


func _setup_image_boat(item: CanvasItem) -> void:
	var tex: Texture2D = item.texture
	var style: String = BOAT_IMAGES[tex.resource_path.get_file()]
	var centre: Vector2
	if item is Control:
		var c := item as Control
		centre = c.get_global_transform() * (c.size * 0.5)
	else:
		centre = (item as Node2D).global_position
	var params := _params_for(style, centre)
	item.material = _boat_material(TimeOfDayGrade._shared_world_material(), params)
	var bounds := Rect2(centre, Vector2.ZERO)
	if item is Control:
		bounds = (item as Control).get_global_rect()
	elif item is Sprite2D:
		bounds = (item as Sprite2D).get_global_transform() * (item as Sprite2D).get_rect()
	_boats.append({"params": params, "decks": [item], "bounds": bounds})


func _split_tile_boats(layers: Array) -> void:
	# Every boat cell with its world rect.
	var cells: Array = []   # [layer, coords, Rect2 world]
	for layer: TileMapLayer in layers:
		var xf := layer.get_global_transform()
		for coords in layer.get_used_cells():
			var local := layer.map_to_local(coords)
			var a := xf * (local - Vector2(TILE, TILE) * 0.5)
			var b := xf * (local + Vector2(TILE, TILE) * 0.5)
			cells.append([layer, coords, Rect2(a, b - a).abs().grow(JOIN_GAP)])
	# Union-find on touching rects within the same parent (one "DAY N Boats" set, so boats from
	# different days that overlap on the map are never merged), via a coarse grid.
	var root: Array = range(cells.size())
	var find := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	var grid := {}   # [parent id, grid x, grid y] -> cell indices
	for i in cells.size():
		var r: Rect2 = cells[i][2]
		var pid: int = cells[i][0].get_parent().get_instance_id()
		for gx in range(floori(r.position.x / GRID), floori(r.end.x / GRID) + 1):
			for gy in range(floori(r.position.y / GRID), floori(r.end.y / GRID) + 1):
				var key := [pid, gx, gy]
				if not grid.has(key):
					grid[key] = []
				for j: int in grid[key]:
					if r.intersects(cells[j][2]):
						var ri: int = find.call(i)
						var rj: int = find.call(j)
						if ri != rj:
							root[rj] = ri
				grid[key].append(i)
	var groups := {}
	for i in cells.size():
		var g: int = find.call(i)
		if not groups.has(g):
			groups[g] = []
		groups[g].append(cells[i])
	for g in groups.values():
		_build_tile_boat(g)


func _build_tile_boat(group: Array) -> void:
	var bounds: Rect2 = group[0][2]
	for c in group:
		bounds = bounds.merge(c[2])
	var centre := bounds.get_center()
	var by_layer := {}
	for c in group:
		if not by_layer.has(c[0]):
			by_layer[c[0]] = []
		by_layer[c[0]].append(c[1])
	var params := {}
	var mat: ShaderMaterial = null
	var decks: Array = []
	for layer: TileMapLayer in by_layer:
		if mat == null:
			params = _params_for(_layer_style(layer), centre)
			# The same material the image ships wear (not the tile sheet's own, whose FX
			# lookups read atlas UVs that the baked picture does not have).
			mat = _boat_material(TimeOfDayGrade._shared_world_material(), params)
		# The tiles move into a layer that is never SEEN: it keeps their collision and is the
		# deck for the rider test. What is seen is ONE picture of them (see _bake_tiles), drawn
		# exactly like the SS Anne / Bakushin ship -- a single quad, so the whole boat moves as
		# one piece instead of every tile being moved and smoothed on its own.
		var boat := TileMapLayer.new()
		boat.name = "BoatTiles"
		boat.tile_set = layer.tile_set
		boat.collision_enabled = layer.collision_enabled
		boat.material = CanvasItemMaterial.new()   # (so the time-of-day grade leaves it alone)
		boat.self_modulate = Color(1, 1, 1, 0)
		for coords: Vector2i in by_layer[layer]:
			boat.set_cell(coords, layer.get_cell_source_id(coords),
				layer.get_cell_atlas_coords(coords), layer.get_cell_alternative_tile(coords))
			layer.erase_cell(coords)
		layer.add_child(boat)
		var pic := _bake_tiles(boat)
		if pic != null:
			# ISSUE #569: the sheet's window lights (_Open_Lights / _Closed_Lights) are baked into a matching picture
			# and drawn by this layer's copy of the boat material - over the hull, and bobbing with it. (The bake used
			# the plain world material, so the lights overlay the tile sheet's own material drew was lost.)
			var lit := _bake_tiles(boat, true)
			if lit != null:
				var lmat := mat.duplicate() as ShaderMaterial
				lmat.set_shader_parameter("has_lights", true)
				lmat.set_shader_parameter("lights_texture", lit.texture)
				lmat.set_shader_parameter("atlas_padded", false)
				pic.material = lmat
				lit.free()
			else:
				pic.material = mat
			pic.light_mask = layer.light_mask
			layer.add_child(pic)
		# Only the hull / deck layers count as somewhere to stand -- not the overhanging tops
		# (z 10, drawn over the player), which can reach out over a pier.
		if layer.z_index <= 0:
			decks.append(boat)
	_boats.append({"params": params, "decks": decks, "bounds": bounds})


## One picture of every tile on `layer`, as a Sprite2D to add beside it (same parent layer, so
## it keeps that layer's scale and z). A transparent texel of padding all round lets the
## soft-edged drawing fade the outline, like the image ships' own margins.
## ISSUE #569: `lights` = bake from each sheet's lights sheet instead (same layout); null when no sheet has one.
static func _bake_tiles(layer: TileMapLayer, lights: bool = false) -> Sprite2D:
	var used := layer.get_used_rect()
	if used.size == Vector2i.ZERO:
		return null
	const PAD := 1
	var pic := Image.create(used.size.x * TILE + PAD * 2, used.size.y * TILE + PAD * 2,
		false, Image.FORMAT_RGBA8)
	var sheets := {}   # Texture2D -> RGBA8 Image (null: no lights sheet for it)
	var any := false
	for cell: Vector2i in layer.get_used_cells():
		var src := layer.tile_set.get_source(layer.get_cell_source_id(cell)) as TileSetAtlasSource
		if src == null or src.texture == null or not src.has_tile(layer.get_cell_atlas_coords(cell)):
			continue   # (a cell naming no tile draws nothing in the game either)
		if not sheets.has(src.texture):
			var img := _lights_image_for(src.texture) if lights else _image_of(src.texture)
			if img != null:
				img = img.duplicate()
				img.convert(Image.FORMAT_RGBA8)
			sheets[src.texture] = img
		if sheets[src.texture] == null:
			continue
		any = true
		var sheet: Image = sheets[src.texture]
		var region := src.get_tile_texture_region(layer.get_cell_atlas_coords(cell))
		var alt := layer.get_cell_alternative_tile(cell)
		var at := (cell - used.position) * TILE + Vector2i(PAD, PAD)
		if alt & (TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V
				| TileSetAtlasSource.TRANSFORM_TRANSPOSE) == 0:
			pic.blit_rect(sheet, region, at)
			continue
		for y in region.size.y:
			for x in region.size.x:
				var sx := x
				var sy := y
				if alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
					sx = y
					sy = x
				if alt & TileSetAtlasSource.TRANSFORM_FLIP_H:
					sx = region.size.x - 1 - sx
				if alt & TileSetAtlasSource.TRANSFORM_FLIP_V:
					sy = region.size.y - 1 - sy
				pic.set_pixel(at.x + x, at.y + y,
					sheet.get_pixel(region.position.x + sx, region.position.y + sy))
	if lights and not any:
		return null
	var sprite := Sprite2D.new()
	sprite.name = "BoatPicture"
	sprite.texture = ImageTexture.create_from_image(pic)
	sprite.centered = false
	sprite.position = Vector2(used.position * TILE - Vector2i(PAD, PAD))
	return sprite


# ---------------------------------------------------------------- motion

func _params_for(style: String, world_pos: Vector2) -> Dictionary:
	# Seeded by where the boat sits, so the same mooring keeps its rhythm day to day.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(world_pos.x / 8.0), roundi(world_pos.y / 8.0)))
	var s: Dictionary = STYLES[style]
	var range_s: Vector2 = s["period"]
	var period := rng.randf_range(range_s.x, range_s.y)
	return {
		"pivot": world_pos,
		"amp": Vector4(s["heave_px"], s["drift_px"], deg_to_rad(s["tilt_deg"]), s["grow"]),
		"beat": Vector4(TAU / period, rng.randf() * TAU,
			TAU / (period * rng.randf_range(1.4, 1.8)), rng.randf() * TAU),
		"tilt": Vector2(TAU / (period * rng.randf_range(1.1, 1.5)), rng.randf() * TAU),
	}


static func _boat_material(base: ShaderMaterial, params: Dictionary) -> ShaderMaterial:
	var mat := base.duplicate() as ShaderMaterial
	mat.set_shader_parameter("boat", true)
	mat.set_shader_parameter("boat_pivot", params["pivot"])
	mat.set_shader_parameter("boat_amp", params["amp"])
	mat.set_shader_parameter("boat_beat", params["beat"])
	mat.set_shader_parameter("boat_tilt_beat", params["tilt"])
	return mat


## GDScript twin of the shader's boat motion (World_Time_Grade vertex()): how far `p` (global)
## is moved right now. Keep the two in step.
func _displacement(params: Dictionary, p: Vector2) -> Vector2:
	var amp: Vector4 = params["amp"]
	var beat: Vector4 = params["beat"]
	var tb: Vector2 = params["tilt"]
	var pivot: Vector2 = params["pivot"]
	var k := BOAT_GAIN * (1.0 + WAVE_SHARE * (TimeOfDayGrade.wave_now - 1.0))   # ISSUE #566
	var ph := _t * beat.x + beat.y
	var heave := 0.8 * sin(ph) + 0.2 * sin(ph * 0.47 + beat.w * 2.3)
	var drift := sin(_t * beat.z + beat.w)
	var tilt := 0.7 * sin(_t * tb.x + tb.y) + 0.3 * sin(_t * tb.x * 1.61 + tb.y * 0.5)
	var ang := amp.z * tilt * k
	var grow := amp.w * k
	var sc := Vector2(1.0 + grow * (0.6 * sin(ph + 0.8) + 0.6 * tilt), 1.0 + grow * sin(ph + 0.8))
	var d := ((p - pivot) * sc).rotated(ang)
	var moved := pivot + d + Vector2(drift * amp.y, heave * amp.x) * k
	return moved - p


# ---------------------------------------------------------------- riders

func _update_riders(delta: float) -> void:
	var seen := {}
	for group in RIDER_GROUPS:
		for node in get_tree().get_nodes_in_group(group):
			if not (node is CanvasItem) or seen.has(node.get_instance_id()):
				continue
			if _map == null or not _map.is_ancestor_of(node):
				continue
			seen[node.get_instance_id()] = true
			_update_rider(node as CanvasItem, delta)
	# Riders that left the tree or their groups.
	for id in _riders.keys():
		if not seen.has(id):
			_restore(_riders[id])
			_riders.erase(id)


func _update_rider(node: CanvasItem, delta: float) -> void:
	var id := node.get_instance_id()
	var under := _boat_under(_ride_point(node)) if node.is_visible_in_tree() else -1
	var r: Dictionary = _riders.get(id, {})
	if r.is_empty():
		if under < 0:
			return
		r = {"node": node, "boat": under, "mix": 0.0, "mat": null, "swapped": {}}
		_riders[id] = r
	# Changing boats: ease off the old one first.
	if under != int(r["boat"]) and float(r["mix"]) <= 0.0:
		_restore(r)
		r["boat"] = under
		r["mat"] = null
	var target := 1.0 if under >= 0 and under == int(r["boat"]) else 0.0
	r["mix"] = move_toward(float(r["mix"]), target, delta / RIDE_EASE)
	if float(r["mix"]) > 0.0 and int(r["boat"]) >= 0:
		_wear(r)
		(r["mat"] as ShaderMaterial).set_shader_parameter("boat_mix", r["mix"])
	else:
		_restore(r)
		if under < 0:
			_riders.erase(id)


## Where a rider stands: its feet / origin; a corner-anchored sprite uses its middle.
func _ride_point(node: CanvasItem) -> Vector2:
	if node is Sprite2D and not (node as Sprite2D).centered:
		var s := node as Sprite2D
		return s.to_global(s.get_rect().get_center())
	if node is Node2D:
		return (node as Node2D).global_position
	if node is Control:
		var c := node as Control
		return c.get_global_transform() * (c.size * 0.5)
	return Vector2.INF


## Index of the boat whose opaque deck art is under `p`, or -1.
func _boat_under(p: Vector2) -> int:
	if p == Vector2.INF:
		return -1
	for i in _boats.size():
		for deck in _boats[i]["decks"]:
			if not is_instance_valid(deck) or not (deck as CanvasItem).is_visible_in_tree():
				continue
			if deck is TileMapLayer:
				if _tile_opaque(deck as TileMapLayer, p):
					return i
			elif _image_opaque(deck as CanvasItem, p):
				return i
	return -1


func _tile_opaque(layer: TileMapLayer, p: Vector2) -> bool:
	var local := layer.to_local(p)
	var cell := layer.local_to_map(local)
	var sid := layer.get_cell_source_id(cell)
	if sid < 0:
		return false
	var src := layer.tile_set.get_source(sid) as TileSetAtlasSource
	if src == null or src.texture == null:
		return false
	var region := src.get_tile_texture_region(layer.get_cell_atlas_coords(cell))
	var px := local - layer.map_to_local(cell) + Vector2(region.size) * 0.5
	var x := clampi(int(px.x), 0, region.size.x - 1)
	var y := clampi(int(px.y), 0, region.size.y - 1)
	var alt := layer.get_cell_alternative_tile(cell)
	if alt & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		var tmp := x
		x = y
		y = tmp
	if alt & TileSetAtlasSource.TRANSFORM_FLIP_H:
		x = region.size.x - 1 - x
	if alt & TileSetAtlasSource.TRANSFORM_FLIP_V:
		y = region.size.y - 1 - y
	var img := _image_of(src.texture)
	if img == null:
		return true
	return img.get_pixel(region.position.x + x, region.position.y + y).a > 0.5


func _image_opaque(item: CanvasItem, p: Vector2) -> bool:
	var tex: Texture2D = item.texture
	var uv: Vector2
	if item is Control:
		var c := item as Control
		var local := c.get_global_transform().affine_inverse() * p
		if local.x < 0.0 or local.y < 0.0 or local.x >= c.size.x or local.y >= c.size.y:
			return false
		uv = local / c.size
	else:
		var s := item as Sprite2D
		var rect := s.get_rect()
		var local := s.to_local(p)
		if not rect.has_point(local):
			return false
		uv = (local - rect.position) / rect.size
	var img := _image_of(tex)
	if img == null:
		return true
	var x := clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(x, y).a > 0.5


## ISSUE #569: the lights sheet beside a tile sheet ("X_Open_Lights.png", or "_Closed_Lights.png" at Bedtime), as an Image.
static func _lights_image_for(tex: Texture2D) -> Image:
	var base := tex.resource_path.get_basename()
	var path := base + TimeOfDayGrade._lights_suffix
	if not ResourceLoader.exists(path):
		path = base + TimeOfDayGrade.OPEN_LIGHTS_SUFFIX
	if not ResourceLoader.exists(path):
		return null
	return _image_of(load(path) as Texture2D)


## ISSUE #568: every PointLight2D standing on a boat (inside its area) rides that boat from now on.
func _attach_lights(map_root: Node) -> void:
	for node in map_root.find_children("*", "PointLight2D", true, false):
		var light := node as PointLight2D
		for b in _boats:
			if (b.get("bounds", Rect2()) as Rect2).has_point(light.global_position):
				_boat_lights.append([light, light.global_position, b["params"]])
				break
	if not _boat_lights.is_empty():
		pass


static func _image_of(tex: Texture2D) -> Image:
	if not _images.has(tex):
		var img := tex.get_image()
		if img != null and img.is_compressed():
			img.decompress()
		_images[tex] = img
	return _images[tex]


## Puts the rider (and its time-graded child sprites) into the boat's motion.
func _wear(r: Dictionary) -> void:
	if r["mat"] == null:
		var m := _boat_material(TimeOfDayGrade._shared_world_material(), _boats[r["boat"]]["params"])
		m.set_shader_parameter("boat_soft", false)
		r["mat"] = m
	_wear_on(r["node"], r)


func _wear_on(item: Node, r: Dictionary) -> void:
	if item is CanvasItem:
		var ci := item as CanvasItem
		if ci.material == TimeOfDayGrade._shared_world_material():
			r["swapped"][ci] = ci.material
			ci.material = r["mat"]
	for child in item.get_children():
		_wear_on(child, r)


func _restore(r: Dictionary) -> void:
	for ci in r["swapped"]:
		if is_instance_valid(ci) and (ci as CanvasItem).material == r["mat"]:
			(ci as CanvasItem).material = r["swapped"][ci]
	r["swapped"].clear()

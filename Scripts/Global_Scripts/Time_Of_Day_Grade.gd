extends RefCounted

## TIME-OF-DAY COLOUR GRADE
## Outdoor maps are drawn once, in Afternoon colours. Morning / Evening / Night / Bedtime are a colour
## grade (World_Time_Grade.gdshader) worn by every world CanvasItem, driven by four shader
## globals this script writes. The colour follows the clock's hour, blending gradually between
## each slot's peak (GRADE_PEAK_HOURS). BaseMapScene wires it up: maps that return true from
## uses_time_of_day() get the full grade; interiors (uses_interior_grade()) get the much
## softer INTERIOR_* version; menus and battles are left alone.
##
## Lights: a sheet "X.png" may have "X_Open_Lights.png" beside it -- same
## size and layout, transparent except lit windows / lamps. Every TileMapLayer drawing from
## that sheet shows those pixels ungraded, at lights_strength() strength. At Bedtime the shops
## are shut, so "X_Closed_Lights.png" is drawn instead (same layout, fewer lit pixels:
## street lights on, shop windows off); a sheet without one keeps its open lights.
##
## Opting a node out: add it to the "no_time_grade" group BEFORE it enters the tree (talk
## bubbles and SpeechEmotes do). Nodes that already have a material are skipped too.
##
## Used via preload (no class_name):
##   const TimeOfDayGrade = preload("res://Scripts/Global_Scripts/Time_Of_Day_Grade.gd")

const WORLD_SHADER := preload("res://Scripts/Shaders/World_Time_Grade.gdshader")
const NO_GRADE_GROUP := "no_time_grade"
const WorldTileFX = preload("res://Scripts/Global_Scripts/World_Tile_FX.gd")
## Images whose file name starts with this sway as a painted tree wall (World_Time_Grade image_sway).
const TREE_LINE_PREFIX := "TreeLine"

## TWEAKABLE -- the grade per time of day. Each row is the weights of input (r, g, b) in
## that output channel, then an offset; "curve" is a luma-squared term per output channel
## (bends highlights). Fitted from the hand-made Celeste Harbour sheets (average error
## ~2-3 / 255). Afternoon is the identity.
const GRADES := {
	"Morning": {
		# Cooler: fitted red row x0.96 (was 0.859, 0.001, 0.001, 0.022) and blue row x1.03
		# (was 0.075, 0.165, 0.980, 0.018). The darkening is BRIGHTNESS below.
		# 2026-12-02: a touch bluer -- red row x0.97, blue row x1.04 (darker via BRIGHTNESS).
		"red":   Vector4(0.800, 0.001, 0.001, 0.020),
		"green": Vector4(0.002, 0.931, 0.003, 0.023),
		"blue":  Vector4(0.080, 0.177, 1.049, 0.020),
		"curve": Vector3(0.008, 0.002, -0.185),
	},
	"Noon": {
		# 2026-12-02: midday white-balanced -- the art is drawn a little warm/yellow, so pull
		# red down and blue up a touch.
		"red":   Vector4(0.955, 0.0, 0.0, 0.0),
		"green": Vector4(0.0, 0.985, 0.0, 0.0),
		"blue":  Vector4(0.0, 0.015, 1.04, 0.01),
		"curve": Vector3(0.0, 0.0, 0.0),
	},
	"Afternoon": {
		"red":   Vector4(1.0, 0.0, 0.0, 0.0),
		"green": Vector4(0.0, 1.0, 0.0, 0.0),
		"blue":  Vector4(0.0, 0.0, 1.0, 0.0),
		"curve": Vector3(0.0, 0.0, 0.0),
	},
	"Evening": {
		# ISSUE #299: warmer - fitted red row x1.10 (was x1.05) and blue row x0.95, so the
		# dusk leans red/orange. Brightness is back to 1.0 in BRIGHTNESS below.
		"red":   Vector4(0.844, 0.530, 0.156, 0.026),
		"green": Vector4(0.005, 0.759, 0.000, 0.051),
		"blue":  Vector4(-0.025, -0.007, 0.701, 0.053),
		"curve": Vector3(-0.575, 0.072, 0.122),
	},
	"Night": {
		# ISSUE #300: a deeper, bluer night - fitted red row x0.90 and green row x0.94, blue
		# row untouched, so everything darkens except the blue channel.
		"red":   Vector4(0.636, -0.140, -0.016, -0.086),
		"green": Vector4(-0.128, 0.592, -0.062, -0.082),
		"blue":  Vector4(0.016, 0.290, 0.554, -0.101),
		"curve": Vector3(0.277, 0.342, 0.225),
	},
	"Bedtime": {
		# The late hours after Night: Night's grade with the blue row x1.33 (x1.10 three times);
		# the extra darkness is BRIGHTNESS below.
		"red":   Vector4(0.636, -0.140, -0.016, -0.086),
		"green": Vector4(-0.128, 0.592, -0.062, -0.082),
		"blue":  Vector4(0.022, 0.386, 0.737, -0.101),
		"curve": Vector3(0.277, 0.342, 0.225),
	},
}

## TWEAKABLE -- how far each grade is pushed from Afternoon. 1.0 = as fitted; 1.4 = 40%
## further; 0.5 = halfway back. Morning is 1.6 (was 1.4): peak morning is more tinted now that
## it is only that strong at 8am.
## 2026-12-02 (colour pass): "Golden" (4pm) = Evening at half strength = roughly the old 4pm;
## Evening (6pm) pushed much further (1.0 -> 1.85) for an intense orange-red; "Dusk" (8pm) = the
## Night grade, so 8pm is already dark blue; "Midnight" = Bedtime's grade 20% stronger.
const STRENGTH := {"Morning": 1.6, "Noon": 1.0, "Afternoon": 1.0, "Golden": 0.5, "Evening": 1.85,
		"Dusk": 0.9, "Night": 1.0, "Midnight": 1.2, "Bedtime": 1.2}

## TWEAKABLE -- overall brightness multiplier on top of the grade (0.85 = 15% darker).
## ISSUE #299: Evening back to 1.0 (it had been darkened to 0.85).
## Bedtime is 25% darker than Night (0.85 x 0.75 = 0.64), then another 20% (x 0.8).
## ISSUE #380: Night 10% lighter (0.85 x 1.1 = 0.935), Bedtime 10% darker (0.51 x 0.9 = 0.459).
## 2026-11-01: Morning 5% darker (0.95); Evening 15% darker (0.85); Night down to the old
## Bedtime level (0.459); Bedtime way darker (0.459 -> 0.25, ~45% down).
## 2026-11-09: peak Morning darker (0.95 -> 0.90), peak Bedtime darker (0.25 -> 0.20).
## 2026-12-02: Morning 10% darker (0.90 -> 0.81); Golden 0.925 (~old 4pm); Evening 0.80; Dusk
## 0.55 (8pm was ~0.65 and red); Night 0.42; Midnight 0.26 (old midnight ~0.33, 20% darker);
## Bedtime 0.20.
const BRIGHTNESS := {"Morning": 0.81, "Noon": 1.0, "Afternoon": 1.0, "Golden": 0.925, "Evening": 0.80,
		"Dusk": 0.55, "Night": 0.42, "Midnight": 0.26, "Bedtime": 0.20}

## TWEAKABLE -- the hour each colour is at its peak, counted from midnight (26 = 2am). The
## colour blends in a straight line between neighbours, and holds at the Bedtime peak after 2am.
const GRADE_PEAK_HOURS := [
	[8.0, "Morning"],
	[12.0, "Noon"],
	[16.0, "Golden"],
	[18.0, "Evening"],    # 4pm -> 6pm: fast swing into strong orange-red
	[20.0, "Dusk"],       # 6pm -> 8pm: fast swing from red to dark blue
	[22.0, "Night"],
	[24.0, "Midnight"],
	[26.0, "Bedtime"],
]

## TWEAKABLE -- lights (sheets and PointLight2Ds, indoors and out) fade up between these hours,
## then stay at full until the bed. 6pm is half strength.
const LIGHTS_START_HOUR := 16.0
const LIGHTS_PEAK_HOUR := 20.0

## Which lights sheet each time draws: "_Open_Lights.png" normally, "_Closed_Lights.png"
## once the shops have shut. A time not listed here uses the open sheet.
const OPEN_LIGHTS_SUFFIX := "_Open_Lights.png"
const CLOSED_LIGHTS_SUFFIX := "_Closed_Lights.png"
const CLOSED_LIGHTS_TIMES := ["Bedtime"]

## ---- INTERIORS ------------------------------------------------------------------
## Indoors wears a much softer version of the same grade: a room has its own lighting, so
## dusk and night only take the edge off it instead of plunging it into blue. Interiors
## use the same lights sheets ("<sheet>_Open_Lights.png", "_Closed_Lights.png" at Bedtime)
## for curtains drawn / windows gone dark / lamps lit, on the same lights_strength() ramp.
##
## TWEAKABLE -- how much of the OUTDOOR colour tint reaches indoors (0 = none, 1 = the full
## outdoor tint). Only the hue shift; the darkening is INTERIOR_BRIGHTNESS below.
## ISSUE #488: tint and darkening both pushed ~25% stronger (tint was 0.25 / 0 / 0.3 / 0.3 / 0.35;
## brightness was 0.97 / 1.0 / 0.92 / 0.82 / 0.72 - the DARKENING, 1 - brightness, is what grew 25%).
## 2026-11-09: tint and darkening both another 20% stronger with the gradual clock (tint was
## 0.3125 / 0 / 0.375 / 0.375 / 0.4375; brightness was 0.9625 / 1.0 / 0.9 / 0.775 / 0.65).
## 2026-12-02: new peaks added; Evening / Midnight / Bedtime tints divided by their raised
## outdoor STRENGTH so rooms look as they did.
const INTERIOR_TINT := {"Morning": 0.375, "Noon": 0.0, "Afternoon": 0.0, "Golden": 0.45, "Evening": 0.24,
		"Dusk": 0.5, "Night": 0.45, "Midnight": 0.42, "Bedtime": 0.44}
## TWEAKABLE -- indoor brightness multiplier (outdoors is 0.90 / 1.0 / 0.85 / 0.459 / 0.20).
const INTERIOR_BRIGHTNESS := {"Morning": 0.955, "Noon": 1.0, "Afternoon": 1.0, "Golden": 0.94, "Evening": 0.88,
		"Dusk": 0.8, "Night": 0.73, "Midnight": 0.65, "Bedtime": 0.58}

## TWEAKABLE -- atlas cell size in px, used to undo Godot's tile-atlas padding.
const TILE_PX := 16.0

## ---- PointLight2D styling (style_lights) ------------------------------------------
## Lights are only switched on (by each map's set_time_of_day) at Evening, Night and Bedtime;
## their strength is lights_strength() below, the same ramp as the lights sheets.

## TWEAKABLE -- the round street / garden / harbour / prom glows (additive, radial
## gradient) are redrawn as a warm pool: a bright core easing smoothly out to nothing,
## instead of a hard-edged saturated-orange blob that went pink over the
## blue night. Window beams, the lighthouse and MIX-mode lamps keep their own look.
const POOL_COLOUR := Color(1.0, 0.88, 0.55)
## Falloff curve: points along the radius (fraction of the old glow's radius) and the
## brightness at each, blended smoothly between. Eases out like a real lamp: bright
## centre, long soft tail, no visible edge.
const POOL_STOPS := [0.0, 0.2, 0.45, 0.7, 1.0]
const POOL_ALPHAS := [0.95, 0.65, 0.35, 0.12, 0.0]
## Converts the old per-light brightness (colour x alpha x energy) to the new energy, so
## lights authored brighter or dimmer keep their relative strength.
const POOL_ENERGY_SCALE := 0.55
## Pool radius relative to the light as placed in the scene (1.0 = the authored size).
const POOL_SIZE := 1.4
## Resolution of the pool texture (higher = smoother gradient).
## 2026-12-02: 256 -> 1024 (each texel was ~1 world px = 2.5 screen px, which read as blocky).
const POOL_TEXTURE_PX := 1024
## Every other light texture is upscaled to at least this many px across (see _smooth_light_texture).
const LIGHT_TEXTURE_MIN_PX := 512
## Shadow edge softness for lights that cast shadows (PCF13 filter).
const LIGHT_SHADOW_SMOOTH := 1.5

const LIGHT_WANTED_META := "tod_light_wanted"
const LIGHT_FULL_ENERGY_META := "tod_light_full_energy"

static var _pool_textures := {}   # old glow texture -> its pool replacement
static var _smooth_textures := {}  # original light texture -> [upscaled copy, scale factor]

static var _world_material: ShaderMaterial = null
static var _tree_line_mat: ShaderMaterial = null
static var _sheet_materials := {}   # sheet path + lights suffix -> ShaderMaterial (with or without lights)
static var _lights_suffix := OPEN_LIGHTS_SUFFIX   # set by apply_time, read when a tilemap is graded


## Writes the four globals for a moment on the clock: the colour blended between the two
## neighbouring peaks in GRADE_PEAK_HOURS. `slot` only picks the lights sheet (shops shut at
## Bedtime). `interior` uses the softer INTERIOR_* tables. Cheap, and safe to call while a map
## is on screen: nothing needs regrading, every material reads these globals.
static func apply_clock(hours: float, slot: String, interior: bool = false) -> void:
	var low: Array = GRADE_PEAK_HOURS[0]
	var high: Array = GRADE_PEAK_HOURS[GRADE_PEAK_HOURS.size() - 1]
	for i in GRADE_PEAK_HOURS.size() - 1:
		if hours < float(GRADE_PEAK_HOURS[i + 1][0]):
			low = GRADE_PEAK_HOURS[i]
			high = GRADE_PEAK_HOURS[i + 1]
			break
	var t := clampf(inverse_lerp(float(low[0]), float(high[0]), hours), 0.0, 1.0)
	if interior:
		print("ISSUE #488 FIX ACTIVE: interior grade ", GameState.clock_label(hours), " between ", low[1], " and ", high[1])
	var a := _resolved_grade(String(low[1]), interior)
	var b := _resolved_grade(String(high[1]), interior)
	var c: Vector3 = (a["curve"] as Vector3).lerp(b["curve"], t)
	_lights_suffix = CLOSED_LIGHTS_SUFFIX if CLOSED_LIGHTS_TIMES.has(slot) else OPEN_LIGHTS_SUFFIX
	RenderingServer.global_shader_parameter_set("tod_red", (a["red"] as Vector4).lerp(b["red"], t))
	RenderingServer.global_shader_parameter_set("tod_green", (a["green"] as Vector4).lerp(b["green"], t))
	RenderingServer.global_shader_parameter_set("tod_blue", (a["blue"] as Vector4).lerp(b["blue"], t))
	RenderingServer.global_shader_parameter_set("tod_curve", Vector4(c.x, c.y, c.z, lights_strength(hours)))
	_apply_glint(hours)
	_apply_wind(hours)
	_apply_wave(hours)


## TWEAKABLE -- sun glints on water through the day, blended between rows by the clock hour.
## [hour, colour, strength 0..1, how many (x density), typical size 0..1 (single pixel -> big star),
##  size spread (0 = all the same; higher = mostly small with the odd big one)].
## Lamp / lighthouse glints at night are separate (World_Time_Grade lamp_glint_*).
const GLINT_KEYS := [
	# 2026-12-02: cut ~20% morning / ~50% rest of day, then a further ~15% everywhere.
	[6.0,  Color(0.70, 0.84, 1.00), 0.0,  0.34, 0.08, 0.2],
	[8.0,  Color(0.72, 0.86, 1.00), 0.37, 0.41, 0.12, 0.3],   # morning: soft blue, a few
	[11.0, Color(0.94, 0.97, 1.00), 0.36, 0.42, 0.13, 0.8],
	[13.0, Color(1.00, 0.98, 0.86), 0.42, 0.60, 0.15, 1.2],   # midday: white-gold, the most
	[15.5, Color(1.00, 0.95, 0.78), 0.38, 0.50, 0.17, 1.3],
	[17.5, Color(1.00, 0.76, 0.45), 0.36, 0.24, 0.30, 1.4],   # evening: warm, fewer, some big
	[19.0, Color(1.00, 0.55, 0.35), 0.24, 0.17, 0.40, 1.2],   # sunset: orange-red
	[20.5, Color(1.00, 0.45, 0.35), 0.0,  0.13, 0.40, 1.0],   # night: none
	[30.0, Color(1.00, 0.45, 0.35), 0.0,  0.13, 0.40, 1.0],
]


## TWEAKABLE -- wind strength through the day (x the sway amounts in World_Time_Grade.gdshader),
## blended by the clock hour: [hour, strength]. 1.0 = the original tuning.
const WIND_KEYS := [
	[6.0,  0.90],
	[8.0,  0.90],   # morning
	[14.0, 1.20],   # afternoon
	[18.0, 1.50],   # evening
	[22.0, 2.00],   # night
	[24.0, 3.33],   # midnight onwards: double the old 2.5 (sway amounts were also raised 50%)
	[30.0, 3.33],
]

## TWEAKABLE -- sea roughness through the day (x wave warp / slope shading in
## World_Time_Grade.gdshader; crests, surf reach and ponds take a gentler share). [hour, strength]
## 1.0 = morning. Midnight 1.92 = ~2.5x the warp the sea had before 2026-12-02's +30% base bump.
const WAVE_KEYS := [
	[6.0,  1.0],
	[8.0,  1.0],    # morning
	[14.0, 1.2],
	# 2026-12-02: the evening -> midnight rise cut 20% (was 1.45 / 1.7 / 1.92).
	[18.0, 1.36],
	[22.0, 1.56],
	[24.0, 1.74],   # midnight: roughest
	[30.0, 1.74],
]

## The current WAVE_KEYS value (World_Boat_Bob's riders read it; shaders read world_wave).
static var wave_now := 1.0


static func _apply_wave(hours: float) -> void:
	wave_now = _keyed(WAVE_KEYS, hours)
	RenderingServer.global_shader_parameter_set("world_wave", wave_now)


## Blends a [[hour, value], ...] table by the clock hour.
static func _keyed(keys: Array, hours: float) -> float:
	var a: Array = keys[0]
	var b: Array = keys[keys.size() - 1]
	for i in keys.size() - 1:
		if hours < float(keys[i + 1][0]):
			a = keys[i]
			b = keys[i + 1]
			break
	if b[0] == a[0]:
		return float(a[1])
	return lerpf(a[1], b[1], clampf(inverse_lerp(float(a[0]), float(b[0]), hours), 0.0, 1.0))


static func _apply_wind(hours: float) -> void:
	var a: Array = WIND_KEYS[0]
	var b: Array = WIND_KEYS[WIND_KEYS.size() - 1]
	for i in WIND_KEYS.size() - 1:
		if hours < float(WIND_KEYS[i + 1][0]):
			a = WIND_KEYS[i]
			b = WIND_KEYS[i + 1]
			break
	var t := clampf(inverse_lerp(float(a[0]), float(b[0]), hours), 0.0, 1.0) if b[0] != a[0] else 0.0
	RenderingServer.global_shader_parameter_set("world_wind", lerpf(a[1], b[1], t))


static func _apply_glint(hours: float) -> void:
	var a: Array = GLINT_KEYS[0]
	var b: Array = GLINT_KEYS[GLINT_KEYS.size() - 1]
	for i in GLINT_KEYS.size() - 1:
		if hours < float(GLINT_KEYS[i + 1][0]):
			a = GLINT_KEYS[i]
			b = GLINT_KEYS[i + 1]
			break
	var t := clampf(inverse_lerp(float(a[0]), float(b[0]), hours), 0.0, 1.0) if b[0] != a[0] else 0.0
	var col: Color = (a[1] as Color).lerp(b[1], t)
	RenderingServer.global_shader_parameter_set("world_glint", Vector4(col.r, col.g, col.b, lerpf(a[2], b[2], t)))
	RenderingServer.global_shader_parameter_set("world_glint_shape", Vector4(lerpf(a[3], b[3], t), lerpf(a[4], b[4], t), lerpf(a[5], b[5], t), 0.0))


## No grade at all, lights off: a room that opts out of time of day.
static func apply_identity() -> void:
	var id: Dictionary = GRADES["Afternoon"]
	_lights_suffix = OPEN_LIGHTS_SUFFIX
	RenderingServer.global_shader_parameter_set("tod_red", id["red"])
	RenderingServer.global_shader_parameter_set("tod_green", id["green"])
	RenderingServer.global_shader_parameter_set("tod_blue", id["blue"])
	RenderingServer.global_shader_parameter_set("tod_curve", Vector4(0.0, 0.0, 0.0, 0.0))
	_apply_glint(13.0)
	_apply_wind(14.0)
	_apply_wave(8.0)


## 0 before LIGHTS_START_HOUR, rising to 1 at LIGHTS_PEAK_HOUR, 1 from then until the bed.
static func lights_strength(hours: float) -> float:
	return clampf(inverse_lerp(LIGHTS_START_HOUR, LIGHTS_PEAK_HOUR, hours), 0.0, 1.0)


## Peaks that reuse another peak's colour rows (only STRENGTH / BRIGHTNESS differ).
const GRADE_ALIASES := {"Golden": "Evening", "Dusk": "Night", "Midnight": "Bedtime"}


## One slot's peak grade as final shader rows: pushed from identity by STRENGTH, then scaled
## by BRIGHTNESS.
static func _resolved_grade(time: String, interior: bool) -> Dictionary:
	var g: Dictionary = GRADES[GRADE_ALIASES.get(time, time)]
	var id: Dictionary = GRADES["Afternoon"]
	var k: float = STRENGTH.get(time, 1.0)
	var b: float = BRIGHTNESS.get(time, 1.0)
	if interior:
		k *= INTERIOR_TINT.get(time, 0.0)
		b = INTERIOR_BRIGHTNESS.get(time, 1.0)
	var rows := {"curve": (g["curve"] as Vector3) * k * b}
	for key in ["red", "green", "blue"]:
		rows[key] = (id[key] + (g[key] - id[key]) * k) * b
	return rows


## Grades `root` and everything under it.
static func grade_tree(root: Node, map_root: Node) -> void:
	grade_node(root, map_root)
	for child in root.get_children():
		grade_tree(child, map_root)


## Gives one node the grade material, unless it is UI (under a CanvasLayer inside the map),
## opted out, a light, or already has a material of its own.
static func grade_node(node: Node, map_root: Node) -> void:
	if not (node is CanvasItem) or node is Light2D or node is LightOccluder2D:
		return
	var item := node as CanvasItem
	if item.material != null:
		return
	# "Use Parent Material" is ticked on many TileMapLayers under the empty TileMap group
	# nodes. Only honour it when the parent really has a shader of its own to share.
	if item.use_parent_material:
		var parent := item.get_parent() as CanvasItem
		if parent != null and parent.material != null and not _is_grade_material(parent.material):
			return
	var n: Node = node
	while n != null and n != map_root:
		if n is CanvasLayer or n.is_in_group(NO_GRADE_GROUP):
			return
		n = n.get_parent()
	item.use_parent_material = false
	if node is TileMapLayer:
		item.material = _material_for_tilemap(node as TileMapLayer)
	elif _is_tree_line_image(node):
		item.material = _tree_line_material()
	else:
		item.material = _shared_world_material()


## Painted tree walls (TreeLine*.png on a TextureRect / Sprite2D) sway in the wind too.
static func _is_tree_line_image(node: Node) -> bool:
	var tex: Texture2D = null
	if node is TextureRect:
		tex = (node as TextureRect).texture
	elif node is Sprite2D:
		tex = (node as Sprite2D).texture
	return tex != null and tex.resource_path.get_file().begins_with(TREE_LINE_PREFIX)


static func _tree_line_material() -> ShaderMaterial:
	if _tree_line_mat == null:
		_tree_line_mat = ShaderMaterial.new()
		_tree_line_mat.shader = WORLD_SHADER
		_tree_line_mat.set_shader_parameter("image_sway", true)
	return _tree_line_mat


static func _is_grade_material(mat: Material) -> bool:
	return mat is ShaderMaterial and (mat as ShaderMaterial).shader == WORLD_SHADER


static func _shared_world_material() -> ShaderMaterial:
	if _world_material == null:
		_world_material = ShaderMaterial.new()
		_world_material.shader = WORLD_SHADER
	return _world_material


## One material per sheet (and lights sheet) so its lights overlay can ride along; sheets
## without one share the plain world material. Closed lights fall back to the open sheet.
static func _material_for_tilemap(layer: TileMapLayer) -> ShaderMaterial:
	var sheet := _sheet_path(layer.tile_set)
	if sheet == "":
		return _shared_world_material()
	var cache_key := sheet + "|" + _lights_suffix
	if _sheet_materials.has(cache_key):
		return _sheet_materials[cache_key]
	var mat := _shared_world_material()
	var lights_path := sheet.get_basename() + _lights_suffix
	if not ResourceLoader.exists(lights_path):
		lights_path = sheet.get_basename() + OPEN_LIGHTS_SUFFIX
	var has_lights := ResourceLoader.exists(lights_path)
	var atlas := _first_atlas(layer.tile_set)
	# Wind sway / sea waves / pond glints per tile (World_Tile_FX.gd).
	var fx_map := WorldTileFX.texture_for(atlas.texture if atlas != null else null)
	if has_lights or fx_map != null:
		mat = ShaderMaterial.new()
		mat.shader = WORLD_SHADER
		mat.set_shader_parameter("tile_px", TILE_PX)
		mat.set_shader_parameter("atlas_padded", atlas != null and atlas.use_texture_padding)
		if has_lights:
			mat.set_shader_parameter("has_lights", true)
			mat.set_shader_parameter("lights_texture", load(lights_path))
		if fx_map != null:
			mat.set_shader_parameter("has_fx", true)
			mat.set_shader_parameter("fx_map", fx_map)
	_sheet_materials[cache_key] = mat
	return mat


static func _first_atlas(tile_set: TileSet) -> TileSetAtlasSource:
	if tile_set == null:
		return null
	for i in tile_set.get_source_count():
		var src := tile_set.get_source(tile_set.get_source_id(i))
		if src is TileSetAtlasSource:
			return src
	return null


static func _sheet_path(tile_set: TileSet) -> String:
	var atlas := _first_atlas(tile_set)
	if atlas == null or atlas.texture == null:
		return ""
	return atlas.texture.resource_path


## Restyles and scales every PointLight2D under `root` for the time on the clock. Runs on map
## load and again whenever the clock moves on a map that stays on screen (a fish), so each
## light remembers its full strength and whether its map wanted it on. Lights are hidden
## outright while the strength is 0.
static func style_lights(root: Node, hours: float) -> void:
	var k: float = lights_strength(hours)
	for node in root.find_children("*", "PointLight2D", true, false):
		var light := node as PointLight2D
		# A Pokémon's glow sets its own energy every frame from lights_strength() too.
		if light is PokemonGlow:
			continue
		if not light.has_meta(LIGHT_WANTED_META):
			light.set_meta(LIGHT_WANTED_META, light.visible)
		if k <= 0.0:
			light.visible = false
			continue
		if not light.has_meta(LIGHT_FULL_ENERGY_META):
			if _is_round_glow(light):
				var old := light.color
				var strength := maxf(old.r, maxf(old.g, old.b)) * old.a * light.energy
				var old_tex := light.texture as GradientTexture2D
				light.texture = _pool_for(old_tex)
				# A light's size is its texture's pixel size x texture_scale: keep the footprint.
				light.texture_scale *= float(old_tex.width) / float(POOL_TEXTURE_PX) * POOL_SIZE
				light.color = POOL_COLOUR
				light.energy = strength * POOL_ENERGY_SCALE
			else:
				_smooth_light_texture(light)
			# Soft shadow edges instead of hard stair-stepped ones.
			if light.shadow_enabled and light.shadow_filter == Light2D.SHADOW_FILTER_NONE:
				light.shadow_filter = Light2D.SHADOW_FILTER_PCF13
				light.shadow_filter_smooth = LIGHT_SHADOW_SMOOTH
			light.set_meta(LIGHT_FULL_ENERGY_META, light.energy)
		light.energy = float(light.get_meta(LIGHT_FULL_ENERGY_META)) * k
		light.visible = bool(light.get_meta(LIGHT_WANTED_META))


## Lights are drawn with the project's nearest-neighbour filter, so a small light texture
## stretched big (the forest lamps: 64px x5) shows as big blocks. Swap in a copy at least
## LIGHT_TEXTURE_MIN_PX across -- a finer gradient, or the image upscaled smoothly -- and shrink
## texture_scale to match, so the light keeps exactly its size. Gradients are stored in float
## (use_hdr) so they don't band either. Done once per light, shared per texture.
static func _smooth_light_texture(light: PointLight2D) -> void:
	var tex := light.texture
	if tex == null:
		return
	if not _smooth_textures.has(tex):
		var w := tex.get_width()
		var h := tex.get_height()
		var factor := 1
		if w > 0 and w < LIGHT_TEXTURE_MIN_PX:
			factor = ceili(LIGHT_TEXTURE_MIN_PX / float(w))
		var smooth: Texture2D = tex
		if tex is GradientTexture2D:
			var g := (tex as GradientTexture2D).duplicate() as GradientTexture2D
			g.width = w * factor
			g.height = h * factor
			g.use_hdr = true
			smooth = g
		elif factor > 1:
			var img := tex.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.resize(w * factor, h * factor, Image.INTERPOLATE_CUBIC)
				smooth = ImageTexture.create_from_image(img)
			else:
				factor = 1
		_smooth_textures[tex] = [smooth, factor]
	var entry: Array = _smooth_textures[tex]
	light.texture = entry[0]
	light.texture_scale /= float(entry[1])


static func _is_round_glow(light: PointLight2D) -> bool:
	var tex := light.texture as GradientTexture2D
	if tex == null or tex.fill != GradientTexture2D.FILL_RADIAL:
		return false
	return light.blend_mode == Light2D.BLEND_MODE_ADD


## Same size and centre as the glow it replaces, so every hand-placed light keeps its
## footprint; only the falloff and colour change. Shared by every light using that texture.
static func _pool_for(old: GradientTexture2D) -> GradientTexture2D:
	if _pool_textures.has(old):
		return _pool_textures[old]
	# Where the old gradient faded to nothing: its last stop with any alpha left.
	var edge := 1.0
	var g := old.gradient
	if g != null:
		for i in g.get_point_count():
			if g.get_color(i).a <= 0.001:
				edge = g.get_offset(i)
				break
	var pool := Gradient.new()
	pool.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	pool.offsets = PackedFloat32Array(POOL_STOPS.map(func(r): return r * edge))
	pool.colors = PackedColorArray(POOL_ALPHAS.map(func(a): return Color(1, 1, 1, a)))
	var tex := GradientTexture2D.new()
	tex.gradient = pool
	tex.fill = GradientTexture2D.FILL_RADIAL
	# Same radius as the old glow, but centred exactly: the old glows' fill_from was
	# (0.476, 0.482), which sat every pool ~5px up-left of its light's position.
	var radius := old.fill_from.distance_to(old.fill_to)
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5 + radius, 0.5)
	# Fine enough that each texel is ~1 world px at the usual light scale (the old 64px
	# glows stretched each texel to ~3px, which showed as steps in the falloff).
	tex.width = POOL_TEXTURE_PX
	tex.height = POOL_TEXTURE_PX
	tex.use_hdr = true   # float texture: no 8-bit banding rings in the falloff
	_pool_textures[old] = tex
	return tex

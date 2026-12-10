extends Node

# ============================================================
# PACK ANIM PLAYER — plays a Gen 9 Move Animation Project (Pokémon Essentials) animation
# ============================================================
# Data: Attack_Animation_Data/Pack_Anims/<Move_ICEBEAM>.json, made by Scripts/Utilities/attack_anim_import.py
# (format notes at its top). Sheets: Image_Assets/Attack_Anims/<graphic>.png, 192x192 cells.
#
# Essentials draws a 512x384 screen with the user bottom-left (128,224) and the target top-right (384,96), so the
# user->target line climbs ~27 degrees. Our cards sit side by side, so each cell is placed by its FOCUS:
#   1 target / 2 user  - an offset from that card's centre, x mirrored when the attacker is on the right
#   3 user+target      - a similarity transform taking the editor's user->target line onto ours (rotation +
#                        scale; a reflection when the attacker is on the right, so "above the line" stays above).
#                        The sprite turns with it, so beams and streams point straight at the defender.
#   4 screen           - the 512x384 screen fitted to our screen height, mirrored when the attacker is on the right
# The battler cells (-1 user / -2 target) move the cards themselves through Card_FX.motion.
# Times are Essentials frames (FPS per second) through GameState.match_time.

const DATA_DIR := "res://Attack_Animation_Data/Pack_Anims/"
const IMG_DIR := "res://Image_Assets/Attack_Anims/"
const FPS := 20.0
const CELL := 192.0
const ED_USER := Vector2(128, 224)
const ED_TARGET := Vector2(384, 96)
const ED_SCREEN := Vector2(512, 384)

# ── TWEAKABLE ──────────────────────────────────────────────────────────────────────────────
## Effect size: a 192px Essentials cell is drawn this many card heights tall (1.0 = as tall as a card).
const SIZE := 0.85
## How far a card follows its battler cell, x the user->target scale. Over 1 because Essentials' battler sprites are
## wider than the gap they cross, so a Tackle that bumps there would stop short of our card.
const BODY_MOVE := 1.3
## The screen-wide backgrounds (Blizzard's storm, Sheer Cold's ice...) at most this opaque.
const BG_MAX_ALPHA := 0.9
const BG_FADE_OUT := 0.2
## z: behind the card ghosts (140) but over the dim (138) / in front of everything on the board.
const Z_BEHIND := 139
const Z_FRONT := 160
const Z_BG := 138
const Z_FG := 162

const INDEX := "res://Attack_Animation_Data/pack_anim_index.json"
## A focus-3 cell this close (Essentials px) to the target point counts as landing on the target (bench hits).
const NEAR_TARGET := 110.0

var vfx    # Attack_VFX
var _index: Dictionary = {}      # anim name -> {"file", "graphic", "frames", "impact", "self", ...}
var _cache: Dictionary = {}      # anim name -> Dictionary ({} = missing)
var _tex: Dictionary = {}        # graphic -> Texture2D
var _shaders: Dictionary = {}    # blend -> Shader
var _on_target: Dictionary = {}  # anim name -> bool
var _moves: Dictionary = {}      # anim name + battler key -> bool


func _ready() -> void:
	if FileAccess.file_exists(INDEX):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if d is Dictionary:
			_index = d


func anim_names() -> Array:
	var names := _index.keys()
	names.sort_custom(func(a, b): return str(a).naturalnocasecmp_to(str(b)) < 0)
	return names


## The index entry (section, frames, impact, self, graphic...).
func info(name: String) -> Dictionary:
	return _index.get(name, {})


func anim(name: String) -> Dictionary:
	if name == "":
		return {}
	if not _cache.has(name):
		var d = null
		var path := DATA_DIR + str(_index.get(name, {}).get("file", ""))
		if _index.has(name) and FileAccess.file_exists(path):
			d = JSON.parse_string(FileAccess.get_file_as_string(path))
		_cache[name] = d if d is Dictionary else {}
		if not (d is Dictionary):
			push_warning("PACK ANIM: missing " + name)
	return _cache[name]


## True if any cell of `a` lands on the target (focus 1, or a user->target cell near the target point).
func has_target_cells(a: Dictionary) -> bool:
	var key := str(a.get("name", ""))
	if not _on_target.has(key):
		var found := false
		for fr in a.get("frames", []):
			for c in (fr as Dictionary).get("c", []):
				if _near_target(c):
					found = true
					break
			if found:
				break
		_on_target[key] = found
	return _on_target[key]


static func _near_target(c: Array) -> bool:
	var focus := int(c[0])
	return focus == 1 or (focus == 3 and Vector2(float(c[1]), float(c[2])).distance_to(ED_TARGET) <= NEAR_TARGET)


func has_texture(g: String) -> bool:
	return _tex.has(g)


static func _fps(a: Dictionary) -> float:
	return maxf(float(a.get("fps", FPS)), 1.0)


## Every texture an animation draws (for prewarming).
func graphics_of(a: Dictionary) -> Array:
	var out: Array = []
	if str(a.get("graphic", "")) != "":
		out.append(str(a["graphic"]))
	for t in a.get("timing", []):
		if int(t.get("type", 0)) in [1, 3] and t.has("name"):
			out.append(str(t["name"]))
	return out


func texture(g: String) -> Texture2D:
	if not _tex.has(g):
		var t = load(IMG_DIR + g) if ResourceLoader.exists(IMG_DIR + g) else null
		_tex[g] = t if t is Texture2D else null
	return _tex[g]


func put_texture(g: String, t: Texture2D) -> void:
	_tex[g] = t


## Seconds (base, before match_time) the animation runs, and to its impact frame.
static func length_of(a: Dictionary) -> float:
	return float((a.get("frames", []) as Array).size()) / _fps(a)

static func impact_of(a: Dictionary) -> float:
	return float(a.get("impact", 0)) / _fps(a)


## The geometry one play is laid out in. a/b = attacker / defender card rects (global); the same rect twice for
## an animation on one card (a Special Condition, a heal).
func geometry(a: Rect2, b: Rect2, size_mult: float = 1.0) -> Dictionary:
	var A := a.get_center()
	var B := b.get_center()
	var flip := B.x < A.x - 1.0
	var card_h := maxf(maxf(a.size.y, b.size.y), 60.0)
	var s := SIZE * card_h / CELL * size_mult
	var e_vec := Vector2(-256, -128) if flip else Vector2(256, -128)
	var d := B - A
	var k := s
	var theta := 0.0
	if d.length() > 1.0:
		k = d.length() / e_vec.length()
		theta = d.angle() - e_vec.angle()
	var vr: Rect2 = vfx.get_viewport().get_visible_rect()
	var sc: float = vr.size.y / ED_SCREEN.y
	return {"A": A, "B": B, "flip": flip, "s": s, "k": k, "theta": theta, "screen_c": vr.get_center(),
		"screen_s": sc, "screen": vr}


## Where an Essentials cell sits on our screen, its extra rotation (radians) and its sprite scale.
static func place(g: Dictionary, focus: int, x: float, y: float) -> Array:
	var flip: bool = g["flip"]
	var mx := -1.0 if flip else 1.0
	match focus:
		1:
			return [g["B"] + Vector2((x - ED_TARGET.x) * mx, y - ED_TARGET.y) * float(g["s"]), 0.0, float(g["s"])]
		2:
			return [g["A"] + Vector2((x - ED_USER.x) * mx, y - ED_USER.y) * float(g["s"]), 0.0, float(g["s"])]
		3:
			var rel := Vector2(x, y) - ED_USER
			if flip:
				rel.x = -rel.x
			return [g["A"] + rel.rotated(float(g["theta"])) * float(g["k"]), float(g["theta"]), float(g["s"])]
		_:
			var p := Vector2(x, y) - ED_SCREEN / 2.0
			p.x *= mx
			return [g["screen_c"] + p * float(g["screen_s"]), 0.0, float(g["screen_s"])]


## A battler cell's offset from its home, in our px: the focus-3 transform without the translation, so a user
## cell that travels the whole editor user->target line travels the whole way to our defender.
static func body_offset(g: Dictionary, cell: Array, home: Vector2) -> Vector2:
	var rel := Vector2(float(cell[1]), float(cell[2])) - home
	if g["flip"]:
		rel.x = -rel.x
	return rel.rotated(float(g["theta"])) * float(g["k"]) * BODY_MOVE


## A battler cell at rest: at home, full size, unturned, opaque, untinted.
static func _at_rest(c: Array, home: Vector2, any_alpha: bool = false) -> bool:
	return absf(float(c[1]) - home.x) < 0.5 and absf(float(c[2]) - home.y) < 0.5 and int(c[3]) == 100 \
		and int(c[4]) == 100 and absf(float(c[5])) < 0.01 and (any_alpha or int(c[9]) >= 255) and c[11] == null and c[12] == null


# ============================================================
# PLAYING
# ============================================================

## One running play.
class _Run extends RefCounted:
	var a: Dictionary
	var g: Dictionary
	var fps := 20.0
	var sprites: Array = []         # cell slot -> Sprite2D
	var bg: Sprite2D = null
	var fg: Sprite2D = null
	var planes: Dictionary = {}     # "bg"/"fg" -> {"x", "y", "op", "col"}
	var timing: Dictionary = {}     # frame -> [timing entries], the plane sets (1/3) before the moves (2/4)
	var frame := -1
	var on_impact: Callable
	var impact_sent := false
	var only_target := false
	var no_planes := false
	var no_alpha := false
	var hue := 0.0
	var all_front := false   # ISSUE #597: every cell over the cards


## Plays `a` laid out in `g`. opts: on_impact (Callable, fired once at the impact frame); only_target (bench hits:
## just the cells that land on the target, no backgrounds, no card movement); no_planes; no_bodies; hue (extra
## degrees); user / target (card_objects whose cards follow their battler cells); target_hold (Callable -> bool:
## true once the defender's own hit reaction has taken over).
func play(a: Dictionary, g: Dictionary, opts: Dictionary = {}) -> void:
	var frames: Array = a.get("frames", [])
	var r := _Run.new()
	if opts.has("on_impact"):
		r.on_impact = opts["on_impact"]
	if frames.is_empty():
		_fire_impact(r)
		return
	r.a = a
	r.g = g
	r.fps = _fps(a)
	r.only_target = bool(opts.get("only_target", false))
	r.no_planes = r.only_target or bool(opts.get("no_planes", false))
	r.all_front = bool(opts.get("all_front", false))
	# The Common: animations (Special Conditions, heal...) often leave the battler "invisible": only the moves
	# (Fly, Dig, Phantom Force...) may hide a card.
	r.no_alpha = str(a.get("name", "")).begins_with("Common:")
	r.hue = (float(a.get("hue", 0)) + float(opts.get("hue", 0.0))) / 360.0
	for t in a.get("timing", []):
		var kind := int(t.get("type", 0))
		if kind == 0:
			continue
		var f := int(t.get("f", 0))
		if not r.timing.has(f):
			r.timing[f] = []
		if kind in [1, 3]:
			(r.timing[f] as Array).push_front(t)
		else:
			(r.timing[f] as Array).append(t)
	var impact := int(a.get("impact", 0))
	var total := GameState.match_time(float(frames.size()) / r.fps)
	if total <= 0.0:
		_fire_impact(r)
		return
	# The cards follow their battler cells (and stand above the backgrounds) for the whole play.
	if not r.only_target and not bool(opts.get("no_bodies", false)) and vfx.main.card_fx != null:
		var user: card_object = opts.get("user", null)
		var target: card_object = opts.get("target", null)
		var hold: Callable = opts.get("target_hold", Callable())
		if bool(opts.get("self_t", false)) and user != null:
			# ISSUE #582: a self move keyed to the target cell - that motion is the USER's; the target stays put.
			_body(user, r, total, "t", ED_TARGET, Callable())
		else:
			if user != null:
				_body(user, r, total, "u", ED_USER, Callable())
			if target != null and target != user:
				_body(target, r, total, "t", ED_TARGET, hold)
	var tw := create_tween()
	tw.tween_method(func(f: float) -> void:
		var i := mini(int(f), frames.size() - 1)
		while r.frame < i:
			r.frame += 1
			_timing(r, r.frame)
			if r.frame >= impact:
				_fire_impact(r)
		_draw_frame(r, frames[i]), 0.0, float(frames.size()) - 0.001, total)
	await tw.finished
	_fire_impact(r)
	_finish(r)


func _fire_impact(r: _Run) -> void:
	if r.impact_sent:
		return
	r.impact_sent = true
	if r.on_impact.is_valid():
		r.on_impact.call()


## A card following its battler cell: offset, rotation, zoom, opacity and tone/colour. A cell at rest writes
## nothing (so a Special Condition's own sway, a hit reaction... aren't flattened), but the card still stands in
## a ghost above the backgrounds.
func _body(card: card_object, r: _Run, total: float, key: String, home: Vector2, hold: Callable) -> void:
	var frames: Array = r.a["frames"]
	var wrote := [false]
	await vfx.main.card_fx.motion(card, total, func(e: Dictionary, f: float) -> void:
		if hold.is_valid() and bool(hold.call()):
			return   # the hit reaction owns the defender now
		var i := clampi(int(f * float(frames.size())), 0, frames.size() - 1)
		var c = (frames[i] as Dictionary).get(key)
		if not (c is Array) or _at_rest(c, home, r.no_alpha):
			if wrote[0]:
				wrote[0] = false
				e["offset"] = Vector2.ZERO
				e["rot"] = 0.0
				e["scale"] = Vector2.ONE
				e["alpha"] = 1.0
				e["tint"] = Color.WHITE
			return
		wrote[0] = true
		e["z"] = 2 if key == "t" else 4
		e["offset"] = body_offset(r.g, c, home)
		var ang := deg_to_rad(float(c[5]))
		e["rot"] = ang if r.g["flip"] else -ang
		e["scale"] = Vector2(float(c[3]) / 100.0, float(c[4]) / 100.0)
		e["alpha"] = 1.0 if r.no_alpha else float(c[9]) / 255.0
		e["tint"] = _tint_of(c))


## Essentials tone (+/- r,g,b, gray) and blend colour as a modulate (values over 1 brighten).
static func _tint_of(c: Array) -> Color:
	var col := Color.WHITE
	if c[12] is Array:
		var t: Array = c[12]
		col = Color(1.0 + float(t[0]) / 255.0, 1.0 + float(t[1]) / 255.0, 1.0 + float(t[2]) / 255.0)
		col = Color(maxf(col.r, 0.0), maxf(col.g, 0.0), maxf(col.b, 0.0))
	if c[11] is Array:
		var b: Array = c[11]
		var k := float(b[3]) / 255.0
		col = col.lerp(Color(float(b[0]) / 255.0 * 2.0, float(b[1]) / 255.0 * 2.0, float(b[2]) / 255.0 * 2.0), k)
	return col


func _draw_frame(r: _Run, fr: Dictionary) -> void:
	var cells: Array = fr.get("c", [])
	var used := 0
	var tex := texture(str(r.a.get("graphic", "")))
	for c in cells:
		if r.only_target and not _near_target(c):
			continue
		if tex == null or int(c[8]) < 0:
			continue
		var spr := _sprite(r, used, tex)
		used += 1
		_apply(r, spr, c, tex)
	for i in range(used, r.sprites.size()):
		if is_instance_valid(r.sprites[i]):
			r.sprites[i].visible = false


func _sprite(r: _Run, slot: int, tex: Texture2D) -> Sprite2D:
	while r.sprites.size() <= slot:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.region_enabled = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.z_as_relative = false
		vfx._layer.add_child(spr)
		r.sprites.append(spr)
	return r.sprites[slot]


func _apply(r: _Run, spr: Sprite2D, c: Array, tex: Texture2D) -> void:
	var cols := maxi(1, int(tex.get_width() / CELL))
	var pat := int(c[8])
	spr.region_rect = Rect2(float(pat % cols) * CELL, float(pat / cols) * CELL, CELL, CELL)
	var pl := place(r.g, int(c[0]), float(c[1]), float(c[2]))
	spr.global_position = pl[0]
	var flip: bool = r.g["flip"]
	var ang := deg_to_rad(float(c[5]))
	spr.rotation = (ang if flip else -ang) + float(pl[1])
	var sc := float(pl[2])
	spr.scale = Vector2(float(c[3]) / 100.0 * sc, float(c[4]) / 100.0 * sc)
	spr.flip_h = (int(c[6]) != 0) != flip
	spr.modulate = Color(1, 1, 1, float(c[9]) / 255.0)
	var prio := int(c[10])
	spr.z_index = Z_FRONT if r.all_front else (Z_BEHIND if prio == 0 or prio == 2 else Z_FRONT)
	spr.visible = true
	_material(r, spr, int(c[7]), c[11], c[12])


## Blend (0 normal / 1 add / 2 subtract), animation hue, per-cell colour and tone through one shader.
func _material(r: _Run, spr: Sprite2D, blend: int, col, tone) -> void:
	var needs := r.hue != 0.0 or col is Array or tone is Array or blend != 0
	if not needs:
		spr.material = null
		return
	var mat: ShaderMaterial = spr.material as ShaderMaterial
	if mat == null or int(spr.get_meta("blend", -1)) != blend:
		mat = ShaderMaterial.new()
		mat.shader = _shader(blend)
		spr.material = mat
		spr.set_meta("blend", blend)
	mat.set_shader_parameter("hue_shift", r.hue)
	if col is Array:
		mat.set_shader_parameter("blend_col", Color(float(col[0]) / 255.0, float(col[1]) / 255.0, float(col[2]) / 255.0, float(col[3]) / 255.0))
	else:
		mat.set_shader_parameter("blend_col", Color(0, 0, 0, 0))
	if tone is Array:
		mat.set_shader_parameter("tone", Color(float(tone[0]) / 255.0, float(tone[1]) / 255.0, float(tone[2]) / 255.0, float(tone[3]) / 255.0))
	else:
		mat.set_shader_parameter("tone", Color(0, 0, 0, 0))


func _shader(blend: int) -> Shader:
	if not _shaders.has(blend):
		var mode := "blend_mix"
		if blend == 1:
			mode = "blend_add"
		elif blend == 2:
			mode = "blend_sub"
		var sh := Shader.new()
		sh.code = CELL_SHADER.replace("blend_mix", mode)
		_shaders[blend] = sh
	return _shaders[blend]


## Draws one of each shader once, invisibly, so the first real use doesn't hitch (see ISSUE #524).
func warm(layer: Node) -> Array:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	var out: Array = []
	for b in [0, 1, 2]:
		var spr := Sprite2D.new()
		spr.texture = tex
		var mat := ShaderMaterial.new()
		mat.shader = _shader(b)
		spr.material = mat
		spr.modulate = Color(1, 1, 1, 0.004)
		spr.position = Vector2(-50, -50)
		layer.add_child(spr)
		out.append(spr)
	return out


# ── backgrounds / foregrounds (timing types 1-4) ───────────────────────────────────────────

func _timing(r: _Run, frame: int) -> void:
	if r.no_planes or not r.timing.has(frame):
		return
	for t in r.timing[frame]:
		var kind := int(t.get("type", 0))
		match kind:
			1, 3:
				_set_plane(r, "bg" if kind == 1 else "fg", t)
			2, 4:
				_move_plane(r, "bg" if kind == 2 else "fg", t)


func _set_plane(r: _Run, which: String, t: Dictionary) -> void:
	var tex := texture(str(t.get("name", "")))
	if tex == null:
		return
	var spr: Sprite2D = r.bg if which == "bg" else r.fg
	if spr == null:
		spr = Sprite2D.new()
		spr.region_enabled = true
		spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.centered = false
		spr.z_as_relative = false
		spr.z_index = Z_BG if which == "bg" else Z_FG
		vfx._layer.add_child(spr)
		if which == "bg":
			r.bg = spr
		else:
			r.fg = spr
	spr.texture = tex
	var st := {"x": float(t.get("x", 0)), "y": float(t.get("y", 0)), "op": float(t.get("op", 255)),
		"col": t.get("col", [0, 0, 0, 0])}
	r.planes[which] = st
	_layout_plane(r, spr, st)


## Tweens only the values the entry names, so two moves at once (Blizzard's fade-in and its 34-frame scroll) both run.
func _move_plane(r: _Run, which: String, t: Dictionary) -> void:
	var spr: Sprite2D = r.bg if which == "bg" else r.fg
	if spr == null or not r.planes.has(which):
		return
	var dur := GameState.match_time(float(t.get("dur", 1)) / r.fps)
	if t.has("col"):
		(r.planes[which] as Dictionary)["col"] = t["col"]
	for k in ["x", "y", "op"]:
		if not t.has(k):
			continue
		var from := float(r.planes[which][k])
		var to := float(t[k])
		if dur <= 0.0:
			r.planes[which][k] = to
			continue
		var tw := spr.create_tween()
		tw.tween_method(func(v: float) -> void:
			if not is_instance_valid(spr):
				return
			r.planes[which][k] = v
			_layout_plane(r, spr, r.planes[which]), from, to, dur)
	_layout_plane(r, spr, r.planes[which])


## A plane fills the screen at the screen scale, tiling, scrolled by x / y (mirrored with the attack).
func _layout_plane(r: _Run, spr: Sprite2D, st: Dictionary) -> void:
	var vr: Rect2 = r.g["screen"]
	var sc := float(r.g["screen_s"])
	var mx := -1.0 if r.g["flip"] else 1.0
	spr.global_position = vr.position
	spr.scale = Vector2(sc, sc)
	spr.region_rect = Rect2(-float(st["x"]) * mx, -float(st["y"]), vr.size.x / sc, vr.size.y / sc)
	var a := clampf(float(st["op"]) / 255.0, 0.0, 1.0) * BG_MAX_ALPHA
	var col: Array = st["col"] if st["col"] is Array else [0, 0, 0, 0]
	var k := float(col[3]) / 255.0 if col.size() > 3 else 0.0
	var m := Color.WHITE.lerp(Color(float(col[0]) / 255.0, float(col[1]) / 255.0, float(col[2]) / 255.0), k)
	spr.modulate = Color(m.r, m.g, m.b, a)


func _finish(r: _Run) -> void:
	for spr in r.sprites:
		if is_instance_valid(spr):
			spr.queue_free()
	r.sprites.clear()
	for spr in [r.bg, r.fg]:
		if spr != null and is_instance_valid(spr):
			var tw: Tween = spr.create_tween()
			tw.tween_property(spr, "modulate:a", 0.0, maxf(GameState.match_time(BG_FADE_OUT), 0.01))
			tw.tween_callback(spr.queue_free)


## hue shift (0..1 of a turn), then the cell's blend colour (rgb, a = amount), then its tone (+rgb, a = gray).
const CELL_SHADER := """
shader_type canvas_item;
render_mode blend_mix;
uniform float hue_shift = 0.0;
uniform vec4 blend_col = vec4(0.0);
uniform vec4 tone = vec4(0.0);
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
void fragment() {
	vec4 col = COLOR;
	if (hue_shift != 0.0) {
		vec3 hsv = rgb2hsv(col.rgb);
		hsv.x = fract(hsv.x + hue_shift);
		col.rgb = hsv2rgb(hsv);
	}
	col.rgb = mix(col.rgb, blend_col.rgb, blend_col.a);
	float g = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	col.rgb = mix(col.rgb, vec3(g), tone.a);
	col.rgb = clamp(col.rgb + tone.rgb, 0.0, 1.0);
	COLOR = col;
}
"""

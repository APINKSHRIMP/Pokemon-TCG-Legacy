class_name ThemeDeckBox3D
extends SubViewportContainer

# ============================================================
# THEME DECK BOX 3D - a theme deck's box as a real little 3D object (2026-11-30).
#
# Art lives in Image_Assets/Theme_Decks as "<set_id>_<Deck Name>.png" (front) and
# "<set_id>_<Deck Name>_Back.png" (back, when one exists - Base to Neo all have one).
#
# WITH a back: a cuboid (front, back, and thin side/top/bottom panels shaded from the
# front's edge colours to the back's) that turns slowly all the way round, tilted a
# little so the top shows.
# WITHOUT a back (the EX decks) it wobbles side to side instead of spinning:
#  - Cut-out product photos (EX Dragon onward) are BENT onto the box's real shape: the
#    EX boxes are hexagonal (flat front, side panels angled back - each about the outer
#    FOLD_SHARE of the photo) or, for ROUND_DECKS, curved. Straight-on the bent photo
#    looks exactly like the photo (vertices keep their x, only gain depth); turning, the
#    panels foreshorten and are lit by a real light, which is what sells the depth. A
#    flat photo swung about read as a flat picture (user, 2026-11-30).
#  - Flat front scans (Ruby, Sapphire, Oasis, Caravan) become a cuboid with sides shaded
#    from the front's edges; the wobble never turns far enough to show the missing back.
#
# Lives in its own World3D (own_world_3d) so it can sit in any 2D screen.
# ============================================================

const ART_DIR := "res://Image_Assets/Theme_Decks/"

## TWEAKABLES
const DEPTH_SHARE := 0.27       # box depth as a share of its width (theme deck boxes are slim)
const SPIN_SPEED := 0.45        # rad/s for boxes with a back
const TILT := -0.2              # rad tipped toward the camera so the top shows
const WOBBLE := 0.42            # rad each way for backless (EX) boxes (~24 degrees)
const WOBBLE_SPEED := 0.65      # rad/s through the wobble's sine
const CAM_DIST := 2.75
const CAM_FOV := 28.0
const SIDE_SHADE := 0.72        # side panels are a touch darker than the faces
const EDGE_SAMPLES := 24        # colour bands sampled down each edge for the side gradients
const BENT_WOBBLE := 0.55       # rad each way for the bent EX photos (~31 degrees)
const FOLD_SHARE := 0.1         # share of the photo's width each angled side panel takes
const FOLD_ANGLE := 55.0        # degrees the side panels angle back from the front
const ROUND_DEPTH := 0.3        # how far (x width) a rounded box's edges curve back
const BENT_STRIPS := 48         # vertical strips the bent photo is built from
## The EX boxes that are rounded rather than hexagonal (Team Rocket Returns, Delta Species,
## Legend Maker). Everything else cut-out is folded.
const ROUND_DECKS := ["Jessie", "James", "Breakthrough", "Steeplechase", "Groundbreaker", "Shadowquake"]

var _vp: SubViewport
var _tilt: Node3D
var _pivot: Node3D
var _faces: Array = []          # [{mesh: MeshInstance3D, normal: Vector3, shade: float}]
var _has_back := false
var _wobble := WOBBLE
var _lit := false               # bent photos use a real light instead of the hand shading
var _t := 0.0


func _ready() -> void:
	stretch = true
	# A transparent SubViewport hands back premultiplied pixels (see the splash screen's note).
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = mat
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
	var cam := Camera3D.new()
	cam.fov = CAM_FOV
	cam.position = Vector3(0, 0, CAM_DIST)
	_vp.add_child(cam)
	# The tilt lives on a parent so the box always tips its top toward the camera; tilting the
	# spinning node itself would roll the box sideways whenever it turned side-on.
	_tilt = Node3D.new()
	_vp.add_child(_tilt)
	# Only the bent EX photos are lit; everything else is unshaded and shaded by hand.
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.35, -0.45, 0)
	light.light_energy = 0.75
	_vp.add_child(light)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.52
	env.background_mode = Environment.BG_CLEAR_COLOR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_pivot = Node3D.new()
	_tilt.add_child(_pivot)


## Path of a deck's front ("") or back ("_Back") art, or "" when it doesn't exist.
static func art_path(set_id: String, deck_name: String, suffix: String = "") -> String:
	var p := ART_DIR + set_id + "_" + deck_name + suffix + ".png"
	return p if ResourceLoader.exists(p) else ""


## Builds the box for one deck. Clears it when the deck has no art.
func show_deck(set_id: String, deck_name: String) -> void:
	if _pivot == null:
		await ready
	for c in _pivot.get_children():
		c.queue_free()
	_faces.clear()
	_t = 0.0
	var fp := art_path(set_id, deck_name)
	if fp == "":
		return
	var front: Texture2D = load(fp)
	var bp := art_path(set_id, deck_name, "_Back")
	var back: Texture2D = load(bp) if bp != "" else null
	_has_back = back != null

	# Height 1 unit, width from the front art.
	var h := 1.0
	var w := float(front.get_width()) / float(front.get_height())
	var fimg := _image_of(front)
	_lit = false
	_wobble = WOBBLE
	if not _has_back and _is_cutout(fimg):
		_lit = true
		_wobble = BENT_WOBBLE
		_add_bent(front, w, h, deck_name in ROUND_DECKS)
		return
	var d := w * DEPTH_SHARE
	# No back: the sides fade from the front's edges to a darker shade of the same colour.
	var bimg := _image_of(back) if back != null else _darkened(fimg)
	# Faces: QuadMesh faces +Z, so each is rotated to face outward.
	_add_face(front, Vector2(w, h), Vector3(0, 0, d * 0.5), Vector3.ZERO, false, 1.0)
	_add_face(back if back != null else ImageTexture.create_from_image(bimg), Vector2(w, h),
			Vector3(0, 0, -d * 0.5), Vector3(0, PI, 0), false, 1.0)
	# Right side runs front-right edge -> back-left edge (the back is seen from behind).
	_add_face(_edge_gradient(_column(fimg, true), _column(bimg, false), false), Vector2(d, h),
			Vector3(w * 0.5, 0, 0), Vector3(0, PI * 0.5, 0), false, SIDE_SHADE)
	_add_face(_edge_gradient(_column(bimg, true), _column(fimg, false), false), Vector2(d, h),
			Vector3(-w * 0.5, 0, 0), Vector3(0, -PI * 0.5, 0), false, SIDE_SHADE)
	# Top runs back (far, texture top) -> front (near, texture bottom).
	_add_face(_edge_gradient(_row(bimg, true), _row(fimg, true), true), Vector2(w, d),
			Vector3(0, h * 0.5, 0), Vector3(-PI * 0.5, 0, 0), false, SIDE_SHADE)
	_add_face(_edge_gradient(_row(fimg, false), _row(bimg, false), true), Vector2(w, d),
			Vector3(0, -h * 0.5, 0), Vector3(PI * 0.5, 0, 0), false, SIDE_SHADE)


## True when the art's corners are see-through (a product photo with its background cut away).
func _is_cutout(img: Image) -> bool:
	var w := img.get_width() - 1
	var h := img.get_height() - 1
	for p in [Vector2i(0, 0), Vector2i(w, 0), Vector2i(0, h), Vector2i(w, h)]:
		if img.get_pixelv(p).a < 0.5:
			return true
	return false


## A copy of `img` mirrored left-right and darkened: stands in for a missing back, so the
## side gradients run from each front edge to a darker shade of the same edge.
func _darkened(img: Image) -> Image:
	var out := img.duplicate() as Image
	out.flip_x()
	out.adjust_bcs(0.55, 1.0, 1.0)
	return out


## The photo bent onto the box's shape: BENT_STRIPS vertical strips, each keeping its x
## (so straight-on it IS the photo) and pushed back in z by the hexagonal fold or the curve.
## Flat per-strip normals keep the folds crisp under the light.
func _add_bent(tex: Texture2D, w: float, h: float, round: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tan_fold := tan(deg_to_rad(FOLD_ANGLE))
	var depth_of := func(u: float) -> float:
		var a := absf(u - 0.5)
		if round:
			return -w * ROUND_DEPTH * pow(a * 2.0, 2.4)
		var edge := 0.5 - FOLD_SHARE
		return 0.0 if a <= edge else -(a - edge) * w * tan_fold
	# Strip boundaries, with the fold lines landing exactly on a boundary.
	var us: Array = []
	for i in range(BENT_STRIPS + 1):
		us.append(float(i) / BENT_STRIPS)
	if not round:
		us.append(FOLD_SHARE)
		us.append(1.0 - FOLD_SHARE)
		us.sort()
	for i in range(us.size() - 1):
		var u0: float = us[i]
		var u1: float = us[i + 1]
		if u1 - u0 < 0.0001:
			continue
		var x0 := (u0 - 0.5) * w
		var x1 := (u1 - 0.5) * w
		var z0: float = depth_of.call(u0)
		var z1: float = depth_of.call(u1)
		var n := Vector3(-(z1 - z0), 0.0, x1 - x0).normalized()
		var verts := [Vector3(x0, h * 0.5, z0), Vector3(x1, h * 0.5, z1), Vector3(x1, -h * 0.5, z1), Vector3(x0, -h * 0.5, z0)]
		var uvs := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uvs[k])
			st.add_vertex(verts[k])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.metallic_specular = 0.0
	mi.material_override = m
	# Turn about the middle of the box, not its front face, so the turn has real parallax.
	mi.position = Vector3(0, 0, w * (ROUND_DEPTH if round else FOLD_SHARE * tan_fold) * 0.5)
	_pivot.add_child(mi)


func _add_face(tex: Texture2D, quad_size: Vector2, pos: Vector3, rot: Vector3, alpha: bool, shade: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = quad_size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	_pivot.add_child(mi)
	_faces.append({"mat": m, "normal": Basis.from_euler(rot) * Vector3(0, 0, 1), "shade": shade})


func _image_of(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img == null:
		return Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Average colours down a vertical edge (`right` or left), EDGE_SAMPLES bands top to bottom.
func _column(img: Image, right: bool) -> Array:
	var out: Array = []
	var w := img.get_width()
	var h := img.get_height()
	var band := maxi(2, w / 60)
	for i in range(EDGE_SAMPLES):
		var y0 := int(float(i) / EDGE_SAMPLES * h)
		var y1 := maxi(y0 + 1, int(float(i + 1) / EDGE_SAMPLES * h))
		out.append(_avg(img, (w - band) if right else 0, y0, band, y1 - y0))
	return out


## Average colours along a horizontal edge (`top` or bottom), EDGE_SAMPLES bands left to right.
func _row(img: Image, top: bool) -> Array:
	var out: Array = []
	var w := img.get_width()
	var h := img.get_height()
	var band := maxi(2, h / 60)
	for i in range(EDGE_SAMPLES):
		var x0 := int(float(i) / EDGE_SAMPLES * w)
		var x1 := maxi(x0 + 1, int(float(i + 1) / EDGE_SAMPLES * w))
		out.append(_avg(img, x0, 0 if top else (h - band), x1 - x0, band))
	return out


func _avg(img: Image, x0: int, y0: int, bw: int, bh: int) -> Color:
	var r := 0.0
	var g := 0.0
	var b := 0.0
	var n := 0.0
	var step := maxi(1, maxi(bw, bh) / 12)
	for y in range(y0, y0 + bh, step):
		for x in range(x0, x0 + bw, step):
			var c := img.get_pixel(clampi(x, 0, img.get_width() - 1), clampi(y, 0, img.get_height() - 1))
			r += c.r
			g += c.g
			b += c.b
			n += 1.0
	return Color(r / n, g / n, b / n) if n > 0.0 else Color.GRAY


## A small texture blending edge colours `a` into `b`. Vertical panels (sides): bands run
## down the texture, blend runs across it. Horizontal panels (top/bottom): bands run across,
## blend runs down. Fixed: the top row of a top/bottom panel is `a`.
func _edge_gradient(a: Array, b: Array, horizontal: bool) -> Texture2D:
	const STEPS := 16
	var n := a.size()
	var img := Image.create_empty(STEPS if not horizontal else n, n if not horizontal else STEPS, false, Image.FORMAT_RGBA8)
	for i in range(n):
		for s in range(STEPS):
			var f := float(s) / float(STEPS - 1)
			var c: Color = (a[i] as Color).lerp(b[i], f)
			if horizontal:
				img.set_pixel(i, s, c)
			else:
				img.set_pixel(s, i, c)
	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	if _pivot == null or _pivot.get_child_count() == 0 or not is_visible_in_tree():
		return
	_t += delta
	if _has_back:
		_tilt.rotation = Vector3(-TILT, 0, 0)
		_pivot.rotation = Vector3(0, _t * SPIN_SPEED, 0)
	else:
		_tilt.rotation = Vector3(-TILT * 0.5, 0, 0)
		_pivot.rotation = Vector3(0, sin(_t * WOBBLE_SPEED) * _wobble, 0)
	if _lit:
		return
	# Unshaded panels, lit by hand: brighter the more a face points at the camera.
	var basis := _pivot.global_transform.basis
	for f in _faces:
		var n: Vector3 = (basis * (f["normal"] as Vector3)).normalized()
		var lit := 0.5 + 0.5 * clampf(n.z, 0.0, 1.0)
		var k: float = lit * f["shade"]
		(f["mat"] as StandardMaterial3D).albedo_color = Color(k, k, k, 1.0)

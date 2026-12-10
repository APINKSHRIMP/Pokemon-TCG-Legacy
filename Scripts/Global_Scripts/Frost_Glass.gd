class_name FrostGlass
extends ColorRect
## 2026-12-09 (user): FROSTED GLASS behind every translucent surface - message box,
## side panels, chips, slots and the translucent (secondary) buttons.
##
## A child of the surface, drawn BEHIND it (show_behind_parent) and filling it, inset
## by `inset` px on every side (the message box's rect is inflated for its shadow).
## It shows the screen under it blurred (UI_Frost.gdshader); the surface's own
## translucent fill then draws on top, so see-through becomes frosted.
##
## Build one with FrostGlass.add_to(surface, radius, inset). Nothing else to call:
## it follows the parent's size by itself.

const SHADER := "res://Scripts/Shaders/UI_Frost.gdshader"
## TWEAKABLE: blur strength (screen mip level; each +1 doubles the blur) and tap spread.
const BLUR_LOD := 3.5
const TAP_PX := 6.0

var corner_radius: float = 12.0


var inset: float = 0.0


## `fresh_copy`: also re-copy the screen first (a BackBufferCopy), for big overlays
## drawn late in the frame - the message box - so the blur shows what is under it now
## and not a copy taken earlier in the frame by some smaller frosted thing.
static func add_to(surface: Control, radius: float = 12.0, inset: float = 0.0,
		fresh_copy: bool = false) -> FrostGlass:
	if surface == null:
		return null
	var old := surface.get_node_or_null("Frost")
	if old is FrostGlass:
		return old
	var f := FrostGlass.new()
	f.inset = inset
	f.name = "Frost"
	f.corner_radius = radius
	f.color = Color.WHITE
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.show_behind_parent = true
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.offset_left = inset
	f.offset_top = inset
	f.offset_right = -inset
	f.offset_bottom = -inset
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER)
	mat.set_shader_parameter("blur_lod", BLUR_LOD)
	mat.set_shader_parameter("tap_px", TAP_PX)
	f.material = mat
	surface.add_child(f)
	surface.move_child(f, 0)
	if fresh_copy:
		var bb := BackBufferCopy.new()
		bb.name = "FrostCopy"
		bb.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		bb.show_behind_parent = true
		surface.add_child(bb)
		surface.move_child(bb, 0)
	# A Container (a chip is a PanelContainer) re-fits its children to its content
	# margins, which would shrink the frost; put it back over the whole surface.
	if surface is Container:
		(surface as Container).sort_children.connect(f._fit_to_parent)
	return f


## Every Button that ends up wearing the translucent secondary face gets frosted, however
## its theme arrived - UIKit.style_button, or one of the screens that assign
## UIKit.button_theme("secondary") to a button or a whole container. Called once, by
## GameState on boot.
static func watch_buttons(tree: SceneTree) -> void:
	if tree.node_added.is_connected(_on_node_added):
		return
	tree.node_added.connect(_on_node_added)


static func _on_node_added(n: Node) -> void:
	if not (n is BaseButton):
		return
	var b := n as Control
	if not b.has_meta("frost_watched"):
		b.set_meta("frost_watched", true)
		b.theme_changed.connect(_check_button.bind(b))
	_check_button.call_deferred(b)


static func _check_button(b: Control) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var sb := b.get_theme_stylebox("normal")
	var tex: Texture2D = (sb as StyleBoxTexture).texture if sb is StyleBoxTexture else null
	if tex != null and tex.resource_path.ends_with("/btn_secondary.png"):
		add_to(b, float(UITheme.METRICS.get("btn_radius", 11.0)))
	else:
		remove_from(b)


## Removes the frost (and its BackBufferCopy) from `surface`, if it has one.
static func remove_from(surface: Control) -> void:
	if surface == null:
		return
	for n in ["Frost", "FrostCopy"]:
		var c := surface.get_node_or_null(n)
		if c != null:
			surface.remove_child(c)
			c.queue_free()


func _fit_to_parent() -> void:
	var p := get_parent() as Control
	if p == null:
		return
	position = Vector2(inset, inset)
	size = p.size - Vector2(inset, inset) * 2.0


func _ready() -> void:
	resized.connect(_sync)
	_sync()


func _sync() -> void:
	var mat := material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("rect_size", size)
	mat.set_shader_parameter("corner_radius", corner_radius)

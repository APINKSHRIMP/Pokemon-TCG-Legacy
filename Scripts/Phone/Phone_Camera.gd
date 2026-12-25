class_name PhoneCamera
extends CanvasLayer

## The camera: the paused world with a viewfinder over it. Moves a little way from the player, zooms, and
## saves what it sees (without the viewfinder) to the Pictures folder.

const PAN_SPEED := 520.0          ## screen px a second
const PAN_REACH := 0.55           ## how far it may wander, as a share of the view at the map's own zoom
const ZOOM_STEP := 1.1
const PAD_ZOOM_RATE := 2.2
const WIDEST := 0.8               ## of the map's own zoom, outdoors only: an interior never shows past its walls
const CLOSEST := 4.0
const FLASH_TIME := 0.35
const NOTE_HOLD := 2.2
const FRAME_INSET := 46.0
const FRAME_ARM := 90.0

var phone: Phone = null

var _camera: Camera2D = null
var _old_zoom := Vector2.ONE
var _old_offset := Vector2.ZERO
var _old_smoothing := false
var _frame: Control = null
var _flash: ColorRect = null
var _note: Label = null
var _keys: Label = null
var _busy := true
var _dragging := false


func _ready() -> void:
	layer = Phone.LAYER
	phone.show_handset(false)
	phone.hide_dim(true)
	MapManager._ui_layer.visible = false
	_camera = phone.player.camera
	_old_zoom = _camera.zoom
	_old_offset = _camera.offset
	_old_smoothing = _camera.position_smoothing_enabled
	_camera.position_smoothing_enabled = false
	_build()
	await get_tree().process_frame   # the press that opened it must not take a photo
	_busy = false


func _exit_tree() -> void:
	if is_instance_valid(_camera):
		_camera.zoom = _old_zoom
		_camera.offset = _old_offset
		_camera.position_smoothing_enabled = _old_smoothing
		phone.player._apply_camera_room()
	if MapManager._ui_layer != null and is_instance_valid(MapManager._ui_layer):
		MapManager._ui_layer.visible = true
	if is_instance_valid(phone) and phone.is_inside_tree():
		phone.hide_dim(false)
		phone.show_handset(true)


func _build() -> void:
	_frame = Control.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.draw.connect(_draw_frame)
	add_child(_frame)
	_keys = Label.new()
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_keys.offset_top = -FRAME_INSET - 44.0
	_keys.offset_bottom = -FRAME_INSET - 8.0
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.add_child(_keys)
	_note = Label.new()
	_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_note.offset_top = FRAME_INSET + 14.0
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frame.add_child(_note)
	for l: Label in [_keys, _note]:
		UIKit.set_label(l, "body", "", "field_fg", 22)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.add_close_x(_frame, queue_free)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_write_keys()
	InputDevice.device_changed.connect(func(_d: int) -> void: _write_keys())


func _write_keys() -> void:
	var move := "Arrows / WASD / Drag" if not InputDevice.using_pad() else Phone.key_name("move")
	_keys.text = "%s: move     %s / %s: zoom     %s: take photo     %s: done" % [move, Phone.key_name("zoom_in"),
		Phone.key_name("zoom_out"), "Space" if not InputDevice.using_pad() else Phone.key_name("accept"), Phone.key_name("back")]


func _draw_frame() -> void:
	var r := Rect2(Vector2.ZERO, _frame.size).grow(-FRAME_INSET)
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var inward: Vector2 = (r.get_center() - corner).sign()
		for pass_no in 2:
			var colour := Color(0, 0, 0, 0.45) if pass_no == 0 else Color.WHITE
			var width := 9.0 if pass_no == 0 else 5.0
			_frame.draw_line(corner - Vector2(inward.x * width * 0.5, 0), corner + Vector2(inward.x * FRAME_ARM, 0), colour, width)
			_frame.draw_line(corner, corner + Vector2(0, inward.y * FRAME_ARM), colour, width)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _dragging:
			_pan(-(event as InputEventMouseMotion).relative)
		return
	var close_x := _frame.get_node("CloseX") as Button
	if event is InputEventMouseButton and close_x.get_global_rect().has_point(event.position):
		return
	get_viewport().set_input_as_handled()
	if _busy:
		return
	if UIInput.is_cancel(event) or UIInput.is_world_map(event):
		queue_free()
	elif UIInput.is_accept(event):
		_shoot()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_dragging = event.pressed
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(ZOOM_STEP)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.0 / ZOOM_STEP)


func _process(delta: float) -> void:
	if _busy:
		return
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):  dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"): dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):    dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):  dir.y += 1.0
	if dir != Vector2.ZERO:
		_pan(dir.normalized() * PAN_SPEED * delta)
	var pull := 0.0
	for id in Input.get_connected_joypads():
		pull += Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT)
	if absf(pull) > WorldMap.PAD_TRIGGER_DEADZONE:
		_zoom(pow(PAD_ZOOM_RATE, clampf(pull, -1.0, 1.0) * delta))


func _pan(screen_px: Vector2) -> void:
	var reach: Vector2 = _camera.get_viewport_rect().size / _old_zoom * PAN_REACH
	_camera.offset = (_camera.offset + screen_px / _camera.zoom).clamp(_old_offset - reach, _old_offset + reach)
	_stay_on_map()


func _zoom(factor: float) -> void:
	var widest: float = _old_zoom.x * WIDEST if _outdoors() else _old_zoom.x
	_camera.zoom = Vector2.ONE * clampf(_camera.zoom.x * factor, widest, _old_zoom.x * CLOSEST)
	phone.player._apply_camera_room()
	_stay_on_map()


func _outdoors() -> bool:
	return get_tree().current_scene.uses_time_of_day()


func _stay_on_map() -> void:
	if not _outdoors():
		return
	var here: Vector2 = phone.player.global_position
	_camera.offset = phone.player.camera_middle(here + _camera.offset) - phone.player.camera_middle(here)


func _shoot() -> void:
	_busy = true
	_frame.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	_frame.visible = true
	_flash.color.a = 0.9
	create_tween().tween_property(_flash, "color:a", 0.0, FLASH_TIME)
	SoundManagerScript.play_sfx(SoundManagerScript.SFX_select_button)
	var path := PhonePhotos.save(image)
	_note.text = "Saved to your Pictures folder" if path != "" else "The photo could not be saved"
	_note.modulate.a = 1.0
	var fade := _note.create_tween()
	fade.tween_interval(NOTE_HOLD)
	fade.tween_property(_note, "modulate:a", 0.0, 0.4)
	_busy = false

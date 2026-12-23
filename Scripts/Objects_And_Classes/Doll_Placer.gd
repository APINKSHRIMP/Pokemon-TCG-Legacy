class_name DollPlacer
extends Node2D
## Putting a doll down: it floats in front of the player until they say where. Anywhere in the room
## goes, furniture included.

const SPEED := 75.0
const START_AHEAD := 22.0
const SEE_THROUGH := 0.75
const Z := 90
const ROWS := [["move", "Move the doll"], ["accept", "Put it here"], ["back", "Back in the box"]]

var _doll := ""
var _map: Node = null
var _player: Node2D = null
var _room := Rect2()
var _hints: PanelContainer = null
var _layer: CanvasLayer = null
var _ready_at := 0


static func start(map: Node, player: Node2D, doll: String) -> void:
	var p := DollPlacer.new()
	p._map = map
	p._player = player
	p._doll = doll
	map.add_child(p)


func _ready() -> void:
	_player.call("lock_movement")
	MapManager.cutscene_active = true
	z_index = Z
	var art := Sprite2D.new()
	art.texture = Dolls.texture(_doll)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.offset = Vector2(0, -8)
	art.modulate.a = SEE_THROUGH
	add_child(art)
	var floor_layer := PokemonHome._floor_layer(_map)
	if floor_layer != null:
		var cells := floor_layer.get_used_rect()
		var tile := Vector2(floor_layer.tile_set.tile_size)
		_room = floor_layer.global_transform * Rect2(Vector2(cells.position) * tile, Vector2(cells.size) * tile)
	var ways := {"up": Vector2.UP, "down": Vector2.DOWN, "left": Vector2.LEFT, "right": Vector2.RIGHT}
	_go_to(_player.global_position + ways.get(_player.call("get_current_direction"), Vector2.DOWN) * START_AHEAD)
	_layer = CanvasLayer.new()
	_layer.layer = Phone.LAYER
	add_child(_layer)
	_show_hints()
	InputDevice.device_changed.connect(_show_hints.unbind(1))
	_ready_at = Time.get_ticks_msec() + 200


func _show_hints() -> void:
	if _hints != null:
		_hints.queue_free()
	_hints = WorldMap._hint_panel()
	_layer.add_child(_hints)
	Phone.fill_hints(_hints, "%s doll" % _doll, ROWS)
	_hints.position = Vector2(28.0, 28.0)


func _go_to(at: Vector2) -> void:
	global_position = at.clamp(_room.position, _room.end) if _room.has_area() else at


func _process(delta: float) -> void:
	var way := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if way != Vector2.ZERO:
		_go_to(global_position + way * SPEED * delta)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_go_to(get_global_mouse_position() + Vector2(0, 8))
		return
	if Time.get_ticks_msec() < _ready_at:
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if UIInput.is_accept(event) or click:
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_plus_select)
		Dolls.put_down(_map, _doll, global_position)
		_finish()
	elif UIInput.is_cancel(event) or UIInput.is_pause(event):
		SoundManagerScript.play_sfx(SoundManagerScript.SFX_minus_select)
		_finish()


func _finish() -> void:
	get_viewport().set_input_as_handled()
	set_process_input(false)
	MapManager.cutscene_active = false
	_player.call("unlock_movement")
	queue_free()

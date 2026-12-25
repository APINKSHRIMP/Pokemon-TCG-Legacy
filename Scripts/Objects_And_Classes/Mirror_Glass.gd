class_name MirrorGlass
extends Node2D
## What is behind the hole in the mirror room's frame: the room again, and the player in it. Until the
## reflection is beaten it is grey and cracked, and it walks the wrong way.

const ART := "res://Image_Assets/Map_Objects/Mirror/%s.png"
const GREY := preload("res://Scripts/Shaders/Mirror_Grey.gdshader")
const SIZE := Vector2(176, 64)
## Where the floor meets the glass in the room, and how much of the room's depth fits in the reflection.
const FLOOR_LINE := 95.0
const DEPTH := 0.42
## From the player's middle to their feet.
const FEET := 14.0
const DULL := 0.72
const CLEAR := 0.92
const OTHER_WAY := {"up": "down", "down": "up", "left": "right", "right": "left"}
const SHARDS := 46
const SHARD_COLOURS := [Color("d8dce4"), Color("9aa0ac"), Color("666c78"), Color("3c404a")]
const BURST_TIME := 1.3
const GHOST_TIME := 1.6

var mended := false
var _player: Node2D = null
var _view: Control = null
var _twin: AnimatedSprite2D = null
var _cracks: Sprite2D = null
var _look := ShaderMaterial.new()


func setup(player: Node2D, middle: Vector2) -> void:
	_player = player
	position = middle - SIZE * 0.5
	mended = MirrorMatch.is_mended()


func _ready() -> void:
	_look.shader = GREY
	_set_grey(0.0 if mended else 1.0)
	_view = Control.new()
	_view.size = SIZE
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_picture("Room_Behind").material = _look
	_twin = AnimatedSprite2D.new()
	_twin.material = _look
	_twin.scale = _player.animated_sprite.scale
	_view.add_child(_twin)
	_picture("Glass")
	_cracks = _picture("Cracks")
	_cracks.visible = not mended


func _picture(art: String) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(ART % art)
	sprite.centered = false
	_view.add_child(sprite)
	return sprite


func _set_grey(amount: float) -> void:
	_look.set_shader_parameter("grey_amount", amount)
	_look.set_shader_parameter("brightness", lerpf(CLEAR, DULL, amount))


func _process(_delta: float) -> void:
	var me: AnimatedSprite2D = _player.animated_sprite
	var x: float = _player.position.x - position.x
	var y: float = SIZE.y - (_player.position.y + FEET - FLOOR_LINE) * DEPTH - FEET
	_twin.position = Vector2(x if mended else SIZE.x - x, y) + me.position
	if _twin.sprite_frames != me.sprite_frames:
		_twin.sprite_frames = me.sprite_frames
	var way: String = _player.current_direction
	if not (mended and way in ["left", "right"]):
		way = OTHER_WAY[way]
	_twin.animation = String(me.animation).get_slice("_", 0) + "_" + way
	_twin.frame = me.frame


## The grey comes off all at once, like a shadow being let go.
func burst() -> void:
	mended = true
	_cracks.visible = false
	var ghost := _twin.duplicate() as AnimatedSprite2D
	ghost.material = _look.duplicate()
	_view.add_child(ghost)
	var leave := ghost.create_tween().set_parallel()
	leave.tween_property(ghost, "scale", ghost.scale * 2.4, GHOST_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	leave.tween_property(ghost, "modulate:a", 0.0, GHOST_TIME)
	var from := position + _twin.position
	for i in SHARDS:
		_shard(from if i % 2 == 0 else position + Vector2(randf(), randf()) * SIZE)
	var clear := create_tween()
	clear.tween_method(_set_grey, 1.0, 0.0, BURST_TIME)
	await leave.finished
	ghost.queue_free()


func _shard(from: Vector2) -> void:
	var shard := Polygon2D.new()
	var points := PackedVector2Array()
	for corner in 3:
		points.append(Vector2.from_angle(TAU * corner / 3.0 + randf()) * randf_range(1.5, 4.5))
	shard.polygon = points
	shard.color = SHARD_COLOURS.pick_random()
	shard.position = from
	shard.z_index = 20
	get_parent().add_child(shard)
	var away := Vector2.from_angle(randf() * TAU) * randf_range(20.0, 95.0) + Vector2(0, randf_range(10.0, 50.0))
	var fly := shard.create_tween().set_parallel()
	fly.tween_property(shard, "position", from + away, BURST_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fly.tween_property(shard, "rotation", randf_range(-9.0, 9.0), BURST_TIME)
	fly.tween_property(shard, "modulate:a", 0.0, BURST_TIME * 0.5).set_delay(BURST_TIME * 0.5)
	fly.chain().tween_callback(shard.queue_free)

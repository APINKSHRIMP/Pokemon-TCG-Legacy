extends Sprite2D

## The train that comes in over a viaduct every so often, waits at the buffers and goes back out.
##
## Used via preload (no class_name):
##   ViaductTrain.add_to(map, Vector2(1284, 1167))   # its nose at the buffers, its wheels on the rail

const ART := "res://Image_Assets/Map_Objects/Train/Train.webp"
const SIZE := Vector2(544.0, 72.0)
const WHEELS := 68.0          ## from the top of the picture to the rail
const RIDE_TIME := 9.0
const WAIT_TIME := 14.0
const FIRST_WAIT := Vector2(4.0, 25.0)
const GAP := Vector2(35.0, 70.0)
const DEPTH := 9              ## over the viaduct, under the roofs


static func add_to(map: Node, nose: Vector2) -> Sprite2D:
	var train: Sprite2D = load("res://Scripts/Objects_And_Classes/Viaduct_Train.gd").new()
	train.position = Vector2(-SIZE.x - 20.0, nose.y - WHEELS)
	train.set_meta("stop", nose.x - SIZE.x)
	map.add_child(train)
	return train


func _ready() -> void:
	texture = load(ART)
	centered = false
	scale = SIZE / texture.get_size()
	z_index = DEPTH
	var away := position.x
	var trip := create_tween().set_loops()
	trip.tween_interval(randf_range(FIRST_WAIT.x, FIRST_WAIT.y))
	trip.tween_property(self, "position:x", float(get_meta("stop")), RIDE_TIME) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	trip.tween_interval(WAIT_TIME)
	trip.tween_property(self, "position:x", away, RIDE_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	trip.tween_interval(randf_range(GAP.x, GAP.y))

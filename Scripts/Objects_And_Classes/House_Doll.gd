class_name HouseDoll
extends CharacterBody2D
## A doll standing in the player's house; talking to it offers to put it back in the box. Its
## position is the bottom middle of the picture. Nothing walks into it.

const GROUP := "house_dolls"
const BODY := Vector2(16, 14)
const PICK_UP_TEXT := "Put the %s doll back in the box?"

var doll := ""
var _player: Node2D = null


static func stand(map: Node, entry: Dictionary) -> void:
	var d := HouseDoll.new()
	d.doll = entry["name"]
	d.position = Vector2(entry["x"], entry["y"])
	map.add_child(d)


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = 4
	collision_mask = 0
	var art := Sprite2D.new()
	art.texture = Dolls.texture(doll)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.offset = Vector2(0, -8)
	add_child(art)
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	(shape.shape as RectangleShape2D).size = BODY
	shape.position.y = -BODY.y * 0.5
	add_child(shape)
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player is PhysicsBody2D:
		add_collision_exception_with(_player)
		(_player as PhysicsBody2D).add_collision_exception_with(self)


func _process(_delta: float) -> void:
	if _player != null and is_instance_valid(_player):
		z_index = 1 if global_position.y > _player.global_position.y + 8.0 else 0


func interact() -> void:
	MapManager.player_speaking = true
	MapManager.show_interactable_confirm(PICK_UP_TEXT % doll, func() -> void:
		Dolls.pick_up(doll)
		_player.call("unlock_movement"))

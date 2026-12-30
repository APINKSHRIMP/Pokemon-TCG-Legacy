extends BaseMapScene
## The crystal island. The rope hangs across the way into the cave until the knot's story has been told.

const ROPE := preload("res://Image_Assets/Map_Objects/Holon_Island_Rope.png")
const ROPE_MARK := "Rope"

var rope: Sprite2D = null

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Holon_Crystal_Island.tscn"
func get_map_data_name() -> String: return "Holon_Crystal_Island"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOLON_ISLAND
func get_default_spawn() -> Vector2: return Vector2(648, 1560)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	if ExDays.seen("island_knot"):
		drop_rope()
		return
	rope = Sprite2D.new()
	rope.texture = ROPE
	add_child(rope)
	rope.global_position = (get_node(ROPE_MARK) as Node2D).global_position


func drop_rope() -> void:
	($Interactables/Cave_Rope as CollisionShape2D).set_deferred("disabled", true)
	if rope != null:
		rope.queue_free()
		rope = null

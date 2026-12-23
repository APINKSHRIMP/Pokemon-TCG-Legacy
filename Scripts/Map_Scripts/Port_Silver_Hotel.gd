extends BaseMapScene

const InteractablesScript = preload("res://Scripts/Map_Scripts/Interactables_Script.gd")
## Where the player stands to read the guest book, around its marker on the desk.
const BOOK_REACH := Rect2(-18, 0, 36, 36)

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Port_Silver_Hotel.tscn"
func get_map_data_name() -> String: return "Port_Silver_Hotel"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOTEL
func get_default_spawn() -> Vector2: return Vector2(384, 446)


func _scene_setup() -> void:
	var book := CollisionShape2D.new()
	book.name = "Guest_Book"
	book.shape = RectangleShape2D.new()
	book.shape.size = BOOK_REACH.size
	book.position = $Guest_Book.position + BOOK_REACH.get_center()
	var area := Area2D.new()
	area.name = "Interactables"
	area.set_script(InteractablesScript)
	area.add_child(book)
	add_child(area)

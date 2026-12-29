extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/Southern_Island_Lodge.tscn"
func get_map_data_name() -> String: return "Southern_Island_Lodge"
func get_bgm_path() -> String: return SoundManagerScript.BGM_HOTEL
func get_default_spawn() -> Vector2: return Vector2(112, 126)

const SEA := "res://Image_Assets/Map_Objects/Train_View/%s.png"
## Far to near, px a second.
const DRIFT := {"Sky": 1.5, "Sea": 3.0}
## The window's glass in the picture of the wall, and the strips' first row behind it.
const GLASS := Rect2(85, 20, 54, 21)
const FIRST_ROW := 17.0

var _sea: Array[PassingScenery] = []
var _seconds := 0.0


## The sky and the sea behind the see-through glass of the Ground layer.
func _scene_setup() -> void:
	var ground := find_child("Ground", true, false) as TileMapLayer
	for strip: String in DRIFT:
		var picture := PassingScenery.open(SEA % strip, DRIFT[strip])
		picture.position = GLASS.position
		picture.region_rect = Rect2(0.0, FIRST_ROW, GLASS.size.x, GLASS.size.y)
		picture.z_index = ground.z_index - 1
		add_child(picture)
		_sea.append(picture)


func _process(delta: float) -> void:
	_seconds += delta
	for strip in _sea:
		strip.show_from(_seconds * strip.speed, GLASS.size.x)
		strip.show_hour(GameState.clock_hours())

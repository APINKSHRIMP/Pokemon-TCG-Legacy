extends BaseMapScene
## The desert. The three tombs open once every area's first half is done, and the digging club's biscuit tin is wherever the
## story has left it.

const TOMBS := ["EX_Tomb_Rock", "EX_Tomb_Ice", "EX_Tomb_Steel"]
const TOMB_SHUT := "The door's shut. It's been brushed so clean that you can see your face in it. There's a sticky note. \"WE'RE STILL LOOKING FOR THE HANDLE. THE DIGGING CLUB.\""
const OPEN_DOOR := preload("res://Image_Assets/Map_Objects/EX_Desert_Open_Door.png")
## How far above its door the middle of an opened doorway is.
const DOOR_RISE := 26.0
const TIN := preload("res://Image_Assets/Map_Objects/EX_Desert_Tin.png")
const TIN_AT_HOME := "Tin_Home"
## scene that has been seen -> where the tin has got to by then; the last one that fits counts, and "" is nowhere to be seen.
const TIN_TRAVELS := [["desert_urn", "Tin_Dig"], ["desert_tin_1", TIN_AT_HOME], ["desert_wind", "Tin_Rock"], ["desert_tin_2", TIN_AT_HOME],
		["desert_keys", ""], ["desert_tin_3", TIN_AT_HOME]]

var tin: Sprite2D = null


func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Desert.tscn"
func get_map_data_name() -> String: return "EX_Desert"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_DESERT
func get_default_spawn() -> Vector2: return Vector2(1840, 1100)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


func _scene_setup() -> void:
	if GameState.has_flag(ExLeague.MINIS_FLAG):
		for door: Node2D in $"Door Areas".get_children():
			if str(door.get_meta("target_scene", "")).get_file().get_basename() in TOMBS:
				_add_picture(OPEN_DOOR, door.global_position - Vector2(0, DOOR_RISE))
	tin = _add_picture(TIN, Vector2.ZERO)
	put_tin(_tin_place())


## The biscuit tin at a marker, or out of sight for "".
func put_tin(place: String) -> void:
	tin.visible = place != ""
	if tin.visible:
		tin.global_position = (get_node(place) as Node2D).global_position


func _tin_place() -> String:
	var place := TIN_AT_HOME
	for stop: Array in TIN_TRAVELS:
		if ExDays.seen(stop[0]):
			place = stop[1]
	return place


func _add_picture(texture: Texture2D, at: Vector2) -> Sprite2D:
	var picture := Sprite2D.new()
	picture.texture = texture
	add_child(picture)
	picture.global_position = at
	return picture


func _on_before_door_transition(_body: Node2D, target: String) -> bool:
	if target.get_file().get_basename() in TOMBS and not GameState.has_flag(ExLeague.MINIS_FLAG):
		SilverStory.say_at_door(TOMB_SHUT)
		return false
	return true

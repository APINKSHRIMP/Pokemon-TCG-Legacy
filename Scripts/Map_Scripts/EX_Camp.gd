extends BaseMapScene

func get_scene_path() -> String: return "res://Scenes/Map_Scenes/EX_Camp.tscn"
func get_map_data_name() -> String: return "EX_Camp"
func get_bgm_path() -> String: return SoundManagerScript.BGM_EX_CAMP
func get_default_spawn() -> Vector2: return Vector2(330, 1250)
func uses_time_of_day() -> bool: return true
func camera_stays_on_map() -> bool: return true


const BUBBLE := preload("res://Image_Assets/Map_Objects/Living/EX_Camp_Bubble.png")
const BUBBLES := [Vector2(800, 574), Vector2(842, 598), Vector2(806, 612), Vector2(804, 470), Vector2(640, 82)]
const BUBBLE_FRAMES := 4
const BUBBLE_TIME := 0.42
const BUBBLE_REST := 1.6

## The lava bubbles, and shines at night: that's why these aren't with the rest of what moves in Map_Data/Living.
func _scene_setup() -> void:
	super()
	for i in BUBBLES.size():
		var bubble := Sprite2D.new()
		bubble.add_to_group(TimeOfDayGrade.NO_GRADE_GROUP)
		bubble.texture = BUBBLE
		bubble.hframes = BUBBLE_FRAMES
		bubble.position = BUBBLES[i]
		add_child(bubble)
		move_child(bubble, _player.get_index())
		if GameState.is_motion_reduced():
			continue
		var beat := bubble.create_tween().set_loops()
		for frame in BUBBLE_FRAMES:
			beat.tween_callback(bubble.set_frame.bind(frame))
			beat.tween_interval(BUBBLE_TIME)
		beat.tween_callback(bubble.hide)
		beat.tween_interval(BUBBLE_REST + i * 0.5)
		beat.tween_callback(bubble.show)


func adjust_cast(cast: Dictionary) -> Dictionary:
	return ExCampSides.apply(cast)


var _worn := NpcConditions.worn_sprite()

## Back from the wardrobe in something else: the camp sees it at once.
func close_submenu_overlay(restore_menu: bool = true) -> void:
	super(restore_menu)
	if _worn != NpcConditions.worn_sprite():
		_worn = NpcConditions.worn_sprite()
		MapManager.respawn_cast()
